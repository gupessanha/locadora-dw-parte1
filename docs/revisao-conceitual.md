# Revisão Adversarial — Fase Conceitual

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo:**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato revisado:** `conceitual/modelo-conceitual.md`
**Data da revisão:** 2026-04-18
**Postura:** adversarial — o objetivo é quebrar o modelo, não endossá-lo.

**Sumário dos achados:**
- Severidade ALTA: 7
- Severidade MÉDIA: 9
- Severidade BAIXA: 6

---

## Achados — Severidade ALTA

### [SEV: alta] A01 — Fotografia de tarifa no momento da locação não está materializada

**Onde:** §3 relacionamento 14 (`TipoVeiculo_classificado_Grupo`), §3 relacionamento 25 (`Grupo_vigencia_TarifaGrupo`), §2 entidade 16 (Locacao).
**Descrição:** A Locacao não tem nenhum relacionamento direto com uma `TarifaGrupo` específica. O modelo assume que, dado `Locacao.dataHoraRetiradaReal` e o Grupo do Veiculo associado, dá para reconstruir qual `TarifaGrupo` estava vigente. Mas se a vigência futura for editada/corrigida retroativamente, ou se uma tarifa foi aplicada com desconto manual, o "preço cobrado na época" deixa de ser recuperável.
**Reprodução:** Locação iniciada em 15/03/2025 para Grupo B. TarifaGrupo vigente (01/01/2025–31/12/2025) = R$120/dia. Em 10/04/2026 alguém edita o registro para R$140/dia (correção de cadastro). Relatório de faturamento histórico passa a mostrar valor errado; `ItemCobranca.valorUnitario` continua certo mas perde-se a rastreabilidade "que tarifa gerou isso".
**Impacto:** Relatório 12.b (controle das locações com valores) e relatório 12.d (grupos mais alugados, se cruzado com receita). Também quebra auditoria.
**Recomendação:** Adicionar relacionamento explícito `Locacao_aplica_TarifaGrupo` (1,1)→(0,N) OU copiar `valorDiariaAplicada` e `valorKmExcedenteAplicado` para a Locacao no momento da assinatura. Anotar em §7.

---

### [SEV: alta] A02 — Distinção vistoria retirada × vistoria devolução em Foto está ambígua

**Onde:** §2 entidade 12 (Foto), §3 relacionamento 24 (`Foto_vistoria_Locacao`).
**Descrição:** Foto tem atributo `finalidade` (valores não enumerados) e relacionamento opcional com Locacao. O enunciado cita explicitamente "fotos de entrega e devolução". Não há como distinguir se uma foto de vistoria é da retirada ou da devolução, nem garantir pareamento. O enumerado de `finalidade` não é declarado.
**Reprodução:** Locacao L com 8 fotos de vistoria. Cliente reclama que carro foi devolvido riscado. Perito precisa saber quais fotos são "antes" e quais são "depois". Modelo atual não responde.
**Impacto:** Operação (disputas jurídicas), não diretamente os relatórios, mas é requisito de negócio explicitamente mencionado no enunciado.
**Recomendação:** Enumerar `finalidade` ∈ {propaganda, vistoria_retirada, vistoria_devolucao, avaria_reportada} em §2. Opcionalmente, reificar `VistoriaLocacao` como entidade fraca de Locacao com tipo ∈ {retirada, devolucao} e fotos penduradas nela. Mínimo: declarar o domínio enumerado aqui e já apontar como CHECK em §7.

---

### [SEV: alta] A03 — Condutor não tem unicidade de CPF entre ClientesPJ e colisão com ClientePF

**Onde:** §2 entidade 4 (Condutor), §4 especialização.
**Descrição:** Condutor é fraco de ClientePJ com chave parcial CPF. Nada impede que o mesmo CPF seja condutor de duas PJs distintas (ok, faz sentido), mas também nada garante que o CPF de um Condutor não corresponda a um ClientePF já cadastrado — e o relacionamento `Condutor_dirige_Locacao` não está unificado com `Cliente_firma_Locacao` quando o condutor também é PF cliente. Há duplicação de pessoa física no sistema.
**Reprodução:** João (CPF 111) é cliente PF com CNH cadastrada. Empresa ACME (PJ) cadastra João como condutor autorizado. Agora há dois registros de CNH para a mesma pessoa, que podem divergir (uma vencida, outra não). Qual vale?
**Impacto:** Integridade, relatório 12.d (cruzamento com origem do cliente), análise de Markov por pessoa. Também impacto regulatório (DETRAN vê um único condutor).
**Recomendação:** Ou (a) Condutor é entidade forte, referenciada tanto por ClientePJ (M:N "autoriza") quanto por Locacao; ClientePF é também um Condutor. Ou (b) declarar em §7 que a duplicação é aceita e justificar. A recomendação (a) é mais limpa e será mais simples na fase lógica.

---

### [SEV: alta] A04 — Relacionamentos `Reserva_entrega_em_Patio` e `Locacao_entrega_em_Patio` não capturam devolução em pátio não planejado (pátio C)

**Onde:** §3 relacionamentos 9, 11.
**Descrição:** Só há um pátio de entrega por Locacao e um por Reserva. A diferença entre "previsto" e "realizado" está só nos datetimes, não no pátio. Se o cliente marcou entrega no Galeão (previsto), mas devolve no Barra Shopping por imprevisto, não há como distinguir previsto × realizado de pátio.
**Reprodução:** Reserva: retirada Galeão, entrega Galeão. Locacao: retirada Galeão, entrega... o sistema registra Barra Shopping. Quando a consultoria for rodar Markov, vai usar Barra como destino real (correto). Mas perde-se o fato de que a Reserva previu Galeão — logo não dá para calcular "taxa de aderência ao pátio planejado".
**Impacto:** Análise de Markov (item 13) funciona com realizado, ok. Mas o relatório 12.c (controle de reservas incluindo pátio de retirada) e análise "aderência planejado × realizado" ficam incompletos.
**Recomendação:** Desdobrar em Locacao: `Locacao_entrega_prevista_Patio` (1,1) + `Locacao_entrega_real_Patio` (0,1). Análogo para retirada (cliente pode trocar de pátio de retirada no balcão). Declarar explicitamente em §3.

---

### [SEV: alta] A05 — Sem captura de cancelamento, no-show e estornos — relatórios e cobranças ficam cegos

**Onde:** §2 entidade 15 (Reserva), §2 entidade 18 (Cobranca), §2 entidade 19 (ItemCobranca), §7 pendência 4.
**Descrição:** §7.4 delega multa de cancelamento para `ItemCobranca` avulsa, mas uma Cobranca só existe via `Locacao_gera_Cobranca` (1,1)/(1,N). Logo, uma Reserva cancelada que nunca virou Locacao NÃO TEM como emitir cobrança de multa de no-show. Análogo para estorno: `Cobranca.tipoCobranca` existe mas nada amarra estorno à cobrança original.
**Reprodução:** Cliente reserva, paga R$200 de pré-reserva, não aparece no dia. Locadora quer cobrar R$100 de no-show e estornar R$100. Modelo atual: não há Locacao → não há Cobranca → não há ItemCobranca. Reserva `estado=no-show` só registra que aconteceu, não o financeiro.
**Impacto:** Relatório 12.c (controle de reservas) perde visibilidade financeira; cobrança real é incompletamente modelada.
**Recomendação:** Permitir que Cobranca se ligue alternativamente a Reserva OU Locacao (especialização ou dois FKs opcionais com CHECK de exatamente-um). Adicionar `Cobranca_estorna_Cobranca` auto-relacionamento (0,1)/(0,N). Declarar estados `{cancelada, no-show, expirada}` em Reserva.estado.

---

### [SEV: alta] A06 — Ausência de combustível e quilometragem livre/limitada impede cobrança correta

**Onde:** §2 entidade 16 (Locacao), §2 entidade 5 (Grupo).
**Descrição:** Grupo tem `franquiaKmDiaria` e TarifaGrupo tem `valorKmExcedente` — bom. Mas não há `nivelCombustivelSaida` e `nivelCombustivelChegada` em Locacao. É fato corriqueiro no setor (tanque cheio/tanque vazio) e vira `ItemCobranca` (reabastecimento).
**Reprodução:** Cliente retira com tanque cheio, devolve com 1/4. Locadora cobra diferença. Modelo não tem onde registrar os níveis.
**Impacto:** Relatório 12.b (valor da locação) e operação. Item explicitamente presente em qualquer locadora real (mencionado no enunciado §Locadora: "estado de entrega e de devolução").
**Recomendação:** Adicionar `nivelCombustivelSaida`, `nivelCombustivelChegada` (enum ou fração) em Locacao. Opcionalmente amarrar `politicaCombustivel` (cheio-cheio | cheio-qualquer | qualquer-qualquer) na Locacao ou Grupo.

---

### [SEV: alta] A07 — Relacionamentos múltiplos Reserva→{Grupo, TipoVeiculo, Veiculo} sem restrição de consistência

**Onde:** §3 relacionamentos 5, 6, 7; §6.7.
**Descrição:** Reserva pode apontar para um Grupo obrigatório + opcionalmente um TipoVeiculo + opcionalmente um Veiculo. Nada no modelo garante que o TipoVeiculo escolhido pertence ao Grupo escolhido, nem que o Veiculo escolhido é do TipoVeiculo (e logo do Grupo). Vetor de corrupção de dados.
**Reprodução:** Reserva aponta Grupo A (econômico), TipoVeiculo Argo (Grupo A, ok), mas Veiculo placa XYZ-0001 é um Corolla (Grupo C). Modelo aceita.
**Impacto:** Relatórios 12.a/b/c/d com contagem por Grupo ficam errados; Markov pega Grupo errado.
**Recomendação:** Anotar em §7 que FK composta ou CHECK triplo é necessária na fase física. Alternativa conceitual: manter apenas o relacionamento mais específico (se Veiculo informado, deriva-se TipoVeiculo e Grupo). Declarar isso explicitamente.

---

## Achados — Severidade MÉDIA

### [SEV: média] M01 — Cliente estrangeiro sem CPF/CNPJ não cabe na especialização

**Onde:** §2 entidades 2 e 3, §4.
**Descrição:** Especialização total e disjunta em {PF, PJ} com CPF e CNPJ como atributos presumidamente obrigatórios. Turistas com passaporte e carteira internacional não cabem. Enunciado não exige, mas aeroporto Galeão sugere fluxo internacional forte.
**Reprodução:** Turista alemão chega no Galeão com passaporte e driver's license. Não tem CPF. Sistema rejeita cadastro.
**Impacto:** Operação; relatório 12.c (cidade de origem do cliente) perde casos.
**Recomendação:** Ou admitir CPF nullable com discriminador `documentoEstrangeiro`, ou renomear a subclasse para `ClientePessoaFisica` com subatributo `tipoDocumento ∈ {CPF, passaporte}`. Declarar escolha em §7.

---

### [SEV: média] M02 — Fila de espera como atributo perde histórico

**Onde:** §2 entidade 15 (`posicaoFila`), §6.9.
**Descrição:** §6.9 justifica fila como estado transitório, mas o enunciado fala em "desistência" — ou seja, interessa rastrear quem entrou e saiu da fila, com timestamp. `posicaoFila` é mutável e reescrevível; histórico é perdido.
**Reprodução:** Cliente X entra na fila posição 3 em 10/04, cliente Y desiste em 11/04, X passa para 2. Em 01/05 gestor quer saber quantos desistiram em abril e em qual posição estavam. Modelo não responde.
**Impacto:** Análise gerencial fora dos 4 relatórios, mas enunciado menciona explicitamente desistência. Item 12.c pode querer isso.
**Recomendação:** Adicionar entidade fraca `HistoricoFila` dependente de Reserva com (timestamp, evento ∈ {entrou, reordenado, desistiu, atendido}, posicao). Ou anotar em §7 como pendência consciente.

---

### [SEV: média] M03 — Cor como atributo de TipoVeiculo causa explosão de tipos

**Onde:** §2 entidade 7 (TipoVeiculo), §6.2.
**Descrição:** §6.2 junta cor ao TipoVeiculo. Uma locadora repinta veículos (acidentes, marketing) — a cor muda sem mudar o "tipo". Duas Fiat Argo S-design brancas e uma preta geram dois TipoVeiculo distintos apenas pela cor.
**Reprodução:** Frota adquire 10 Argos brancos. Seis meses depois, 2 são repintados de preto. Preciso criar novo TipoVeiculo "Argo preto" e migrar 2 Veiculos; histórico de reservas que apontavam "Argo branco" vira inconsistente.
**Impacto:** Relatório 12.a (controle de pátio agrupado por marca/modelo/mecanização) fica fragmentado; reservas "mira TipoVeiculo" tornam-se instáveis.
**Recomendação:** Mover cor para Veiculo. TipoVeiculo fica marca+modelo+versão+anoModelo+mecanização+portas+lotação. Acessórios ficam como estão.

---

### [SEV: média] M04 — Sobreposição temporal de Locacao no mesmo veículo não é expressa

**Onde:** §3 relacionamento 12, §7.9.
**Descrição:** §7.9 declara como restrição textual, mas não há sequer a regra formalizada com atributos de intervalo. Cardinalidade `(1,1)/(0,N)` diz apenas que cada Locacao tem um Veiculo; nada impede duas locações abertas simultâneas para o mesmo Veiculo.
**Reprodução:** Placa ABC-1234 com Locacao L1 em aberto (sem `devolucaoReal`) e o balcão cria L2 para o mesmo veículo. Modelo aceita.
**Impacto:** Análise de Markov (fluxo sai duas vezes do mesmo pátio), relatórios 12.b (contagem dupla).
**Recomendação:** Explicitar a restrição em §7 com notação formal (ex.: NOT EXISTS L1, L2 tais que L1.veiculo = L2.veiculo ∧ intervalos se sobrepõem). Marcar para trigger/constraint na fase física. Mesma regra vale para Reservas confirmadas + Locacoes.

---

### [SEV: média] M05 — Vaga com ocupação única em (1,1)/(1,1) pode aceitar ambiguidade

**Onde:** §3 relacionamento 16 (`Veiculo_ocupa_Vaga`), §6.6.
**Descrição:** Cardinalidade `(0,1)/(0,1)` + atributo `desdeQuando`. "Estado atual" é ok, mas ER pura não impede que duas tuplas do relacionamento existam simultâneas para a mesma Vaga se a semântica for relaxada para histórico.
**Reprodução:** Veículo A registra ocupação da Vaga 01 em T1. Veículo B registra ocupação da Vaga 01 em T2 (sem remover A). Modelo ER puro não diz quem sai.
**Impacto:** Relatório 12.a (controle de pátio) pode contar a mesma vaga duas vezes.
**Recomendação:** Enfatizar em §7 que a cardinalidade max-1 é enforçável via UNIQUE na fase lógica (`veiculo_id` único em ocupacao_vaga_corrente). Manter a modelagem como está é aceitável, mas a nota textual deve existir.

---

### [SEV: média] M06 — Veiculo_origem_Patio não cobre venda de empresa/baixa

**Onde:** §3 relacionamento 18 (`Veiculo_origem_Patio`), §6.12.
**Descrição:** Relacionamento 1:N estático. Se a empresa parceira é vendida, ou se um veículo é transferido entre empresas do consórcio, a "origem" muda — e histórico anterior some.
**Reprodução:** Veiculo X foi adquirido pela Empresa-Galeão em 2024. Em 2026 a Empresa-Galeão vende parte da frota para Empresa-Barra. Atualizar `Veiculo_origem_Patio` apaga a origem antiga; relatório 12.a de 2024 passa a classificar X como "Barra" retroativamente.
**Impacto:** Relatório 12.a (controle de pátio por origem) em janelas passadas perde fidelidade.
**Recomendação:** Transformar em relacionamento com vigência (atributos `dataInicio`, `dataFim`), ou declarar em §7 que "origem" é congelada no momento da locação via atributo Locacao.origemVeiculoNoMomento (snapshot). O enunciado (12.a) pede "origem" — precisa estar certo em janelas temporais.

---

### [SEV: média] M07 — Cobrança sem meios de pagamento/log quebra conciliação

**Onde:** §2 entidade 18 (Cobranca), §7.3.
**Descrição:** §7.3 descarta meios de pagamento. Mas cobrança tem `status` sem log de transição. Um Relatório 12.b com "quanto foi pago × quanto foi cobrado" não sai.
**Reprodução:** Cobrança C1 emitida R$500, status="pendente". Cliente paga R$300 parcelado. Status muda para "parcial". Quando virou parcial? Quanto ainda falta?
**Impacto:** Conciliação financeira; não é um dos 4 relatórios, mas afeta a credibilidade do OLTP como fonte do DW.
**Recomendação:** Ou adicionar entidade `Pagamento` (dataPag, valor, meio) associada a Cobranca, ou declarar explicitamente em §7 que status é a única visibilidade e que integração com financeiro externo está fora do escopo.

---

### [SEV: média] M08 — CNH vencida não tem campo de validação de retirada

**Onde:** §2 entidade 2 (ClientePF.cnh), §2 entidade 4 (Condutor.cnh), §7.7.
**Descrição:** §7.7 diz "regra transacional" — ok, mas o modelo não tem onde registrar "CNH checada em 10/04/2025 e estava válida". Se a CNH vence durante a locação (locação longa), não há registro.
**Reprodução:** Condutor com CNH vence em 20/04. Locacao de 15/04 a 25/04. Sistema libera em 15/04 (ok). Em 25/04 o condutor dirige com CNH vencida. Auditoria quer saber.
**Impacto:** Regulatório; relatório 12.b pode ser filtrado por validade de CNH.
**Recomendação:** Adicionar atributo `cnhValidadaEm` e `cnhValidadeNaRetirada` em Locacao, ou deixar como item do Prontuario/Log. Declarar escolha em §7.

---

### [SEV: média] M09 — Múltiplas vigências de TarifaGrupo podem se sobrepor

**Onde:** §2 entidade 6 (TarifaGrupo).
**Descrição:** Chave parcial `dataInicioVigencia`. `dataFimVigencia` é atributo comum. Nada impede que duas tarifas do mesmo Grupo tenham intervalos sobrepostos, criando ambiguidade sobre "qual valia em 10/04".
**Reprodução:** Grupo B: Tarifa1 (01/01 → 31/12), Tarifa2 (01/06 → 30/06, promocional). Ambas ativas em junho. Qual reserva aplica?
**Impacto:** A01 (fotografia de tarifa) piora; relatório de receita dá valores diferentes conforme escolha.
**Recomendação:** Declarar em §7 a regra "não sobreposição de vigências por Grupo". Ou permitir sobreposição e exigir campo `prioridade` em TarifaGrupo. Documentar a escolha.

---

## Achados — Severidade BAIXA

### [SEV: baixa] B01 — Atributo derivado `idade` em ClientePF é trivial e dispensável

**Onde:** §2 entidade 2.
**Descrição:** `idade {D}` derivado de `dataNascimento` polui o modelo. Em ER conceitual pode passar, mas é ruído.
**Impacto:** Estilo.
**Recomendação:** Remover ou manter explicitamente como {D} (está marcado, ok — apenas mencionar em §7 que não materializa).

---

### [SEV: baixa] B02 — `valorTotal` derivado em Cobranca é redundante com soma de ItemCobranca

**Onde:** §2 entidade 18.
**Descrição:** Marcado {D}, ok — mas depende de ItemCobranca que também tem `valorTotal` {D}. Duas derivações em cascata.
**Impacto:** Estilo/coerência.
**Recomendação:** Manter, mas explicitar a fórmula de derivação em §7.

---

### [SEV: baixa] B03 — Enum de `estado` (Reserva), `status` (Locacao, Cobranca), `tipo` (Patio) sem domínio declarado

**Onde:** §2 entidades 13, 15, 16, 18.
**Descrição:** Vários strings com semântica enum, nenhum domínio declarado no conceitual. Adiado para CHECK na física, mas o conceitual deveria listá-los.
**Impacto:** Risco de incoerência entre doc conceitual e script SQL.
**Recomendação:** Adicionar em cada atributo a lista de valores válidos no próprio §2.

---

### [SEV: baixa] B04 — Acessórios como M:N com TipoVeiculo não comporta acessório em veículo específico

**Onde:** §3 relacionamento 15.
**Descrição:** Acessórios ligados ao TipoVeiculo. Se um veículo específico recebe um acessório pós-venda (ex.: tag de pedágio), não cabe.
**Impacto:** Operação de frota; não afeta 4 relatórios.
**Recomendação:** Permitir `Veiculo_possui_Acessorio` adicional, ou declarar escopo (acessório=característica de fábrica). §7.

---

### [SEV: baixa] B05 — Número do contrato sem unicidade declarada

**Onde:** §2 entidade 16 (`numeroContrato`).
**Descrição:** Atributo distinto de PK mas sem nota de unicidade. Contrato é documento legal.
**Impacto:** Leve; reforçar como UNIQUE na física.
**Recomendação:** Marcar em §7 como UNIQUE.

---

### [SEV: baixa] B06 — Diagrama Mermaid diverge do texto em alguns atributos

**Onde:** §5 (Mermaid) vs §2.
**Descrição:** No Mermaid, CLIENTE tem `tipoPessoa` explícito; no §2 está implícito no discriminador. ITEM_CONTROLE/ITEM_COBRANCA não mostra todos os atributos listados. Mermaid não representa fraca × forte nem (min,max). Isso é limitação da notação, mas pode confundir o leitor.
**Impacto:** Clareza.
**Recomendação:** Nota no início do §5: "o Mermaid é ilustrativo; a fonte normativa são §§2–4". Já existe parcialmente; deixar mais explícito.

---

## Regras a materializar como CHECK/trigger na fase física (consolidado)

| # | Regra | Origem |
|---|-------|--------|
| R01 | Condutor obrigatório sse Cliente é PJ | §7.1 |
| R02 | Não-sobreposição de locações por veículo | §7.9 + M04 |
| R03 | Não-sobreposição de reservas confirmadas por veículo | M04 |
| R04 | Consistência Grupo ↔ TipoVeiculo ↔ Veiculo na Reserva | A07 |
| R05 | CNH válida no momento da retirada | §7.7 + M08 |
| R06 | Vaga ocupada por no máximo um veículo | §6.6 + M05 |
| R07 | `ReservaPatioRetirada.tipo` ∈ próprio ∪ parceiros válidos | §7.8 |
| R08 | Enumerações de estado/status/finalidade/tipoCobranca | B03 |
| R09 | Não sobreposição de vigências de TarifaGrupo | M09 |
| R10 | `dataHoraDevolucaoPrevista > dataHoraRetiradaPrevista` em Reserva e Locacao | — |
| R11 | `kmChegada ≥ kmSaida` | — |
| R12 | Cobranca → Locacao OU Reserva, exatamente-um, quando A05 for adotado | A05 |
| R13 | Unicidade de `numeroContrato` | B05 |
| R14 | Em `Locacao_origina_Reserva`, patio/tipo/grupo da Reserva devem ser compatíveis com Locacao (ou ter motivo de desvio) | A04 |

---

## Cenários testados (matriz adversarial)

| # | Cenário | Resultado |
|---|---------|-----------|
| 1 | Walk-in sem reserva | PASSA — `Reserva_origina_Locacao` opcional cobre |
| 2 | Reserva vira no-show com multa | FALHA — A05 (Cobranca só via Locacao) |
| 3 | Devolução em pátio C (não planejado) | FALHA PARCIAL — A04 (pátio único previsto/real) |
| 4 | PJ com múltiplos condutores autorizados | PASSA — ClientePJ_possui_Condutor (1,N) |
| 5 | Condutor que é também cliente PF | FALHA — A03 (duplica pessoa) |
| 6 | CNH vence durante locação | FALHA PARCIAL — M08 |
| 7 | TarifaGrupo muda retroativamente | FALHA — A01 |
| 8 | Veículo sinistrado/baixado | PASSA — `Veiculo.situacao`; locações antigas preservadas |
| 9 | Foto retirada × foto devolução | FALHA — A02 |
| 10 | Overbooking de veículo específico | FALHA PARCIAL — M04 (restrição só textual) |
| 11 | Fila com desistências históricas | FALHA PARCIAL — M02 |
| 12 | Cor muda (repintura) | FALHA — M03 (explode TipoVeiculo) |
| 13 | Cliente estrangeiro | FALHA PARCIAL — M01 |
| 14 | Cobrança inicial + ajuste final | PASSA — múltiplas Cobrancas |
| 15 | Combustível na saída/chegada | FALHA — A06 |
| 16 | Origem do veículo em janela histórica após venda de empresa | FALHA PARCIAL — M06 |
| 17 | Markov recuperável de Locacao.patio_saida → Locacao.patio_chegada | PASSA com ressalvas — requer locações fechadas (status=concluída); abertas e canceladas após retirada precisam tratamento em ETL |
| 18 | Relatório 12.a (controle de pátio por grupo/origem) | FALHA PARCIAL — M06 (origem fica estática) |
| 19 | Relatório 12.b (locações por grupo, tempo) | PASSA |
| 20 | Relatório 12.c (reservas por grupo, pátio, cidade origem) | PASSA com ressalvas — M02 se quiser desistências |
| 21 | Relatório 12.d (grupos × origem cliente) | PASSA |

---

## Itens que BLOQUEIAM avanço para a fase lógica

- **A01** (tarifa congelada) — decidir agora se há relacionamento explícito ou snapshot em Locacao; afeta chaves da fase lógica.
- **A03** (Condutor × ClientePF) — a escolha de identidade unificada ou duplicada muda a estrutura relacional de cabo a rabo.
- **A04** (pátio previsto × real) — sem isso, a fase lógica já parte errada para Markov e 12.c.
- **A05** (cobrança ligada a Reserva) — muda a cardinalidade de Cobranca.
- **A07** (consistência Grupo/Tipo/Veiculo na Reserva) — decisão sobre FK composta na física precisa nascer no conceitual.

Os demais podem ser tratados como anotações em §7 e resolvidos na lógica/física sem retrabalho estrutural.

---

## Veredito

Modelo **REPROVADO** para seguir à fase lógica sem uma rodada de correção. Não é um modelo ruim — a espinha dorsal (especialização Cliente, TipoVeiculo × Veiculo, TarifaGrupo histórica, Cobranca plural) está bem fundamentada e cita E&N corretamente. Mas há sete achados de severidade alta, dos quais cinco são estruturais e pioram se carregados para a lógica/física. Recomenda-se:

1. Humano aprova ou rejeita os 7 achados altos;
2. Modelador-conceitual aplica as correções aprovadas;
3. Nova revisão rápida (apenas dos pontos revisitados);
4. Só então `projetista-relacional` entra.

Pequenos achados (B01–B06) e vários médios (M01, M02, M07, M08, M09) podem ser anotados em §7 sem bloqueio, desde que explicitamente assumidos como pendências conscientes.
