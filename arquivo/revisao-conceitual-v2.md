# Revisão Adversarial — Fase Conceitual (v2)

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo:**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato revisado:** `conceitual/modelo-conceitual.md` (iteração v2)
**Revisão anterior:** `docs/revisao-conceitual.md` (v1, 7 ALTOS + 9 MÉDIOS + 6 BAIXOS)
**Data:** 2026-04-18
**Postura:** adversarial — verificar se as correções A01–A07 resolvem de fato, caçar regressões e reavaliar pendências.

**Sumário executivo:**
- A01–A07 verificados: 5 RESOLVIDOS, 2 PARCIAIS (A02, A05)
- Regressões / achados NOVOS: 3 SEV alta (N01, N02, N03), 4 SEV média (N04–N07), 2 SEV baixa (N08, N09)
- Pendências v1 reavaliadas: 4 aliviadas, 10 inalteradas, 1 obsoleta, 0 agravadas

---

## Seção 1 — Verificação das correções A01–A07

### A01 — Fotografia de tarifa na Locacao

**Veredito:** RESOLVIDO (com ressalva → ver N01).

**Justificativa.** A v2 adiciona `valorDiariaAplicada` e `valorKmExcedenteAplicado` como atributos locais da Locacao (§2 entidade 16) e formaliza R16 em §7.1. O valor cobrado fica imune a edições retroativas em TarifaGrupo. A decisão está justificada em §6.2.11 com alternativas discutidas — bom.

**Cenário de teste.** Locação L inicia 15/03/2025, Grupo B, snapshot congela R$120/dia. Em 10/04/2026 alguém edita a TarifaGrupo vigente para R$140/dia. A Locacao L continua mostrando R$120 — o relatório de faturamento histórico permanece correto. PASSA.

**Ressalva (vira N01):** o snapshot é um único par `(diaria, km)` por Locacao. Se a locação for estendida (item 11 do enunciado contempla ajustes no contrato) e atravessar um corte de vigência, o modelo não acomoda dois trechos a preços diferentes. Ver N01.

---

### A02 — Enumeração de `Foto.finalidade`

**Veredito:** PARCIAL.

**Justificativa.** O domínio foi declarado (§2 entidade 12): `{propaganda, vistoria_retirada, vistoria_devolucao, avaria_reportada}`. A regra R14 exige participação em `Foto_vistoria_Locacao` conforme a finalidade, e R18 amarra consistência temporal. Isso resolve o ponto estrutural levantado por A02. Porém:

1. O relacionamento `Foto_vistoria_Locacao` agora é M:N `(0,N)/(0,N)`, o que permite o caso patológico de uma Locacao concluída **sem nenhuma foto** de `vistoria_retirada` e/ou `vistoria_devolucao`. O enunciado cita explicitamente "fotos para acompanhar o estado de entrega e devolução", o que sugere que pelo menos um par retirada/devolução deveria ser obrigatório para Locacao com status `concluida`. Nada no modelo impõe isso. Ver N02.
2. Foto é entidade fraca **identificada por Veiculo** (§2 entidade 12), mas o relacionamento M:N é com Locacao. Uma foto de `avaria_reportada` que nasce NA locação, mas vale enquanto aquele veículo existir (histórico), fica semanticamente estranha — a foto é "do veículo" mas o evento que a gerou é "da locação". Funciona, mas é um cheiro conceitual. Ver N08.

**Cenário de teste.** Locação L concluída. Perito precisa comparar estado antes/depois. Com R18 + finalidade enumerada, o query "fotos de L com finalidade=vistoria_retirada" funciona — PASSA. Mas "toda Locacao concluída tem pelo menos uma foto de vistoria_retirada e uma de vistoria_devolucao" não tem enforcement — FALHA PARCIAL.

---

### A03 — Condutor promovido a entidade forte

**Veredito:** RESOLVIDO (com regressão grave → ver N03).

**Justificativa.** Condutor é entidade forte com `cpf` como PK natural. ClientePF ↔ Condutor 1:1 (§3 rel. 3). ClientePJ ↔ Condutor M:N via `ClientePJ_autoriza_Condutor` com atributos de vigência (rel. 4). `Condutor_dirige_Locacao` aponta para a entidade forte (rel. 5). Não há mais duplicação de CPF/CNH quando uma mesma pessoa é cliente PF E condutor autorizado de uma PJ — resolvido.

**Cenário de teste 1 (PF cliente).** João (CPF 111) é ClientePF. Aluga para si. Condutor com CPF 111 existe via relacionamento 1:1. Locacao usa `Condutor_dirige_Locacao` apontando para João. PASSA.

**Cenário de teste 2 (PF também condutor de PJ).** A mesma João é condutora autorizada da ACME Ltda. Mesma entidade Condutor (CPF 111), M:N com ACME. PASSA (única fonte de CNH — objetivo de A03 atingido).

**Regressão identificada (N03).** O modelo impõe `Condutor_dirige_Locacao` (0,N)/(1,1), ou seja, toda Locacao tem exatamente UM condutor. Isso contraria uma leitura razoável do enunciado: "No caso de PJ os seus funcionários são individualizados para efeitos de controle do condutor". Se uma mesma locação PJ pode ter condutores autorizados alternando (motorista A hoje, motorista B amanhã, locação de 30 dias), o modelo atual não captura. A R17 ainda amarra um único condutor. Ver N03.

**Regressão secundária.** Não há restrição de que, quando Cliente é PF, o Condutor da Locacao seja ele próprio. R17 é textual. Cenário: ClientePF João firma, mas o Condutor apontado é o irmão Pedro, não autorizado por nada. Modelo aceita — só R17 barra na física. É pendência consciente, documentada — aceitável.

---

### A04 — Pátios desdobrados em previsto × real

**Veredito:** RESOLVIDO.

**Justificativa.** Quatro relacionamentos distintos em Locacao (§3 rels. 12–15): `retirada_prevista` (1,1), `retirada_real` (0,1), `entrega_prevista` (1,1), `entrega_real` (0,1). Reserva mantém apenas previstos (rels. 10, 11). Aderência planejado × realizado agora é computável; Markov usa os "real"; relatório 12.c usa os "previsto" das Reservas.

**Cenário de teste.** Reserva R: retirada Galeão, entrega Galeão. Locacao L (vinda de R): `retirada_prevista=Galeão`, `retirada_real=Galeão`, `entrega_prevista=Galeão`, `entrega_real=Barra Shopping` (devolução alternativa). Tudo capturado — PASSA.

**Ressalva menor (vira N04).** A combinatória com `status` ∈ `{em-aberto, em-andamento, concluida, cancelada-apos-retirada}` cria ambiguidade: quando `status=em-aberto`, ambos os reais são nulos; quando `em-andamento`, só `retirada_real` tem valor; quando `concluida`, ambos preenchidos; `cancelada-apos-retirada` só retirada. Isso é regra de integridade que deveria estar em R10/novo R19, não está. Ver N04.

**Ressalva adicional:** na Reserva, o enunciado parece sugerir que o par (retirada_prev, entrega_prev) é obrigatório, mas nada garante que `entrega_prev ≥ retirada_prev` nem que não seja o mesmo pátio trivialmente (aceitável, idem Locacao). R10 cobre datas; análogo para pátios não é necessário.

---

### A05 — Cobranca XOR (Locacao, Reserva) + estorno

**Veredito:** PARCIAL.

**Justificativa.** A entidade Cobranca agora pode se ligar a uma Locacao (rel. 24, 0,1 do lado Cobranca) OU a uma Reserva (rel. 25, 0,1), com R12 obrigando exatamente-um-não-nulo. Auto-relacionamento `Cobranca_estorna_Cobranca` (rel. 26) cria a cadeia de estorno. Domínios de `tipoCobranca` e `Reserva.estado` ampliados. Cenário do no-show com multa agora funciona: Reserva `estado=no-show`, Cobranca `tipoCobranca=no_show` ligada à Reserva, eventual Cobranca `tipoCobranca=estorno` apontando de volta. PASSA para o caso base.

**Problemas que permanecem / foram criados:**

1. **Cascata de estornos (vira N05).** O auto-relacionamento é `(0,1)/(0,N)` — uma Cobranca pode estornar no máximo uma, mas uma Cobranca pode ser estornada por várias. Isso permite estornar o mesmo valor duas vezes (bug clássico). Nada proíbe que a cobrança estornada já tenha `status=estornada` — falta regra "só se pode estornar uma cobrança com status paga/parcial e não previamente estornada". Ver N05.

2. **Estorno cross-tipo (vira N06).** Nada impede que uma Cobranca de estorno ligada à Locacao L1 aponte (via `Cobranca_estorna_Cobranca`) para uma Cobranca de no-show da Reserva R2, que nem tem relação com L1. A R12 só verifica o lado do alvo (Locacao XOR Reserva), não a coerência do estorno. Ver N06.

3. **Ausência de restrição de valor.** `valorTotal` da Cobranca de estorno não precisa bater com a original. Pendência consciente, aceitável — mas vale nota.

**Cenário de teste.** Reserva R no-show → Cobranca C1 (no_show, R$100, status=paga). Operador A emite Cobranca C2 (estorno, aponta C1, status=paga). Operador B em paralelo emite C3 (estorno, aponta C1, status=paga). Modelo aceita — R$200 estornados contra uma cobrança de R$100. FALHA PARCIAL.

---

### A06 — Combustível em oitavos + política

**Veredito:** RESOLVIDO.

**Justificativa.** Atributos `nivelCombustivelSaida`, `nivelCombustivelChegada` (domínio de oitavos) e `politicaCombustivel` (enum de três valores) adicionados à Locacao. Enumerados declarados em §2 e reforçados em R08.

**Cenário de teste.** Política `cheio-cheio`. Retirada `8/8`, devolução `2/8`. Diferença: 6/8 de tanque. Operador gera ItemCobranca de reabastecimento proporcional a 6/8 — possível. PASSA.

**Ressalva menor (vira N07).** A política está em Locacao, mas a multa de combustível depende também de parâmetros do Grupo ou da Empresa (R$/litro, capacidade do tanque por TipoVeiculo). Nada disso existe no modelo. Política sozinha não viabiliza cobrança automática. Pendência aceitável para o escopo, mas merece nota em §7. Ver N07.

**Coerência `politicaCombustivel` ↔ `nivelCombustivelSaida`.** Se `politicaCombustivel=cheio-cheio`, `nivelCombustivelSaida` deveria ser `8/8` obrigatoriamente. Modelo não impõe. Regra textual trivial, pode virar R20 na física. Nota.

---

### A07 — Consistência Grupo ↔ TipoVeiculo ↔ Veiculo na Reserva

**Veredito:** RESOLVIDO (no nível conceitual).

**Justificativa.** A regra R04 está formalmente declarada em §7.1 e em §6.2.17, com discussão das alternativas. O revisor v1 já havia dito que "FK composta ou CHECK triplo é necessária na fase física" — a v2 aceita essa abordagem. É o máximo que ER puro permite.

**Cenário de teste.** Reserva: Grupo A, TipoVeiculo Argo (pertence A), Veiculo XYZ (Corolla, Grupo C). No conceitual, R04 barra; no físico, virará trigger/CHECK. Mas isso é aceitável — R04 está escrito de forma testável. PASSA.

---

## Seção 2 — Regressões e achados NOVOS da v2

### [SEV: alta] N01 — Snapshot único de tarifa não cobre extensão de contrato cruzando vigência

**Descrição.** A decisão A01 (§6.2.11) escolhe um par `(valorDiariaAplicada, valorKmExcedenteAplicado)` fixo em Locacao. R16 congela no momento da retirada. Porém, o enunciado prevê ajustes no contrato ("pode já ter havido uma cobrança inicial, baseada na realização de todos os prazos e condições inicialmente contratadas"). Extensão de contrato que cruza uma virada de vigência perde informação: o cliente é cobrado com a diária antiga por todo o período, ou a locadora perde receita, ou o registro fica incoerente.

**Reprodução.** Locacao L: retirada 20/12/2025, devolução prevista 05/01/2026. Tarifa B em 2025 = R$120. Tarifa B em 2026 = R$140. Snapshot registra R$120. Cliente estende até 15/01. Cobrança ajuste final: usa R$120 para todos os 26 dias? Viola tabela vigente. Usa R$140 para os últimos 10? Contradiz snapshot.

**Impacto.** Relatório 12.b subvaloriza locações que cruzam virada de ano / reajuste promocional. Auditoria fica dupla.

**Recomendação.** Duas opções:
- (a) promover o par snapshot a entidade fraca `TarifaAplicadaLocacao` com `(dataInicio, dataFim, valorDiaria, valorKm)`, permitindo múltiplos trechos;
- (b) declarar em §7 que "locação que cruze vigência renova o contrato (nova Locacao encadeada)" — regra de negócio, sem mudança estrutural.

A (b) é mais barata e defensável; só precisa estar escrita. Hoje o modelo é mudo.

---

### [SEV: alta] N02 — Locação concluída sem fotos de vistoria não é barrada

**Descrição.** `Foto_vistoria_Locacao` é `(0,N)/(0,N)`. Uma Locacao pode ter `status=concluida` com zero fotos. R14 exige que fotos de vistoria participem do relacionamento, mas não exige que Locacao concluída tenha fotos. O enunciado cita explicitamente o acompanhamento "de entrega e devolução" via fotos.

**Reprodução.** Locacao L concluída sem registro de fotos; cliente abre disputa dois meses depois alegando avaria pré-existente. Locadora não tem contra-prova. Modelo permite isso.

**Impacto.** Operacional e jurídico; não bloqueia os 4 relatórios, mas é requisito de negócio do enunciado.

**Recomendação.** Adicionar regra R20: "Locacao com `status ∈ {em-andamento, concluida, cancelada-apos-retirada}` deve ter ≥1 Foto com `finalidade=vistoria_retirada`; Locacao com `status=concluida` deve ter também ≥1 Foto com `finalidade=vistoria_devolucao`". Ou declarar pendência consciente em §7 se a locadora aceitar o risco.

---

### [SEV: alta] N03 — Um único Condutor por Locacao impede motoristas rotativos em contrato PJ

**Descrição.** `Condutor_dirige_Locacao` é `(0,N)/(1,1)` — exatamente um condutor por locação. O enunciado é explícito que PJs individualizam motoristas "para efeitos de controle do condutor do veículo junto às autoridades competentes". Em locações longas PJ (empresas com frota alugada), é comum haver revezamento de motoristas. O modelo v1 tinha esse mesmo problema (Condutor fraco com vínculo "autoriza"); a v2 manteve.

**Reprodução.** Locacao L, contratante ACME Ltda, 30 dias. Motoristas A e B autorizados, revezam semanas. Modelo só registra um. Qual registrar? Se o que estava no dia da retirada, perde-se B. Se um "principal", perde-se o histórico.

**Impacto.** Responsabilização jurídica (multa em nome de quem?), relatório 12.c/d se cruzar com condutor.

**Recomendação.** Promover `Condutor_dirige_Locacao` a `(0,N)/(1,N)` com atributos `dataInicioPeriodo`, `dataFimPeriodo`, `principal` booleano. Reescrever R17 em função disso.

---

### [SEV: média] N04 — Consistência de pátios reais × status da Locacao não formalizada

**Descrição.** Com quatro pátios (2 previstos + 2 reais) e um `status` de quatro valores, há 16 combinações possíveis cujas regras de preenchimento são sutis:

| status | retirada_prev | retirada_real | entrega_prev | entrega_real |
|---|---|---|---|---|
| em-aberto | obrig. | nulo | obrig. | nulo |
| em-andamento | obrig. | obrig. | obrig. | nulo |
| concluida | obrig. | obrig. | obrig. | obrig. |
| cancelada-apos-retirada | obrig. | obrig. | obrig. | obrig.(devolução forçada) |

Nada disso está em §7. As cardinalidades `(0,1)` dos reais só dizem "opcional", não "opcional condicional ao status".

**Reprodução.** Locacao com `status=concluida` e `entrega_real=NULL`. Modelo aceita; análise Markov quebra.

**Impacto.** Markov; aderência planejado × realizado; consistência de estados.

**Recomendação.** Adicionar R19 com a tabela acima. Trigger na física.

---

### [SEV: média] N05 — Cascata de estornos permite estornar mais que o original

**Descrição.** Auto-relacionamento `Cobranca_estorna_Cobranca (0,1)/(0,N)`: cada estorno aponta uma origem; origem pode ser apontada por VÁRIOS estornos. Não há regra de que a soma dos estornos ≤ valor da origem, nem que a origem tenha status que aceite estorno.

**Reprodução.** Cobranca C1 (no_show, R$100, paga). Emite C2 (estorno, R$100, paga, aponta C1). Em paralelo, emite C3 (estorno, R$100, paga, aponta C1). Total estornado: R$200. Modelo aceita.

**Impacto.** Fraude/erro operacional; financeiro.

**Recomendação.** Adicionar R21: "Cobranca com `tipoCobranca=estorno` só pode apontar Cobranca cujo `status ∈ {paga, parcial}` e que NÃO esteja já apontada por outro estorno ativo". Além disso, soma dos estornos não pode exceder valor da origem.

---

### [SEV: média] N06 — Estorno cross-tipo (Locacao ↔ Reserva) não é barrado

**Descrição.** Cobranca C2 de estorno se liga a uma Locacao via `Cobranca_cobra_Locacao` e, via `Cobranca_estorna_Cobranca`, aponta para C1 que se liga a uma Reserva. Semanticamente quebrado — o estorno deve ficar no mesmo "lado" do XOR.

**Reprodução.** Cobranca C1 (no_show, Reserva R1, R$50). Cobranca C2 (estorno, R$50) vincula-se a Locacao L1 (de outra reserva R2) e estorna C1. Modelo aceita.

**Impacto.** Relatórios financeiros cruzados com Locacao/Reserva ficam inconsistentes.

**Recomendação.** R22: "Cobranca de estorno deve ligar-se ao mesmo alvo (Locacao ou Reserva) que a Cobranca que está estornando".

---

### [SEV: média] N07 — Política de combustível sem parâmetros de multa impede automação

**Descrição.** `politicaCombustivel` está em Locacao mas não existe R$/litro, capacidade-tanque (nem em TipoVeiculo), nem tarifa por `1/8` faltante. A multa de combustível cai em ItemCobranca mas o cálculo é manual.

**Impacto.** Não bloqueia 4 relatórios; afeta operação e auditoria.

**Recomendação.** Adicionar `capacidadeTanqueLitros` em TipoVeiculo e uma tarifa de combustível em TarifaGrupo (ou constante configurável fora do OLTP). OU declarar em §7 que o cálculo de combustível é regra externa ao modelo.

---

### [SEV: média] N08 — Foto fraca de Veiculo mas associada semanticamente à Locacao

**Descrição.** Foto é entidade fraca identificada por Veiculo (§3 rel. 29). Mas fotos de vistoria e avaria existem POR CAUSA de uma Locacao específica. Se o Veiculo é baixado e removido (uma interpretação possível de `situacao=baixado`), as fotos somem junto — mas as locações antigas ainda existem e podem exigir essas fotos em disputa.

**Reprodução.** Veiculo V baixado, fotos de vistoria de L7 (ano 2024) são removidas por cascata. Em 2026 cliente de L7 abre disputa. Evidência sumiu.

**Impacto.** Operacional/jurídico em janelas longas.

**Recomendação.** Ou promover Foto a entidade forte com FK para Veiculo (e M:N opcional com Locacao), ou declarar em §7 que baixa de Veiculo preserva Prontuario e Fotos (soft delete). A v2 não toca nesse ponto.

---

### [SEV: baixa] N09 — Ambiguidade ClientePF que é Condutor mas firma como PJ

**Descrição.** ClientePF ↔ Condutor 1:1 via CPF. Um ClientePF João (CPF 111) não aluga para si: a ACME (PJ, CNPJ 999) é quem firma. João é condutor autorizado da ACME. Tudo bem — mas o sistema precisa saber mostrar ao operador "este Condutor é TAMBÉM um cliente PF nosso, oferecer fidelidade". O modelo permite isso (querying via Condutor.cpf), mas nada documenta que essa é uma relação intencional. Pendência documental.

**Impacto.** Documental; sem efeito em relatórios/Markov.

**Recomendação.** Uma linha em §7.3 explicando que a relação 1:1 ClientePF↔Condutor viabiliza cross-selling (condutor PJ ocasional vira cliente PF fidelizado).

---

## Seção 3 — Reavaliação de pendências da v1

| ID v1 | Estado atual | Motivo |
|---|---|---|
| M01 (cliente estrangeiro) | **inalterado** | Documentado em §7.2.1 como fora de escopo; aceitável. |
| M02 (histórico fila) | **inalterado** | §7.2.2 remete a CDC no DW. Consistente. |
| M03 (cor em TipoVeiculo) | **inalterado** | §7.2.3 aceita como pendência consciente. OK. |
| M04 (sobreposição locações) | **aliviado** | Formalizado como R02/R03 em §7.1 com semântica de intervalo. Resolvido no nível conceitual; trigger na física. |
| M05 (vaga única) | **aliviado** | R06 com UNIQUE assumido; documentado. |
| M06 (origem veículo histórica) | **inalterado** | §7.2.6 sugere snapshot `origemNoMomento` em Locacao para a fase lógica. Aceitável. |
| M07 (meios pagamento) | **inalterado** | §7.2.7 declara fora de escopo. OK. |
| M08 (CNH vence durante locação) | **aliviado** | R01/R05 + menção a `cnhValidadaEm` em §7.2.8 como candidato para a fase lógica. |
| M09 (vigências sobrepostas de TarifaGrupo) | **aliviado** | R09 formalizada. OK. |
| B01 (idade derivada) | **inalterado** | Aceito. |
| B02 (valorTotal derivado em Cobranca) | **inalterado** | Aceito. |
| B03 (domínios enumerados) | **aliviado parcialmente** | Declarados nos atributos e em R08; boa cobertura. |
| B04 (acessório no Veiculo) | **inalterado** | §7.2.13 declara escopo. OK. |
| B05 (unicidade numeroContrato) | **aliviado** | R13 criada. |
| B06 (Mermaid × texto) | **obsoleto/aliviado** | §5 agora abre com nota de normatividade. |

Nenhuma pendência foi AGRAVADA. Quatro foram aliviadas por formalização, uma ficou obsoleta, demais permanecem aceitas.

---

## Veredito

**APROVADO COM RESSALVAS** para seguir à fase lógica.

Os 7 achados ALTOS foram tratados seriamente. Cinco estão plenamente resolvidos (A01 com ressalva documental, A03, A04, A06, A07), e dois resolveram o problema de primeira ordem mas deixaram superfície de ataque remanescente (A02 sem pareamento obrigatório de fotos; A05 sem restrição de cascata de estornos). A §7 está bem mais densa e a tabela de regras R01–R18 é sólida — prova que o modelador entendeu o espírito da revisão adversarial e não apenas riscou checkboxes.

Os 3 novos achados ALTOS (N01 extensão de contrato cruzando vigência; N02 pareamento retirada/devolução de fotos; N03 motoristas rotativos em PJ) são reais, mas todos eles têm saída via §7 como pendência consciente com regra textual, sem exigir reestruturação do MER. A decisão do grupo pode ser: (i) corrigir N03 (promover `Condutor_dirige_Locacao` para 1:N com período) — muda relacionamento, 10 minutos de edição; (ii) absorver N01 e N02 como regras textuais em §7.3, documentando a postura da locadora.

**Ressalvas que PODEM ir para §7 sem bloquear a fase lógica:**
- N01 (extensão cruzando vigência) — regra de negócio textual: "contratos renovam ao cruzar vigência".
- N02 (pareamento obrigatório de fotos) — R20 textual.
- N04 (coerência status × pátios reais) — R19 textual, regra de preenchimento.
- N05 (cascata de estornos) — R21 textual.
- N06 (estorno cross-tipo) — R22 textual.
- N07 (parâmetros de multa de combustível) — §7.3 nota de escopo.
- N08 (Foto fraca ↔ Locacao) — §7.3 nota de soft delete.
- N09 (PF↔Condutor PJ) — §7.3 nota documental.

**Ressalvas que RECOMENDA-SE corrigir antes da fase lógica:**
- **N03** (motoristas rotativos PJ) — mudança pequena com impacto grande em integridade jurídica. Alterar `Condutor_dirige_Locacao` para `(0,N)/(1,N)` com `dataInicioPeriodo`, `dataFimPeriodo`, `principal` é edição de minutos e evita retrabalho na fase lógica/física (tabela associativa em vez de FK simples).

Se o grupo aplicar só essa correção e adicionar as regras R19–R22 em §7, o modelo está pronto para `projetista-relacional`.

