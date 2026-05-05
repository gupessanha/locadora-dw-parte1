# Modelo Conceitual — OLTP da Locadora de Veículos

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo (ver `docs/grupo.md`):**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato:** modelo conceitual MER/EER, notação Elmasri & Navathe (7ª ed., caps. 3, 4 e 10).
**Escopo:** OLTP de UMA das seis empresas. Fora: RH, Compras, Fornecedores, DW (Parte II).

**Iteração atual:** v2 — correções aplicadas para os 7 achados de severidade ALTA da revisão adversarial (`docs/revisao-conceitual.md`).

## 1. Universo de Discurso

A empresa modelada é uma das seis locadoras associadas que compartilham pátios (Galeão, Santos Dumont, Rodoviária, Rio Sul, Nova América, Barra Shopping). O OLTP apoia cadastro de clientes (PF/PJ), frota, pátio, reserva, locação e cobrança. A integração entre as seis empresas se materializa no fato de que reservas e locações podem escolher qualquer dos seis pátios como retirada/entrega, ainda que o veículo pertença à frota própria. Pátio precisa comportar "próprio" e "parceiro" (origem do veículo vs. local de operação).

Cinco conceitos centrais: Cliente, Veículo, Pátio, Reserva, Locação (Cobrança atrelada a Locação OU a Reserva — ver A05). Grupo (categoria) é elemento-chave de precificação e de relatórios — promovido a entidade de primeira classe. Distingue-se **tipo de veículo** (marca+modelo+versão+mecanização+acessórios) de **instância de veículo** (placa/chassi). **Condutor** é promovido a entidade forte independente para evitar duplicação de pessoa física quando um cliente PF também é condutor autorizado de uma PJ (ver A03).

Ambiguidades resolvidas:
- Cliente PJ com condutores-funcionários → especialização `Cliente → {ClientePF, ClientePJ}`; `Condutor` é entidade forte com CPF como PK natural; ClientePF ↔ Condutor 1:1; ClientePJ autoriza Condutores via M:N.
- Tipo × instância → entidade `TipoVeiculo` agrega `Veiculo`, viabilizando reservas por tipo.
- Fila de espera → `estado=em-fila-espera` + `posicaoFila` na Reserva.
- Prontuário → entidade fraca de Veiculo, com ItemProntuario multivalorado.
- Fotos → entidade fraca de Veiculo, com `finalidade` enumerada para desambiguar retirada × devolução (ver A02).
- Pátio previsto × realizado → desdobrado em relacionamentos distintos em Locacao (ver A04).
- Cobrança inicial × ajuste final × no-show × estorno → Cobranca pode ligar-se a Locacao OU a Reserva, com auto-relacionamento de estorno (ver A05).
- Fotografia de tarifa → snapshot do valor aplicado na própria Locacao, eliminando reconstrução temporal frágil (ver A01).

## 2. Entidades

1. **Cliente** (superclasse)
   - `idCliente` **PK**, `nomeRazaoSocial`, `email`, `telefone` **{MV}**, `endereco` **{C: logradouro, numero, complemento, bairro, cidade, uf, cep}**, `dataCadastro`, `cidadeOrigem`, `tipoPessoa` (discriminador, domínio `{PF, PJ}`)

2. **ClientePF** (subclasse de Cliente)
   - `cpf`, `rg`, `dataNascimento`, `idade` **{D}**, `sexo`
   - Observação: a CNH da pessoa física deixou de ser atributo local e passou a ser atributo da entidade `Condutor`, com a qual ClientePF mantém relacionamento 1:1 (ver A03).

3. **ClientePJ** (subclasse de Cliente)
   - `cnpj`, `inscricaoEstadual`, `nomeFantasia`, `responsavelContrato`

4. **Condutor** — entidade forte (promovida, ver A03)
   - `cpf` **PK** (chave natural), `nome`, `cnh` **{C: numero, categoria, dataExpiracao, orgaoEmissor}**, `dataNascimento`, `ativo`
   - Um mesmo Condutor pode ser o próprio ClientePF (relacionamento 1:1) e/ou ser autorizado por uma ou mais PJs (M:N).

5. **Grupo**
   - `idGrupo` **PK**, `codigo`, `nome`, `descricao`, `franquiaKmDiaria`, `classeLuxo`

6. **TarifaGrupo** — entidade fraca (identificada por Grupo)
   - `dataInicioVigencia` (chave parcial), `dataFimVigencia`, `valorDiaria`, `valorKmExcedente`

7. **TipoVeiculo**
   - `idTipoVeiculo` **PK**, `marca`, `modelo`, `versao`, `anoModelo`, `mecanizacao`, `temArCondicionado`, `temCadeirinha`, `temBebeConforto`, `adaptadoCadeirante`, `numeroPortas`, `capacidadePassageiros`, `dimensoes` **{C: comprimento, largura, altura, portaMalas}**

8. **Acessorio**
   - `idAcessorio` **PK**, `nome`, `descricao`

9. **Veiculo**
   - `idVeiculo` **PK**, `placa`, `chassi`, `renavam`, `cor`, `anoFabricacao`, `kmAtual`, `dataAquisicao`, `situacao` (domínio `{disponivel, alugado, manutencao, reservado, baixado}`)

10. **Prontuario** — entidade fraca (identificada por Veiculo; 1:1)
    - `dataAbertura`, `observacoesGerais`

11. **ItemProntuario** — entidade fraca (identificada por Prontuario)
    - `dataRegistro` (chave parcial), `tipoEvento`, `descricao`, `kmNoEvento`, `pressaoPneus`, `nivelOleo`, `estadoConservacao`, `responsavel`

12. **Foto** — entidade fraca (identificada por Veiculo)
    - `idFoto` (chave parcial), `url`, `finalidade` (enumerado, domínio `{propaganda, vistoria_retirada, vistoria_devolucao, avaria_reportada}` — ver A02), `dataCaptura`, `legenda`
    - Regra: quando `finalidade ∈ {vistoria_retirada, vistoria_devolucao, avaria_reportada}`, a Foto participa obrigatoriamente de `Foto_vistoria_Locacao`; quando `finalidade = propaganda`, não participa.

13. **Patio**
    - `idPatio` **PK**, `codigo`, `nome`, `tipo` (domínio `{proprio, parceiro}`), `empresaOperadora`, `endereco` **{C: ...}**, `capacidadeVagas`

14. **Vaga** — entidade fraca (identificada por Patio)
    - `codigoAlfanumerico` (chave parcial), `setor`, `coberta`, `status`

15. **Reserva**
    - `idReserva` **PK**, `dataHoraReserva`, `dataHoraRetiradaPrevista`, `dataHoraDevolucaoPrevista`, `estado` (domínio `{em-analise, confirmada, em-fila-espera, cancelada, no-show, expirada, concretizada}` — ver A05), `posicaoFila`, `canal`, `observacoes`, `valorEstimado` **{D}**

16. **Locacao**
    - `idLocacao` **PK**, `numeroContrato`,
    - `dataHoraRetiradaPrevista`, `dataHoraDevolucaoPrevista`, `dataHoraRetiradaReal`, `dataHoraDevolucaoReal`,
    - `kmSaida`, `kmChegada`,
    - `nivelCombustivelSaida`, `nivelCombustivelChegada` (enumerado em oitavos: `{0/8, 1/8, 2/8, ..., 8/8}` — ver A06),
    - `politicaCombustivel` (domínio `{cheio-cheio, cheio-qualquer, qualquer-qualquer}` — ver A06),
    - `valorDiariaAplicada`, `valorKmExcedenteAplicado` (snapshot da tarifa vigente no momento da assinatura — ver A01),
    - `estadoEntrega`, `estadoDevolucao`, `observacoesRetirada`, `observacoesDevolucao`,
    - `diariasContratadas` **{D}**, `diariasRealizadas` **{D}**,
    - `status` (domínio `{em-aberto, em-andamento, concluida, cancelada-apos-retirada}`)

17. **ProtecaoAdicional**
    - `idProtecao` **PK**, `nome`, `descricao`, `valorDiaria`, `franquia`

18. **Cobranca**
    - `idCobranca` **PK**, `dataEmissao`,
    - `tipoCobranca` (domínio ampliado `{inicial, ajuste_final, no_show, cancelamento, estorno, avulsa}` — ver A05),
    - `valorTotal` **{D}**, `status` (domínio `{pendente, paga, parcial, cancelada, estornada}`)
    - Observação: uma instância de Cobranca liga-se a EXATAMENTE UMA de `{Locacao, Reserva}` — ver R12.

19. **ItemCobranca** — entidade fraca (identificada por Cobranca)
    - `numeroItem` (chave parcial), `descricao`, `tipoLancamento`, `quantidade`, `valorUnitario`, `valorTotal` **{D}**

## 3. Relacionamentos

1. **Cliente_realiza_Reserva** — Cliente (1,1) / Reserva (0,N); binário.
2. **Cliente_firma_Locacao** — Cliente (1,1) / Locacao (0,N); binário.
3. **ClientePF_eh_Condutor** — ClientePF (1,1) / Condutor (0,1); binário, 1:1. Todo ClientePF é identificado também como Condutor (mesmo CPF). (Ver A03.)
4. **ClientePJ_autoriza_Condutor** — ClientePJ (0,N) / Condutor (0,N); M:N; atributos `dataAutorizacao`, `dataRevogacao`, `ativo`. Um mesmo Condutor pode ser autorizado por várias PJs. (Ver A03.)
5. **Condutor_dirige_Locacao** — Condutor (0,N) / Locacao (1,1); binário. Sempre há exatamente um Condutor responsável pela Locacao (para PF é o próprio cliente via relacionamento 3; para PJ, é um dos condutores autorizados via relacionamento 4). Regra formal em §7.
6. **Reserva_origina_Locacao** — Reserva (0,1) / Locacao (0,1); 1:1 parcial (walk-ins e cancelamentos).
7. **Reserva_mira_Grupo** — Reserva (1,1) / Grupo (0,N).
8. **Reserva_mira_TipoVeiculo** — Reserva (0,1) / TipoVeiculo (0,N).
9. **Reserva_mira_Veiculo** — Reserva (0,1) / Veiculo (0,N).
10. **Reserva_retirada_prevista_Patio** — Reserva (1,1) / Patio (0,N).
11. **Reserva_entrega_prevista_Patio** — Reserva (1,1) / Patio (0,N).
12. **Locacao_retirada_prevista_Patio** — Locacao (1,1) / Patio (0,N). Pátio planejado na abertura do contrato. (Ver A04.)
13. **Locacao_retirada_real_Patio** — Locacao (0,1) / Patio (0,N). Nulo até retirada efetivada; pode divergir do previsto quando cliente muda no balcão. (Ver A04.)
14. **Locacao_entrega_prevista_Patio** — Locacao (1,1) / Patio (0,N). Pátio planejado de devolução. (Ver A04.)
15. **Locacao_entrega_real_Patio** — Locacao (0,1) / Patio (0,N). Nulo até devolução efetivada; pode divergir do previsto (devolução em pátio alternativo). (Ver A04.)
16. **Locacao_envolve_Veiculo** — Locacao (1,1) / Veiculo (0,N).
17. **Veiculo_pertence_TipoVeiculo** — Veiculo (1,1) / TipoVeiculo (1,N).
18. **TipoVeiculo_classificado_Grupo** — TipoVeiculo (1,1) / Grupo (1,N).
19. **TipoVeiculo_possui_Acessorio** — (0,N)/(0,N); M:N; atributo `observacao`.
20. **Veiculo_ocupa_Vaga** — Veiculo (0,1) / Vaga (0,1); estado atual; atributo `desdeQuando`. Restrição: exclusividade mútua no tempo.
21. **Vaga_pertence_Patio** — Vaga (1,1) / Patio (1,N); identificação.
22. **Veiculo_origem_Patio** — Veiculo (1,1) / Patio (0,N); pátio da frota proprietária.
23. **Locacao_contrata_ProtecaoAdicional** — (0,N)/(0,N); M:N; atributos `valorDiariaCobrada`, `quantidadeDias`.
24. **Cobranca_cobra_Locacao** — Cobranca (0,1) / Locacao (0,N). Opcional; exclusivo com relacionamento 25 (ver R12). (Ver A05.)
25. **Cobranca_cobra_Reserva** — Cobranca (0,1) / Reserva (0,N). Opcional; exclusivo com relacionamento 24 (ver R12). Cobre no-show, pré-reserva, multa de cancelamento antes da Locacao. (Ver A05.)
26. **Cobranca_estorna_Cobranca** — Cobranca (0,1) / Cobranca (0,N); auto-relacionamento. Uma Cobranca de tipo `estorno` aponta para a cobrança original que está sendo estornada. (Ver A05.)
27. **Veiculo_possui_Prontuario** — (1,1)/(1,1); identificação.
28. **Prontuario_registra_ItemProntuario** — (1,1)/(1,N); identificação.
29. **Veiculo_possui_Foto** — (1,1)/(0,N); identificação.
30. **Foto_vistoria_Locacao** — Foto (0,N) / Locacao (0,N); M:N parcial — apenas fotos com `finalidade ∈ {vistoria_retirada, vistoria_devolucao, avaria_reportada}` participam; fotos de propaganda não. (Ver A02.)
31. **Grupo_vigencia_TarifaGrupo** — (1,1)/(1,N); identificação.
32. **Cobranca_contem_ItemCobranca** — (1,1)/(1,N); identificação.

## 4. Especializações / Generalizações

- **Cliente → {ClientePF, ClientePJ}** — total, disjunta; discriminador `tipoPessoa`. Justificativa: divergência de identificador natural (CPF/CNPJ), atributos (CNH via Condutor/condutores via autorização) e relacionamento com Locacao. Ref.: Elmasri & Navathe cap. 4, seção 4.2.
- **Condutor é entidade forte, NÃO subclasse.** ClientePF ↔ Condutor 1:1 por CPF; ClientePJ ↔ Condutor M:N via autorização. Modelar Condutor como subclasse de Cliente quebraria o caso do condutor-funcionário de PJ que não é cliente. Modelar Condutor como entidade fraca de ClientePJ (versão anterior) causava duplicação quando a mesma pessoa aparecia como ClientePF e como condutor autorizado. (Ver A03.)
- **Considerada e descartada:** `Reserva/Locacao` como subclasses de um `Contrato` comum — compartilham pouca estrutura essencial, ciclos de vida distintos; a ligação via `Reserva_origina_Locacao` modela melhor o domínio.

## 5. Diagrama Mermaid

> Nota: o Mermaid é ilustrativo. A fonte normativa para cardinalidades (min,max), entidades fracas e atributos completos são as seções §2–§4.

```mermaid
erDiagram
    CLIENTE { int idCliente PK string nomeRazaoSocial string email string cidadeOrigem string tipoPessoa }
    CLIENTE_PF { string cpf string rg date dataNascimento string sexo }
    CLIENTE_PJ { string cnpj string inscricaoEstadual string nomeFantasia string responsavelContrato }
    CONDUTOR { string cpf PK string nome string cnh_numero string cnh_categoria date cnh_expiracao bool ativo }
    GRUPO { int idGrupo PK string codigo string nome string classeLuxo number franquiaKmDiaria }
    TARIFA_GRUPO { date dataInicioVigencia PK date dataFimVigencia number valorDiaria number valorKmExcedente }
    TIPO_VEICULO { int idTipoVeiculo PK string marca string modelo string versao string mecanizacao bool temArCondicionado bool adaptadoCadeirante }
    ACESSORIO { int idAcessorio PK string nome string descricao }
    VEICULO { int idVeiculo PK string placa string chassi string renavam string cor number kmAtual string situacao }
    PRONTUARIO { date dataAbertura PK string observacoesGerais }
    ITEM_PRONTUARIO { datetime dataRegistro PK string tipoEvento string descricao number kmNoEvento }
    FOTO { int idFoto PK string url string finalidade datetime dataCaptura }
    PATIO { int idPatio PK string codigo string nome string tipo string empresaOperadora }
    VAGA { string codigoAlfanumerico PK string setor string status }
    RESERVA { int idReserva PK datetime dataHoraReserva datetime retiradaPrevista datetime devolucaoPrevista string estado int posicaoFila string canal }
    LOCACAO { int idLocacao PK string numeroContrato datetime retiradaReal datetime devolucaoReal number kmSaida number kmChegada string nivelCombustivelSaida string nivelCombustivelChegada string politicaCombustivel number valorDiariaAplicada number valorKmExcedenteAplicado string status }
    PROTECAO_ADICIONAL { int idProtecao PK string nome number valorDiaria number franquia }
    COBRANCA { int idCobranca PK datetime dataEmissao string tipoCobranca string status }
    ITEM_COBRANCA { int numeroItem PK string descricao string tipoLancamento number quantidade number valorUnitario }

    CLIENTE ||--o| CLIENTE_PF : "especializa"
    CLIENTE ||--o| CLIENTE_PJ : "especializa"
    CLIENTE_PF ||--|| CONDUTOR : "eh"
    CLIENTE_PJ }o--o{ CONDUTOR : "autoriza"
    CLIENTE ||--o{ RESERVA : "realiza"
    CLIENTE ||--o{ LOCACAO : "firma"
    CONDUTOR ||--o{ LOCACAO : "dirige"
    RESERVA |o--o| LOCACAO : "origina"
    RESERVA }o--|| GRUPO : "mira grupo"
    RESERVA }o--o| TIPO_VEICULO : "mira tipo"
    RESERVA }o--o| VEICULO : "mira veículo"
    RESERVA }o--|| PATIO : "retirada_prevista"
    RESERVA }o--|| PATIO : "entrega_prevista"
    LOCACAO }o--|| PATIO : "retirada_prevista"
    LOCACAO }o--o| PATIO : "retirada_real"
    LOCACAO }o--|| PATIO : "entrega_prevista"
    LOCACAO }o--o| PATIO : "entrega_real"
    LOCACAO }o--|| VEICULO : "envolve"
    LOCACAO }o--o{ PROTECAO_ADICIONAL : "contrata"
    LOCACAO ||--o{ COBRANCA : "gera"
    RESERVA ||--o{ COBRANCA : "gera"
    COBRANCA |o--o{ COBRANCA : "estorna"
    COBRANCA ||--|{ ITEM_COBRANCA : "contém (fraca)"
    VEICULO }o--|| TIPO_VEICULO : "pertence"
    TIPO_VEICULO }o--|| GRUPO : "classificado"
    TIPO_VEICULO }o--o{ ACESSORIO : "possui"
    GRUPO ||--|{ TARIFA_GRUPO : "vigência (fraca)"
    VEICULO ||--|| PRONTUARIO : "possui (fraca)"
    PRONTUARIO ||--|{ ITEM_PRONTUARIO : "registra (fraca)"
    VEICULO ||--o{ FOTO : "possui (fraca)"
    FOTO }o--o{ LOCACAO : "vistoria"
    PATIO ||--|{ VAGA : "contém (fraca)"
    VEICULO |o--o| VAGA : "ocupa"
    VEICULO }o--|| PATIO : "origem"
```

## 6. Decisões de Modelagem

### 6.1 Decisões estruturais (herdadas da v1)

1. **Grupo como entidade, não atributo.** Alternativa: atributo em Veiculo/TipoVeiculo. Justificativa: o enunciado (item 12) centra os 4 relatórios em Grupo; preço varia no tempo (TarifaGrupo); descrição comercial tem vida própria. Ref.: Elmasri cap. 3, atributo vira entidade.
2. **TipoVeiculo separado de Veiculo.** Alternativa: embutir marca/modelo/cor em Veiculo. Justificativa: enunciado cita "Fiat Argo S-design... dez deles na frota"; reservas por tipo sem fixar instância. Ref.: cap. 3.
3. **TarifaGrupo como fraca histórica.** Alternativa: `valorDiaria` em Grupo. Justificativa: locação antiga preserva tarifa da época.
4. **Patio com atributo `tipo` em vez de especialização.** Alternativa: `Patio → {Proprio, Parceiro}`. Justificativa: única diferença é o operador; sem atributos distintos. Ref.: cap. 4, economia de especialização.
5. **Vaga fraca; ocupação como estado atual.** Alternativa: histórico de ocupação vaga-a-vaga. Justificativa: enunciado pede movimentação entre pátios (reconstruível via Locacao), não histórico de vagas. Pendência em §7.
6. **Reserva com Grupo (obrig.), TipoVeiculo (opc.), Veiculo (opc.).** Alternativa: três subclasses de Reserva. Justificativa: o enunciado é explícito quanto a essa granularidade progressiva. Consistência entre os três apontamentos é regra de integridade (R04, §7) — será CHECK/trigger na fase física, pois não é expressável em ER puro. (Ver A07.)
7. **Fila de espera como estado.** Alternativa: entidade FilaEspera. Justificativa: fila é estado transitório, não objeto autônomo. Ref.: cap. 10, não modelar interface.
8. **Múltiplas Cobrancas por Locacao (e agora também por Reserva).** Alternativa: Cobranca única com todos os itens. Justificativa: enunciado distingue inicial e ajuste final; no-show exige cobrança sem Locacao.
9. **Foto única com discriminador `finalidade`.** Alternativa: FotoPropaganda / FotoVistoria. Justificativa: mesma estrutura; discriminador basta. Domínio enumerado agora declarado em §2 (ver A02).
10. **Veiculo_origem_Patio explícito.** Alternativa: implícito. Justificativa: alimenta a "origem" do relatório de pátio (DW Parte II) e comporta evolução futura.

### 6.2 Decisões aplicadas nesta iteração (resposta aos achados ALTA)

11. **[A01] Snapshot de tarifa dentro de Locacao.**
    - **Decisão:** adicionar `valorDiariaAplicada` e `valorKmExcedenteAplicado` diretamente em Locacao, congelando a tarifa no momento da assinatura.
    - **Alternativas consideradas:** (a) relacionamento explícito `Locacao_aplica_TarifaGrupo` (1,1)→(0,N), preservando referência à entidade histórica; (b) deixar como estava e reconstruir por janela temporal.
    - **Justificativa:** o snapshot tem menor acoplamento — a Locacao fica autocontida para efeitos de faturamento e auditoria, imune a edições retroativas em TarifaGrupo (cenário 7 da matriz). A alternativa (a) introduziria um relacionamento obrigatório redundante com o par (Grupo, data) e exigiria sincronização extra. Referência: E&N cap. 3, discussão sobre atributos congelados para rastreabilidade histórica.

12. **[A02] Enumeração do domínio de `Foto.finalidade`.**
    - **Decisão:** domínio `{propaganda, vistoria_retirada, vistoria_devolucao, avaria_reportada}` declarado explicitamente em §2; relacionamento `Foto_vistoria_Locacao` passa a M:N (uma Locacao pode ter várias fotos de vistoria de retirada e de devolução; uma foto de avaria pode compor múltiplas disputas, embora raro).
    - **Alternativas consideradas:** reificar `VistoriaLocacao` como entidade fraca de Locacao com `tipo ∈ {retirada, devolucao}` e Fotos penduradas nela.
    - **Justificativa:** reificar adiciona uma entidade cujo único atributo distintivo seria o tipo e o timestamp (já em Foto.dataCaptura). A enumeração em Foto resolve a ambiguidade com complexidade mínima. CHECK na física garantirá que fotos de vistoria só existam vinculadas a uma Locacao. Ref.: E&N cap. 10, princípio da economia de entidades.

13. **[A03] Condutor promovido a entidade forte.**
    - **Decisão:** `Condutor` agora é entidade forte com `cpf` como PK natural. ClientePF mantém relacionamento 1:1 com Condutor (mesmo CPF). ClientePJ autoriza Condutores via M:N (`ClientePJ_autoriza_Condutor`). `Condutor_dirige_Locacao` aponta para Condutor forte.
    - **Alternativas consideradas:** (a) Condutor como subclasse de Cliente — quebra o caso do funcionário-condutor que não é cliente; (b) manter Condutor fraco de PJ e aceitar duplicação documentada em §7; (c) unificar ClientePF com Condutor via herança.
    - **Justificativa:** a promoção elimina a duplicação de CPF/CNH (cenário 5 da matriz) e resolve o caso de uma pessoa física aparecer simultaneamente como cliente PF e como condutor autorizado de uma PJ. Ref.: E&N cap. 3, seção 3.4; decisão de entidade forte vs. fraca guiada pela existência independente.

14. **[A04] Pátios desdobrados em previsto × real na Locacao.**
    - **Decisão:** quatro relacionamentos distintos em Locacao — `retirada_prevista` (1,1), `retirada_real` (0,1), `entrega_prevista` (1,1), `entrega_real` (0,1). Reserva mantém apenas os pátios previstos.
    - **Alternativas consideradas:** (a) manter pátio único e apenas divergir timestamps; (b) entidade `EventoPatio` com tipo.
    - **Justificativa:** sem essa distinção, a análise de aderência ao pátio planejado (mencionada no relatório 12.c) e a reconstrução da matriz de Markov (item 13) ficam incompletas — o modelo anterior perderia o fato de que o cliente trocou de pátio no balcão. Os pátios reais são nulos até a efetivação dos eventos, consistente com o ciclo de vida da Locacao. Ref.: E&N cap. 3, seção 3.5, relacionamentos com papéis distintos entre as mesmas entidades.

15. **[A05] Cobranca generalizada: Locacao XOR Reserva; auto-relacionamento de estorno.**
    - **Decisão:** Cobranca pode ligar-se a Locacao (0,1) OU a Reserva (0,1), com restrição "exatamente-um não-nulo" (R12). Adicionado auto-relacionamento `Cobranca_estorna_Cobranca` (0,1)/(0,N). Domínio de `tipoCobranca` ampliado para `{inicial, ajuste_final, no_show, cancelamento, estorno, avulsa}`. Domínio de `Reserva.estado` ampliado com `{cancelada, no-show, expirada}`.
    - **Alternativas consideradas:** (a) especialização `Cobranca → {CobrancaLocacao, CobrancaReserva}`; (b) manter Cobranca só ligada a Locacao e criar uma Locacao "fantasma" para no-show.
    - **Justificativa:** a especialização introduziria duas subclasses com estrutura idêntica, apenas divergindo no vínculo — mais pesado do que a restrição de disjunção via CHECK. A Locacao fantasma corromperia a semântica de Locacao (contrato efetivado). Ref.: E&N cap. 4, seção 4.7, discussão sobre relacionamentos mutuamente exclusivos. R12 migra para a fase física.

16. **[A06] Combustível e política de quilometragem.**
    - **Decisão:** adicionados em Locacao os atributos `nivelCombustivelSaida` e `nivelCombustivelChegada` (enumerado em oitavos, padrão do setor), e `politicaCombustivel` (enum `{cheio-cheio, cheio-qualquer, qualquer-qualquer}`).
    - **Alternativas consideradas:** (a) promover `politicaCombustivel` a atributo de Grupo; (b) modelar cada abastecimento como ItemProntuario.
    - **Justificativa:** política pode variar por contrato (mesma frota aceita políticas distintas conforme promoção/canal), portanto ficar em Locacao é mais flexível. Níveis de entrada/saída são parte do estado de entrega/devolução explicitamente citado no enunciado. Ref.: E&N cap. 3, atributos simples derivados do domínio de negócio.

17. **[A07] Consistência Grupo ↔ TipoVeiculo ↔ Veiculo na Reserva.**
    - **Decisão:** declarada como regra de integridade R04 (§7), a ser materializada como CHECK/trigger na fase física. Textualmente: quando Reserva aponta Veiculo, `Reserva.tipoVeiculo` (se informado) deve coincidir com `Veiculo.tipoVeiculo`, e `Reserva.grupo` deve coincidir com `Veiculo.tipoVeiculo.grupo`; quando Reserva aponta apenas TipoVeiculo, `Reserva.grupo = Reserva.tipoVeiculo.grupo`.
    - **Alternativas consideradas:** (a) reduzir Reserva a apontar apenas o nível mais específico informado (derivando os demais); (b) FK composta no lógico.
    - **Justificativa:** manter os três apontamentos explícitos preserva a intenção declarada do cliente (que reservou pensando em "um carro do Grupo A" mesmo que o sistema tenha pré-alocado uma placa específica); regras de integridade triádicas fogem do ER puro e são o caso canônico de CHECK/trigger. Ref.: E&N cap. 9, regras de integridade não-estruturais.

18. **[M03→resolvido na v2 do lógico] Cor movida de TipoVeiculo para Veiculo.**
    - **Decisão:** atributo `cor` passa a pertencer a `Veiculo` (não mais a `TipoVeiculo`). Corrige a divergência apontada por ALTA-01 da revisão adversarial do lógico (`docs/revisao-logico.md`).
    - **Alternativas consideradas:** manter em TipoVeiculo (opção original): causava explosão de tipos a cada repintura. Reificar `Pintura` como entidade histórica: overkill para o escopo.
    - **Justificativa:** cor é propriedade física da instância — um Fiat Argo branco e um Fiat Argo preto são o mesmo tipo comercial com instâncias pintadas diferente. Este ajuste resolve M03 (antes tratado como pendência consciente em §7.2) sem alterar relacionamentos; apenas migra um atributo. Ref.: E&N cap. 3, granularidade de atributos (propriedade de instância vs. propriedade de tipo).

## 7. Pendências e Suposições

### 7.1 Tabela consolidada de regras de integridade para fase física

| # | Regra | Origem |
|---|-------|--------|
| R01 | Todo Condutor ligado a uma Locacao deve estar ativo, com CNH válida na data de retirada e categoria compatível com `Veiculo.tipoVeiculo` | §7.3 + M08 |
| R02 | Não-sobreposição de locações por veículo (intervalos `[retiradaReal, devolucaoReal]`) | M04 |
| R03 | Não-sobreposição de reservas confirmadas por veículo específico | M04 |
| R04 | Consistência Grupo ↔ TipoVeiculo ↔ Veiculo na Reserva (ver 6.2.17) | A07 |
| R05 | CNH válida no momento da retirada; log em Locacao via atributos `cnhValidadaEm`/`cnhValidadeNaRetirada` (a considerar na fase lógica) | M08 |
| R06 | Vaga ocupada por no máximo um veículo (UNIQUE em `veiculo_id` na tabela-ponte) | §6.1.5 + M05 |
| R07 | `Patio.tipo` ∈ `{proprio, parceiro}` | §7.4 |
| R08 | Enumerações de `estado`, `status`, `finalidade`, `tipoCobranca`, `nivelCombustivel*`, `politicaCombustivel`, `tipoPessoa`, `Veiculo.situacao` conforme domínios declarados em §2 | B03 |
| R09 | Não sobreposição de vigências de TarifaGrupo para o mesmo Grupo | M09 |
| R10 | `dataHoraDevolucaoPrevista > dataHoraRetiradaPrevista` em Reserva e Locacao; idem para reais | — |
| R11 | `kmChegada ≥ kmSaida` em Locacao | — |
| R12 | Toda Cobranca liga-se a EXATAMENTE UMA de `{Locacao, Reserva}` (CHECK `(locacao_id IS NOT NULL) XOR (reserva_id IS NOT NULL)`) | A05 |
| R13 | Unicidade de `Locacao.numeroContrato` | B05 |
| R14 | Fotos com `finalidade ∈ {vistoria_retirada, vistoria_devolucao, avaria_reportada}` devem participar obrigatoriamente de `Foto_vistoria_Locacao`; fotos com `finalidade = propaganda` não participam | A02 |
| R15 | Cobranca de tipo `estorno` deve ter vínculo não-nulo em `Cobranca_estorna_Cobranca`; demais tipos têm vínculo nulo | A05 |
| R16 | `valorDiariaAplicada` e `valorKmExcedenteAplicado` em Locacao congelam a tarifa do Grupo vigente em `dataHoraRetiradaPrevista`; ETL e auditoria dependem disso | A01 |
| R17 | `Condutor_dirige_Locacao` obrigatório; quando Cliente é PF, Condutor deve ser o próprio (mesmo CPF); quando PJ, Condutor deve estar em `ClientePJ_autoriza_Condutor` ativo para aquele cliente | A03 |
| R18 | Quando `finalidade = vistoria_devolucao`, `Foto.dataCaptura ≥ Locacao.dataHoraDevolucaoReal`; análogo para retirada | A02 |

### 7.2 Pendências conscientes (achados MÉDIOS e BAIXOS assumidos — não corrigidos nesta iteração)

1. **[M01] Cliente estrangeiro sem CPF/CNPJ** — a especialização atual não cobre turistas com passaporte. Assumido como fora de escopo desta Parte I; evolução futura pode admitir `tipoDocumento ∈ {CPF, passaporte}` em ClientePF.
2. **[M02] Histórico de fila de espera** — `posicaoFila` é mutável; desistências não ficam rastreadas. Aceito como limitação; se o DW (Parte II) precisar, será capturado por CDC.
3. **[M04] Sobreposição temporal de Locacao** — formalizada como R02; textual no conceitual, CHECK na física.
4. **[M05] Ocupação de Vaga única** — cardinalidade (0,1)/(0,1) será enforçada com UNIQUE na fase lógica (R06).
5. **[M06] Origem histórica de Veiculo após venda de empresa** — `Veiculo_origem_Patio` é estático; para relatórios em janelas passadas, considerar snapshot `origemNoMomento` em Locacao na fase lógica.
6. **[M07] Meios de pagamento e log de transições de Cobranca** — fora de escopo; integração financeira externa.
7. **[M08] CNH vence durante locação longa** — atributos `cnhValidadaEm`/`cnhValidadeNaRetirada` em Locacao a considerar no lógico; não modelados no conceitual.
8. **[M09] Sobreposição de vigências de TarifaGrupo** — formalizada como R09.
9. **[B01] `idade` derivado em ClientePF** — mantido como `{D}`, não materializado.
10. **[B02] `valorTotal` derivado em Cobranca** — fórmula: soma de `ItemCobranca.valorTotal` filhos.
11. **[B03] Domínios enumerados** — todos declarados em §2 (parcialmente atendido nesta iteração).
12. **[B04] Acessório em Veiculo específico** — escopo: acessório = característica de fábrica via TipoVeiculo.
13. **[B05] Unicidade de `numeroContrato`** — R13.
14. **[B06] Divergências Mermaid × texto** — nota explícita agora em §5 declarando o texto como normativo.

### 7.3 Regras de negócio textuais (não expressáveis em ER)

1. Bloqueio de CNH vencida é regra transacional (R01, R05).
2. Tarifa assumida uniforme por Grupo no momento da locação (sem diferenciação por pátio/canal); o snapshot em Locacao acomoda futuras variações.
3. Vaga só existe para `Patio.tipo = proprio`; pátios parceiros são apenas referenciais para retirada/entrega.
4. `Reserva_mira_Veiculo` é uso raro mas mantido (cadeirante, adaptações).
5. `adaptadoCadeirante` é booleano em TipoVeiculo; se houver filas específicas por acessibilidade, promover a entidade.
6. Endereço modelado como atributo composto; promover a entidade se surgirem múltiplos endereços por cliente.
7. Histórico de ocupação de vagas não modelado; movimentação entre pátios (para Markov) é derivável de `Locacao_retirada_real_Patio` → `Locacao_entrega_real_Patio` (ver A04).
