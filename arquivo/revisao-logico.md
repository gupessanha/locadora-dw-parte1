# Revisão Adversarial — Fase Lógica

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo:**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato revisado:** `logico/esquema-logico.md`
**Data:** 2026-04-18
**Postura:** adversarial.

**Sumário:** ALTA 6 | MÉDIA 9 | BAIXA 6 — Veredito: **APROVADO COM RESSALVAS**.

---

## Achados ALTA

### [SEV: alta] ALTA-01 — Lógico omitiu `cor` de `tipos_veiculo` e moveu para `veiculos`, divergindo do conceitual v2

**Onde:** §3 do lógico (bloco `veiculos(...)` tem `cor`; `tipos_veiculo(...)` não tem) vs. conceitual v2 §2 entidade 7 e §7.2.3 (M03 foi aceito como pendência: cor permanece em TipoVeiculo).
**Descrição.** O conceitual declara que cor foi mantida em TipoVeiculo (M03 absorvido como pendência consciente). O lógico silenciosamente resolveu M03 — mas não documentou a mudança nem em §2 nem em §5.5, e não retroalimentou o conceitual.
**Reprodução.** Conceitual e lógico discordam.
**Impacto.** Inconsistência documental entre fases.
**Recomendação.** Escolher um dos dois (preferência: manter `cor` em `veiculos` e corrigir o conceitual com nota de retificação, resolvendo M03 em vez de pendurá-lo).

### [SEV: alta] ALTA-02 — Integridade da especialização PF/PJ não é imposta declarativamente

**Onde:** §2.8 (estratégia 8B) + §5.1/5.2; §6.2/6.3 sem trigger para isso.
**Descrição.** Com classe-por-subclasse, o UNIQUE em `cliente_id` de cada subclasse impede ser PF e PJ simultaneamente. Mas nada garante: (a) que `clientes.tipo_pessoa='PF'` tenha linha em `clientes_pf` (totalidade); (b) que `clientes.tipo_pessoa='PF'` não tenha linha em `clientes_pj` (coerência do discriminador).
**Reprodução.** `INSERT clientes(id=42, tipo_pessoa='PF')` sem inserir em `clientes_pf`; depois `INSERT clientes_pj(cliente_id=42, ...)`: aceito.
**Impacto.** Relatórios 12.c/12.d cruzando `tipo_pessoa` contam errado.
**Recomendação.** (a) Adicionar `tipo_pessoa` em cada subclasse com CHECK fixo + FK composta `(cliente_id, tipo_pessoa)` → `clientes(id_cliente, tipo_pessoa)` com UNIQUE composto; (b) trigger de totalidade (DEFERRABLE INITIALLY DEFERRED).

### [SEV: alta] ALTA-03 — Cobertura temporal de condutores por Locacao é "opcional"

**Onde:** §5.12, nota "(opcional, pendência N03 aceitável)".
**Descrição.** PK composta `(locacao_id, condutor_cpf, data_inicio_periodo)` permite múltiplos condutores com períodos, mas a regra de que a união dos períodos cubra `[retirada_real, devolucao_real]` é declarada opcional. O objetivo de N03 (responsabilização jurídica por dia) evapora.
**Reprodução.** Locacao de 10 dias com condutor só nos dias 1–2; dias 3–10 sem responsável.
**Impacto.** Exatamente o risco jurídico que A03/N03 pretendia resolver.
**Recomendação.** Obrigar cobertura total quando `status=CONCLUIDA`; manter parcial enquanto EM_ANDAMENTO. Formalizar trigger `trg_locacao_condutor_cobertura_total`.

### [SEV: alta] ALTA-04 — `locacoes.reserva_id` com ON DELETE SET NULL destrói encadeamento N01

**Onde:** §6.1 linha `locacoes.reserva_id → reservas: SET NULL`.
**Descrição.** N01 (§8 do lógico) decidiu tratar extensão cruzando vigência como "nova Locacao encadeada via `reserva_id`". SET NULL quebra o encadeamento silenciosamente. Incoerente com `cobrancas.reserva_id=RESTRICT`.
**Reprodução.** DELETE em reserva extinta por admin apaga o vínculo de Locacao-extensão.
**Impacto.** Auditoria; rastreabilidade histórica.
**Recomendação.** Trocar para `ON DELETE RESTRICT`. Usar soft-delete (`reservas.cancelada_em`) se necessário.

### [SEV: alta] ALTA-05 — Política ON DELETE de `ocupacoes_vaga` inconsistente

**Onde:** §6.1 "ocupacoes_vaga.* : CASCADE".
**Descrição.** `veiculos` é protegido por RESTRICT em `fotos`, `locacoes`, `prontuarios`. CASCADE em `ocupacoes_vaga.veiculo_id` é inócuo porque o DELETE do veiculo será bloqueado por RESTRICT em outras FKs.
**Impacto.** Documental.
**Recomendação.** Alinhar para RESTRICT. Baixa lógica via `situacao=BAIXADO`.

### [SEV: alta] ALTA-06 — Views gerenciais / mapeamento para os 4 relatórios do enunciado §12 ausentes

**Onde:** lógico não tem seção de views nem mapeamento.
**Descrição.** Enunciado §12 lista 4 relatórios (a–d). O lógico deveria ao menos oferecer tabela "relatório → tabelas/colunas fonte".
**Impacto.** Lacuna de escopo.
**Recomendação.** Adicionar §8 "Mapeamento para relatórios §12" com os 4 esboços de consulta, ou definir 4 views no físico e referenciar.

---

## Achados MÉDIA

- **MED-01** R04 em §6.3 sem descrição dos 3 casos (só Grupo; Grupo+Tipo; Grupo+Tipo+Veículo) — trigger pode falhar.
- **MED-02** `locacoes.valor_diaria_aplicada` sem coluna-referência à `tarifas_grupo` de origem — auditoria indireta.
- **MED-03** `fotos_vistoria_locacao` aceita fotos `finalidade=PROPAGANDA`; defesa só por trigger. Melhor FK composta com `finalidade`.
- **MED-04** `cobrancas` sem discriminador `tipo_alvo ∈ {LOCACAO,RESERVA}` — CHECKs N06 ficariam mais limpos.
- **MED-05** PK composta em `locacao_condutor` inclui `data_inicio_periodo` — correção de hora exige DELETE+INSERT. Melhor surrogada + UNIQUE.
- **MED-06** Índices faltantes em §6.5: `clientes(cidade_origem)` (12.c), `reservas(patio_retirada_prev, data_retirada_prev)`, `veiculos(patio_origem_id, situacao)`, `cobrancas(tipo_cobranca)`, composto `locacao_condutor(condutor_cpf, data_inicio_periodo)`.
- **MED-07** Participação total Veiculo↔Prontuario não enforçada — trigger `AFTER INSERT veiculos` para criar prontuário automaticamente.
- **MED-08** `reservas.estado` e `locacoes.status` sem matriz de transições — permite `CONCRETIZADA → CANCELADA`.
- **MED-09** `clientes_pj_autoriza_condutor` PK `(pj, condutor)` impede histórico de revogação — atributo `ativo` sugere intenção de histórico. Incluir `data_autorizacao` na PK ou surrogada.

---

## Achados BAIXA

- **BAI-01** `patios.empresa_operadora` texto livre — deveria enumerar as 6 empresas ou ter tabela `empresas`.
- **BAI-02** `reservas.canal` sem domínio enumerado.
- **BAI-03** `tipos_veiculo` sem UNIQUE natural — risco de duplicata silenciosa.
- **BAI-04** `veiculos.km_atual` é derivado mas não declarado como denormalização em §5.7.
- **BAI-05** `clientes.tipo_pessoa ∈ {PF, PJ}` não aparece explicitamente na tabela §6.2.
- **BAI-06** §4 nota de normatividade fraca — lógico deve declarar-se prevalente sobre conceitual em caso de divergência de implementação, com retroalimentação.

---

## Cobertura R01–R18 + N01–N09

26 regras: **22 cobertas declarativamente ou por trigger nomeada**; **4 parciais** (R04→MED-01, R14→MED-03, N03→ALTA-03, N01→prosa em §8 aceita). N07 fora de escopo.

## Cenários adversariais (22 testados)

Passam: 11. Falham totalmente: 4 (ALTA-02/03/04 e MED-09). Falham parcialmente: 7 (dependem de triggers na física).

---

## Veredito

**APROVADO COM RESSALVAS** para consolidação.

O mapeamento conceitual→lógico é sólido, os 8 passos de E&N aplicados com justificativa, a normalização até BCNF/3FN discutida tabela por tabela, desnormalizações deliberadas rastreáveis. Nenhum achado catastrófico. As 6 ALTAs se resolvem com:

1. **ALTA-01:** 2 linhas de correção no conceitual (mover `cor` ou declarar resolução de M03);
2. **ALTA-02:** FK composta `(cliente_id, tipo_pessoa)` + trigger de totalidade;
3. **ALTA-03:** obrigar cobertura de condutores quando `status=CONCLUIDA`;
4. **ALTA-04:** `locacoes.reserva_id = RESTRICT`;
5. **ALTA-05:** `ocupacoes_vaga.* = RESTRICT`;
6. **ALTA-06:** §8 com mapeamento para os 4 relatórios do enunciado §12, ou views no físico.
