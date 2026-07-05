# Roteiro de Apresentação — Defesa Oral

## Arquitetura de Big Data para Consórcio de Locadoras de Veículos Autônomos

---

## Slide 1 — Capa

**Arquitetura de Big Data para Telemetria e Operação de Frota Autônoma**

Consórcio de Locadoras de Veículos Autônomos

**Grupo:**
- Gustavo Oliveira Pessanha da Silva (DRE 122051824)
- André Vinícius Lobo Giron (DRE 122050404)

[Disciplina] · [Instituição] · [Data]

---

## Slide 2 — Índice

1. O problema: do DW tradicional ao Big Data/IoT
2. Edge Computing — por que processar no veículo
3. Kafka — o barramento de eventos
4. Processamento: Lambda vs. Kappa
5. Persistência poliglota: Cassandra, MongoDB, Redis
6. Sistemas adicionais: Dashboard e Cobrança Automática
7. IA Concierge: o assistente de voz
8. Conclusões

---

## Slide 3 — O Problema

**Falar:**
- O modelo relacional da Parte I resolve bem o transacional: reservas, locações, cadastro, pátio.
- Frota autônoma conectada muda a natureza do dado: passa a chegar como fluxo contínuo, em alto volume, exigindo reação em milissegundos.
- Um DW dimensional é feito para consultas analíticas sobre dados consolidados — não para decidir em tempo real se um veículo deve frear.

**Justificar:**
- Não estamos abandonando o DW; estamos reconhecendo que ele resolve um problema (histórico consolidado) diferente do que a frota autônoma agora exige (reação em tempo real). São dois problemas, duas arquiteturas, uma solução integrada.

---

## Slide 4 — Edge Computing: Por Que Processar no Veículo

**Falar:**
- Sensores de um veículo autônomo geram volume da ordem de gigabytes por minuto.
- Transmitir tudo, sempre, para a nuvem, por uma frota inteira: custo de banda móvel proibitivo e latência incompatível com decisões de segurança.

**Vantagens:**
- Redução drástica de volume transmitido.
- Reação local a emergências sem depender de round-trip de rede.
- Funciona mesmo com conectividade instável (túneis, garagens).

**Desvantagens / trade-offs:**
- Exige poder de processamento embarcado (custo de hardware no veículo).
- Lógica de negócio distribuída entre borda e nuvem aumenta complexidade de manutenção de versões de firmware.

**Por que não a solução tradicional (tudo na nuvem):**
- Inviabiliza banda e não atende ao requisito de latência de segurança.

---

## Slide 5 — Edge Computing: Dois Fluxos

**Falar:**
- **Fluxo de Rotina:** agregação a cada 1 segundo (posição, velocidade, bateria). Prioriza economia de banda — ninguém precisa saber a posição do carro a cada milissegundo para um dashboard.
- **Fluxo Crítico:** payload imediato, sem agregação, para colisão, frenagem brusca, falha crítica. Prioriza latência mínima — aqui, o custo de banda é aceitável porque o evento é raro.

**Justificar:**
- Um único pipeline genérico para os dois casos forçaria uma escolha ruim: ou tudo com latência mínima (custo inviável) ou tudo agregado (risco de segurança). A separação por natureza do dado é o que resolve.

---

## Slide 6 — Kafka: O Barramento de Eventos

**Falar:**
- Todo dado da frota passa por um barramento de eventos (Kafka), não por integrações diretas ponto a ponto entre veículo e cada sistema consumidor.

**Vantagens:**
- Desacopla produtores (veículos) de consumidores (Flink, Spark, cobrança) — novos consumidores entram sem alterar o veículo.
- Resiliência: mensagens retidas em disco, nada se perde se um consumidor cair.
- Escala horizontalmente por partição.
- Isolamento de tópicos: `telemetria.rotina`, `telemetria.critica`, `manutencao.diagnostico`, `interacao.assistente` — cada um com prioridade e retenção próprias.

**Desvantagens / trade-offs:**
- Complexidade operacional de manter um cluster distribuído (comparado a uma fila simples).

**Por que não a solução tradicional (integração ponto a ponto ou fila simples):**
- Ponto a ponto não escala com o número de consumidores; uma fila simples não garante replay e isolamento por tópico como o Kafka.

**Custo:**
- Ganho real é na **otimização de banda móvel** (o que é filtrado/agregado na borda) e no dimensionamento do cluster Kafka conforme volume real de eventos, evitando superprovisionamento.

---

## Slide 7 — Processamento: Lambda vs. Kappa (Comparação Crítica)

**Falar Lambda:**
- Três camadas: batch (correção), speed (velocidade), serving (mescla).
- Vantagem: batch corrige eventuais erros do streaming.
- Desvantagem grave: duas implementações da mesma lógica de negócio (uma em batch, outra em streaming) — risco de divergência e dobro de manutenção.

**Falar Kappa:**
- Uma única lógica de processamento, tratando todo dado (novo e histórico) como stream.
- Reprocessamento = reexecutar o mesmo pipeline sobre o log armazenado.

**Justificar a escolha (Kappa):**
- Elimina duplicação de lógica — crítico quando a regra envolve algo sensível como detecção de colisão ou cobrança.
- Reprocessamento simplificado quando uma regra de negócio muda.

**Desvantagem do Kappa:**
- Historicamente, streams não garantiam consistência transacional forte sobre o armazenamento resultante.

**Resolvendo com Delta Lake:**
- Adiciona transações ACID, versionamento (time travel) e `MERGE`/`UPDATE`/`DELETE` sobre o data lake — o Kappa ganha a consistência que lhe faltava, sem reintroduzir a duplicação de lógica do Lambda.

---

## Slide 8 — Os Três Motores de Processamento

**Flink (Streaming Contínuo / Baixa Latência):**
- Consome `telemetria.rotina`. Nativamente streaming (não micro-batch), latência em milissegundos, trata bem eventos fora de ordem (event time / watermarks).
- Por que não Spark Streaming aqui: seu modelo de micro-batch adiciona uma latência mínima estrutural que o Flink evita.

**Spark Streaming (Emergências):**
- Consome `telemetria.critica`. Escolhido por integração direta com Spark MLlib — os mesmos modelos de detecção de risco treinados em batch rodam aqui sem reescrita.
- Trade-off: aceito porque o ganho de unificação de runtime supera a diferença de latência frente ao Flink neste componente específico.

**Spark Batch / MapReduce (Histórico):**
- Recomputa indicadores mensais, alimenta o ETL do DW da Parte I, treina modelos de ML.
- MapReduce como fundamento conceitual; Spark Batch como motor de produção (processamento em memória, mais rápido).

**Por que não usar só um motor para tudo:**
- Cada motor tem um ponto ótimo diferente (latência vs. throughput vs. integração com ML); forçar um único motor para os três casos sacrificaria performance em pelo menos dois deles.

---

## Slide 9 — Persistência Poliglota: Cassandra / Astra DB

**Uso:** telemetria bruta (wide-column).

**Vantagens:**
- Escrita massiva com escala horizontal linear.
- Modelo de partição (veículo) + clustering (tempo) casa com o padrão de consulta real ("últimos registros deste veículo").
- Tolerante a falhas via replicação multi-região.

**Desvantagens:**
- Consistência eventual (CAP: prioriza disponibilidade/partição sobre consistência forte) — aceitável aqui, pois telemetria levemente desatualizada não é crítica.

**Por que não um banco relacional:**
- Índices e transações fortes sobre esse volume de escrita inviabilizariam a performance.

---

## Slide 10 — Persistência Poliglota: MongoDB

**Uso:** relatórios de sinistro, laudos, ocorrências (documentos).

**Vantagens:**
- Schema flexível acomoda estrutura variável (nem todo sinistro tem os mesmos anexos/campos).
- Documento aninhado evita joins que um modelo relacional normalizado exigiria para o mesmo caso.
- Busca textual nativa nos laudos.

**Por que não um banco relacional:**
- Normalizar um sinistro com anexos e testemunhas variáveis geraria um modelo relacional excessivamente fragmentado e caro de consultar.

---

## Slide 11 — Persistência Poliglota: Redis

**Uso:** cache de status ao vivo (posição, disponibilidade, bateria) e dados geoespaciais (key-value).

**Vantagens:**
- Latência de microssegundos — essencial para dashboards e para o assistente de voz.
- Estruturas geoespaciais nativas para busca por proximidade.
- Protege Cassandra e Delta Lake de carga de leitura pontual de altíssima frequência.

**Por que não consultar direto o Cassandra ou o Delta Lake para status ao vivo:**
- Ambos são otimizados para volume/histórico, não para latência de leitura pontual extrema — usar Redis como camada de cache evita gargalo nos dois.

**Custo:**
- Cache em memória tem custo por GB mais alto que disco — por isso só o dado "quente" (última leitura) vive ali, não o histórico.

---

## Slide 12 — Sistemas Adicionais: Dashboard e Cobrança

**Dashboard interativo:**
- Três fontes conforme frescor exigido: Redis (ao vivo), saída do Flink (agregados recentes), DW da Parte I (histórico consolidado).
- Justificativa: evita sobrecarregar um único banco com consultas de naturezas tão distintas.

**Cobrança automática:**
- Consumidor Kafka dos tópicos de telemetria e eventos de locação.
- Aplica regras contratuais incrementalmente, não só em um fechamento em lote no fim da locação.
- Justificativa: permite alertar o cliente preventivamente (ex.: franquia próxima do limite) e reduz erro de cobrança por dado de uso ausente no fechamento.

---

## Slide 13 — IA Concierge: Assistente de Voz (RAG)

**Fluxo de dados:**
1. Áudio transcrito na borda → publicado no tópico `interacao.assistente`.
2. **Retrieval:** busca por similaridade em banco vetorial (pontos turísticos/restaurantes) + MongoDB (agenda e preferências do cliente).
3. **Generation:** contexto recuperado + posição atual (Redis) injetados no modelo de linguagem, que gera a resposta falada.
4. **Atualização de rota:** aceite do cliente dispara evento que atualiza o motor de roteamento e o status no Redis.

**Por que RAG e não um modelo puro:**
- Um modelo sem recuperação de contexto não conhece a agenda daquele cliente específico nem pontos turísticos atualizados — fine-tuning constante para isso é inviável operacionalmente. RAG mantém o modelo fixo e atualiza apenas as fontes de dados.

---

## Slide 14 — Conclusões

- A arquitetura não substitui o DW da Parte I: o complementa, usando-o como destino da trilha batch.
- Cada escolha técnica responde a um requisito específico do cenário (latência, volume, padrão de acesso) — não é adoção de tecnologia por modismo.
- Separação de fluxos na borda, isolamento de tópicos no Kafka, Kappa com Delta Lake para unificar lógica com consistência ACID, e persistência poliglota formam um conjunto coerente.
- A arquitetura equilibra custo (otimização de banda móvel na borda, cache em memória seletivo) com os requisitos de segurança e experiência do cliente de uma frota autônoma conectada.
