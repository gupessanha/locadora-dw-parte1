# Proposta Executiva

## Arquitetura de Big Data para Consórcio de Locadoras de Veículos Autônomos

---

### Folha de Rosto

**Instituição:** [Nome da Instituição]
**Disciplina:** [Nome da Disciplina — Big Data]
**Trabalho:** Proposta de Arquitetura de Big Data para Telemetria e Operação de Frota Autônoma

**Grupo:**

- Gustavo Oliveira Pessanha da Silva (DRE 122051824)
- André Vinícius Lobo Giron (DRE 122050404)

**Data:** [Data de entrega]

---

## 1. Visão Geral

### 1.1. Descrição do Problema

O consórcio de locadoras, cuja operação transacional foi modelada na Parte I deste trabalho sobre um Sistema Gerenciador de Banco de Dados Relacional (SGBDR), evolui agora para operar uma frota de **veículos autônomos** conectados. Essa mudança de paradigma introduz uma classe de dados fundamentalmente distinta daquela tratada por um Data Warehouse (DW) tradicional:

- **Volume:** cada veículo autônomo gera fluxos contínuos de telemetria (posição GPS, velocidade, estado de bateria/combustível, dados de sensores LIDAR/câmeras, diagnósticos de subsistemas) na ordem de dezenas a centenas de eventos por segundo.
- **Velocidade:** decisões operacionais (detecção de colisão iminente, falha mecânica crítica, desvio de rota) exigem processamento em **milissegundos**, incompatível com o ciclo de carga em lote (ETL noturno) de um DW clássico.
- **Variedade:** ao lado dos dados estruturados de reserva/locação (já modelados na Parte I), surgem dados semiestruturados (relatórios de sinistro, logs de eventos) e não estruturados (streams de sensores, áudio de interação com assistente de voz).

Um DW dimensional, otimizado para consultas analíticas históricas (OLAP) sobre dados já consolidados, **não é a ferramenta adequada** para ingerir, processar e reagir a esse fluxo de dados em tempo real. É necessária uma arquitetura de Big Data que trate o dado em movimento (*data in motion*) com a mesma seriedade com que o DW trata o dado em repouso (*data at rest*) — sendo este último, inclusive, um dos destinos finais dos dados processados nesta nova arquitetura.

### 1.2. Visão Geral da Solução

Propõe-se uma arquitetura orientada a eventos, composta por cinco camadas complementares:

1. **Edge Computing** — pré-processamento embarcado no veículo, reduzindo volume transmitido e permitindo reação local a emergências.
2. **Ingestão** — barramento de eventos (Apache Kafka) que desacopla produtores (veículos) de consumidores (processadores), garantindo resiliência e isolamento por domínio.
3. **Processamento** — arquitetura híbrida de streaming contínuo (Flink), streaming de emergências (Spark Streaming) e processamento em lote para histórico (Spark Batch/MapReduce), sobre uma arquitetura Kappa unificada com Delta Lake.
4. **Persistência poliglota** — Cassandra/Astra DB, MongoDB e Redis, cada um atendendo a um padrão de acesso distinto.
5. **Consumo** — Dashboards operacionais, sistema de cobrança automática e um assistente de voz (IA Concierge) com arquitetura RAG.

O DW dimensional da Parte I permanece como **camada de consolidação gerencial de longo prazo**, alimentado pela trilha batch desta nova arquitetura — não é substituído, mas complementado.

---

## 2. Edge Computing (Computação de Borda)

### 2.1. Justificativa do Pré-processamento no Veículo

Transmitir dados brutos de todos os sensores de um veículo autônomo para a nuvem, em tempo integral, é tecnicamente inviável e economicamente irracional:

- **Custo de banda móvel:** um veículo autônomo com sensores LIDAR, câmeras e IMU pode gerar gigabytes de dados brutos por minuto. Transmitir tudo via rede móvel (4G/5G) por uma frota de milhares de veículos geraria custo de conectividade proibitivo.
- **Latência de rede:** para decisões de segurança (ex.: frenagem de emergência), depender de uma rodada de ida e volta até a nuvem introduz latência incompatível com o tempo de reação necessário (idealmente < 100ms).
- **Disponibilidade intermitente:** áreas com cobertura de rede instável (túneis, garagens subterrâneas, áreas rurais) não podem comprometer a capacidade do veículo de perceber e reagir ao próprio estado.

A resposta arquitetural é processar o dado o mais próximo possível de sua origem — o veículo — e transmitir apenas o que é operacionalmente relevante. Isso se materializa em dois fluxos de dados com requisitos opostos:

### 2.2. Fluxo de Rotina (Agregação a cada 1 segundo)

Para telemetria operacional normal (posição, velocidade, nível de bateria, status de portas/cintos), o dispositivo de borda **agrega** as leituras dos sensores em janelas de 1 segundo antes de transmitir:

- Reduz drasticamente o volume de mensagens (de, por exemplo, 100 leituras/s de um sensor para 1 mensagem agregada/s).
- É suficiente para os casos de uso de rotina: rastreamento em dashboard, cálculo de rota, monitoramento de consumo.
- Prioriza **economia de banda e custo de ingestão** sobre latência mínima, pois nenhuma decisão de segurança depende desse fluxo.
- Tecnicamente, implementado como uma janela de agregação (*tumbling window*) local no dispositivo embarcado, publicando uma mensagem consolidada por segundo no tópico de telemetria de rotina.

### 2.3. Fluxo Crítico (Payload Imediato para Emergências)

Para eventos que indicam risco iminente (colisão detectada, frenagem brusca, falha de subsistema crítico, intervenção manual de emergência, sinais vitais do painel de diagnóstico fora da faixa segura), o dispositivo de borda **interrompe a agregação** e emite o payload **imediatamente**, sem espera pela próxima janela:

- Prioriza **latência mínima** sobre volume — o custo de banda é aceito porque o evento é raro e crítico.
- O payload crítico carrega contexto adicional (últimos N segundos de sensores brutos, "black box" local) para permitir reconstrução forense do evento.
- É roteado para um tópico Kafka isolado (ver seção 3), com prioridade de processamento distinta do fluxo de rotina.

Essa separação de fluxos é a materialização, na borda, do princípio que rege toda a arquitetura: **dados de naturezas e urgências diferentes devem ser tratados por caminhos diferentes**, e não forçados por um único pipeline genérico.

---

## 3. Camada de Ingestão

### 3.1. Barramento de Eventos: Apache Kafka

Toda comunicação entre a frota (produtores) e os sistemas de processamento (consumidores) passa por um barramento de eventos baseado em Apache Kafka, em vez de integrações ponto a ponto. As razões técnicas são:

- **Desacoplamento produtor-consumidor:** os veículos não precisam conhecer os sistemas que consumirão seus dados. Novos consumidores (ex.: um novo módulo de análise de risco) podem ser adicionados sem alterar o firmware do veículo.
- **Resiliência e buffer:** Kafka retém mensagens em disco por um período configurável. Se um consumidor (ex.: o cluster Flink) cair temporariamente, nenhuma mensagem é perdida — o consumo é retomado do último *offset* processado.
- **Escalabilidade horizontal:** partições de tópicos permitem paralelizar o consumo proporcionalmente ao crescimento da frota, sem redesenho da arquitetura.
- **Ordenação garantida por chave:** particionando por `id_veiculo`, garante-se a ordem de eventos de um mesmo veículo, propriedade essencial para reconstrução de trajetória e diagnóstico.

### 3.2. Isolamento de Tópicos

Os fluxos de dados descritos na Seção 2 são publicados em **tópicos Kafka isolados**, e não em um único tópico genérico:

| Tópico | Conteúdo | Prioridade de consumo |
|---|---|---|
| `telemetria.rotina` | Agregados de 1s (posição, velocidade, status) | Normal |
| `telemetria.critica` | Payloads de emergência | Alta (SLA de processamento em milissegundos) |
| `manutencao.diagnostico` | Códigos de diagnóstico de subsistemas | Normal/Batch |
| `interacao.assistente` | Transcrições e eventos do assistente de voz | Normal |

Esse isolamento garante que um pico de volume no fluxo de rotina **nunca compita por recursos de consumo** com o fluxo crítico — um requisito de segurança inegociável. Também permite políticas de retenção e replicação distintas por tópico (ex.: retenção maior para dados críticos, usados em auditoria e investigação de incidentes).

---

## 4. Camada de Processamento: Lambda vs. Kappa

### 4.1. Comparação Crítica

**Arquitetura Lambda** propõe três camadas:

- *Batch layer*: recomputa periodicamente visões completas e corretas sobre todo o histórico de dados.
- *Speed layer*: processa o fluxo em tempo real para fornecer visões aproximadas e de baixa latência, compensando a defasagem da camada batch.
- *Serving layer*: mescla as duas visões para responder a consultas.

Vantagem: a camada batch garante correção eventual mesmo diante de bugs temporários na camada de streaming. Desvantagem crítica: **exige manter duas bases de código para a mesma lógica de negócio** (uma em Spark Batch, outra em Flink/Spark Streaming), o que dobra o esforço de desenvolvimento, testes e manutenção, além de criar risco de divergência semântica entre as duas implementações — um problema conhecido na literatura como "duplicação de lógica".

**Arquitetura Kappa** elimina a camada batch separada, tratando **todo o dado — histórico e novo — como um fluxo (stream)**. O reprocessamento de histórico é feito reexecutando o mesmo pipeline de streaming contra o log de eventos armazenado, em vez de manter um pipeline batch paralelo.

### 4.2. Escolha Arquitetural: Kappa com Delta Lake

Para este cenário, **recomenda-se a arquitetura Kappa**, pelos seguintes motivos:

1. **Unicidade de lógica de negócio.** As regras de detecção de anomalia, agregação de telemetria e cálculo de cobrança precisam produzir o mesmo resultado independentemente de estarem processando o evento em tempo real ou em reprocessamento histórico. Kappa garante isso por construção, já que é o mesmo código.
2. **Consistência ACID via Delta Lake.** A principal fraqueza histórica de arquiteturas puramente baseadas em streaming é a falta de garantias transacionais sobre o armazenamento resultante (arquivos Parquet "soltos" em um data lake sofrem de problemas de leituras inconsistentes durante escritas concorrentes, dificuldade de *upsert*/correção de eventos atrasados, e ausência de versionamento). O **Delta Lake** resolve isso ao adicionar uma camada de transações ACID, versionamento (*time travel*) e suporte a operações `MERGE`/`UPDATE`/`DELETE` sobre o data lake, permitindo tratar o resultado do streaming com a mesma confiabilidade de um banco transacional, ao custo baixo de manter os dados em formato aberto (Parquet + log de transações).
3. **Reprocessamento simplificado.** Caso uma regra de negócio mude (ex.: novo critério de detecção de colisão), basta reprocessar o stream armazenado com a lógica corrigida — sem manter um segundo pipeline batch equivalente.

A camada Kappa, no entanto, não elimina a necessidade de processamento **verdadeiramente batch** para cargas analíticas pesadas sobre grandes janelas históricas (ex.: recálculo mensal de indicadores para o DW) — para isso, usa-se Spark em modo batch operando sobre as tabelas Delta, o que é compatível com Kappa (o motor é o mesmo Spark, variando apenas o modo de execução).

### 4.3. Papel de Cada Motor de Processamento

- **Apache Flink — Streaming Contínuo/Baixa Latência.** Consome o tópico `telemetria.rotina`. Escolhido por seu modelo de processamento nativamente orientado a streaming (em contraposição ao *micro-batching*), com latência de processamento em milissegundos e suporte robusto a *event time* e *watermarks* — essencial para lidar com telemetria que pode chegar fora de ordem devido a variações de conectividade móvel. Responsável por agregações contínuas (dashboards em tempo real), enriquecimento de eventos e gravação incremental nas tabelas Delta.

- **Spark Streaming — Fluxo de Emergências.** Consome o tópico `telemetria.critica`. Embora Flink também pudesse atender este fluxo, propõe-se Spark Streaming (Structured Streaming) especificamente aqui pela **integração operacional unificada** com o restante do ecossistema Spark (batch e MLlib), permitindo que os modelos de detecção de risco (ex.: classificadores de padrão de colisão treinados em Spark MLlib sobre o histórico) sejam aplicados ao fluxo crítico usando o mesmo runtime, reduzindo superfície de manutenção nesse componente de altíssima criticidade. O SLA de processamento aqui é o mais agressivo de toda a arquitetura.

- **Spark Batch / MapReduce — Histórico.** Processa grandes volumes de dados já consolidados no Delta Lake para: recomputar indicadores agregados mensais/anuais, alimentar o ETL do DW dimensional da Parte I, treinar/retreinar modelos de machine learning (previsão de demanda, manutenção preditiva) e gerar relatórios gerenciais que exigem varredura completa do histórico. MapReduce é citado como fundamento conceitual do modelo de processamento distribuído em lote; na prática, o Spark Batch (que implementa o mesmo paradigma com desempenho superior via processamento em memória) é o motor recomendado para produção.

---

## 5. Armazenamento e Persistência Poliglota

Nenhum banco de dados único atende igualmente bem a todos os padrões de acesso deste sistema. A escolha de "persistência poliglota" — usar o banco certo para cada carga de trabalho — é justificada a seguir.

### 5.1. Cassandra / Astra DB — Wide-Column para Telemetria Bruta

A telemetria bruta é um caso clássico de **escrita massiva, sequencial, particionada por chave (veículo + tempo)**, com leituras predominantemente por intervalo de tempo recente. Um banco *wide-column* como Cassandra (ou sua versão gerenciada, Astra DB) é ideal porque:

- Escala horizontalmente de forma linear para volumes de escrita muito altos, sem ponto único de gargalo.
- O modelo de dados (partição por `id_veiculo`, *clustering* por `timestamp`) mapeia diretamente para o padrão de consulta mais comum ("últimos N registros deste veículo").
- Tolerância a falhas por replicação multi-nó/multi-região sem sacrificar disponibilidade de escrita (adequado ao teorema CAP, priorizando disponibilidade e tolerância a partição sobre consistência forte — aceitável para dados de telemetria, onde uma leitura levemente desatualizada não é crítica).

Um banco relacional seria inadequado aqui: o custo de manter índices e garantias transacionais fortes sobre um volume de escrita dessa ordem inviabilizaria a performance.

### 5.2. MongoDB — Documentos para Relatórios e Sinistros

Relatórios de sinistro, laudos de vistoria e registros de ocorrência têm **estrutura variável** (um sinistro pode ter fotos, testemunhas, laudo de terceiros, anexos diversos — campos que não existem em todos os registros) e são consultados por documento completo, não por agregações tabulares rígidas. Um banco de documentos como o MongoDB é adequado porque:

- O modelo de schema flexível acomoda essa variabilidade sem exigir migrações de schema a cada novo tipo de anexo ou campo.
- O documento JSON aninhado reflete naturalmente a estrutura de um relatório (dados do sinistro + array de fotos + array de depoimentos), evitando *joins* que seriam necessários em um modelo relacional normalizado para o mesmo caso.
- Suporte nativo a índices secundários e busca textual, úteis para localizar sinistros por texto livre nos laudos.

### 5.3. Redis — Key-Value para Cache de Mapas e Status

O status "ao vivo" de cada veículo (última posição conhecida, disponibilidade, estado da bateria) é consultado com **altíssima frequência** por múltiplos sistemas (dashboard, app do cliente, motor de roteamento), mas seu valor mais recente é o único que importa — não seu histórico. Um armazenamento key-value em memória como Redis é o adequado porque:

- Latência de leitura/escrita na ordem de microssegundos, essencial para servir dashboards em tempo real e para o motor de cálculo de rota do assistente de voz (Seção 7).
- Funciona como **camada de cache** entre o dado "quente" (última leitura, atualizada continuamente pelo Flink) e os sistemas consumidores, evitando que cada requisição de status vá até o Cassandra (otimizado para volume, não para latência de leitura pontual extrema) ou ao Delta Lake.
- Estruturas de dados nativas (ex.: *geospatial index*) permitem consultas de proximidade (veículos próximos a um ponto) sem infraestrutura adicional.

---

## 6. Sistemas Adicionais

### 6.1. Dashboard Interativo

O dashboard operacional consome dados de três origens conforme a necessidade de frescor:

- Status "ao vivo" da frota → lido do Redis (baixíssima latência).
- Indicadores agregados recentes (ex.: ocupação por pátio na última hora) → lidos das saídas do Flink, materializadas em uma view de leitura rápida.
- Indicadores gerenciais históricos → lidos do DW dimensional (Parte I), já consolidado via o pipeline batch descrito na Seção 4.3.

Essa arquitetura evita o antipadrão de sobrecarregar um único banco com consultas de naturezas tão distintas — cada consulta é servida pela camada de armazenamento com o perfil de latência/consistência adequado a ela.

### 6.2. Sistema de Cobrança Automática

A cobrança de um contrato de locação depende de eventos que chegam de fontes distintas ao longo do tempo (retirada do veículo, telemetria de uso, eventuais sinistros, devolução). Propõe-se que o sistema de cobrança seja um **consumidor Kafka** dos tópicos relevantes (`telemetria.rotina`, `telemetria.critica` e eventos do subsistema transacional de locação da Parte I), aplicando as regras contratuais de forma incremental à medida que os eventos chegam, e não apenas em um fechamento em lote ao final da locação. Isso permite, por exemplo, sinalizar preventivamente ao cliente sobre uma franquia próxima do limite, e reduz o risco de erros de cobrança por dados de uso não disponíveis no momento do fechamento.

---

## 7. Extra — IA Concierge (Assistente de Voz do Veículo)

### 7.1. Especificação do Backend do Assistente

O assistente de voz embarcado atua como uma interface conversacional para necessidades do cliente durante a locação (ex.: *"pare em um bom restaurante japonês no caminho"*). Seu backend é estruturado como um pipeline de **Retrieval-Augmented Generation (RAG)**:

1. **Captura e transcrição:** o áudio é transcrito localmente ou em borda próxima (reduzindo dependência de round-trip de rede para a etapa de reconhecimento de fala) e o texto resultante é publicado no tópico `interacao.assistente`.

2. **Recuperação de contexto (Retrieval):** a consulta em linguagem natural é usada para buscar, por similaridade semântica, informações relevantes em duas fontes:
   - Um **banco vetorial** contendo *embeddings* de pontos turísticos, restaurantes e pontos de interesse próximos à rota atual (dados geoenriquecidos, atualizados periodicamente por um processo batch).
   - O **MongoDB de perfil/agenda do cliente** (histórico de preferências, reservas relacionadas, compromissos da viagem cadastrados no app), consultado para cruzar a intenção do usuário com seu contexto pessoal — por exemplo, priorizar sugestões compatíveis com um horário de compromisso já agendado.

3. **Geração aumentada (Augmented Generation):** o contexto recuperado (pontos de interesse relevantes + agenda do cliente + posição/rota atual, lida do Redis) é injetado como contexto em um modelo de linguagem, que gera a resposta final falada ao usuário — evitando alucinação de endereços ou recomendações genéricas desconectadas da situação real do cliente.

4. **Atualização de rota:** caso o cliente aceite uma sugestão (ex.: *"pode ser, me leve até lá"*), o assistente publica um evento de atualização de destino, consumido pelo motor de roteamento do veículo, que recalcula a rota e atualiza o status no Redis — fechando o ciclo entre linguagem natural, dados de contexto e ação física do veículo.

### 7.2. Justificativa da Arquitetura RAG

Um modelo de linguagem generativo puro, sem recuperação de contexto, não tem conhecimento atualizado sobre pontos turísticos locais, promoções vigentes ou a agenda específica daquele cliente — e tentar embutir esse conhecimento diretamente nos parâmetros do modelo (fine-tuning constante) seria inviável operacionalmente diante de dados que mudam diariamente (nova agenda, novos pontos cadastrados, rota mutável). RAG permite manter o modelo de linguagem fixo e atualizar apenas as fontes de dados recuperadas, o que é ordens de magnitude mais barato e rápido de manter atualizado.

---

## 8. Conclusão

A arquitetura proposta trata o Data Warehouse dimensional da Parte I não como algo a ser substituído, mas como o destino final de uma trilha de processamento batch alimentada por uma arquitetura de streaming moderna. A separação entre fluxo de rotina e fluxo crítico já na borda, o isolamento de tópicos no barramento de eventos, a escolha de uma arquitetura Kappa unificada com garantias ACID via Delta Lake, e a persistência poliglota conforme o padrão de acesso de cada domínio de dado, formam um conjunto coerente de decisões técnicas, cada uma justificada pelo requisito específico do cenário de uma frota de veículos autônomos conectados — e não pela adoção de tecnologias "da moda" sem lastro no problema de negócio.
