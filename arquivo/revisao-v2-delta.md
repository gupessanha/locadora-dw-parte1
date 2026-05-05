# Revisão Adversarial v2 (Delta) — Lógico e Físico

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo:**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefatos:** `conceitual/modelo-conceitual.md`, `logico/esquema-logico.md`, `fisico/schema.sql`, `dicionario/dicionario-dados.md`
**Data:** 2026-04-18
**Escopo:** delta sobre 10 ALTOS (6 lógico + 4 físico). Não se reexaminaram MÉDIOS/BAIXOS.

---

## 1. Tabela — 10 ALTOS × veredito v2 × justificativa

| ID | Veredito | Evidência e justificativa |
|---|---|---|
| **Lógico ALTA-01** (cor Tipo/Veiculo) | **RESOLVIDO** | Conceitual v2 linhas 52, 58, 257-260 — `cor` saiu de `TipoVeiculo` e está em `Veiculo`; M03 rebatizado como "resolvido na v2 do lógico". Lógico §3 linha 184 mantém `veiculos(..., cor, ...)`. Físico linha 236 `cor VARCHAR(30) NOT NULL`. Dicionário alinhado. Tríade consistente. |
| **Lógico ALTA-02** (especialização PF/PJ) | **RESOLVIDO** | (i) UNIQUE composto `uq_clientes_id_tipo` (1213-1214) + colunas `tipo_pessoa` com CHECK fixo nas subclasses; (ii) FKs compostas `(cliente_id, tipo_pessoa) → clientes(id_cliente, tipo_pessoa)`; (iii) CONSTRAINT TRIGGER DEFERRED em três tabelas com `fn_cliente_totalidade()`. Trata DELETE, TG_OP, cascata. |
| **Lógico ALTA-03** (cobertura condutor) | **RESOLVIDO** | `fn_locacao_condutor_cobertura_total()` usa `tstzrange` + `range_agg` + operador `<@` sobre `TSTZMULTIRANGE` para contenção total. Dois CONSTRAINT TRIGGERs deferred. Só exige cobertura quando `status='CONCLUIDA'`. |
| **Lógico ALTA-04** (reserva_id RESTRICT) | **RESOLVIDO** | `schema.sql:536` `ON DELETE RESTRICT`. |
| **Lógico ALTA-05** (ocupacoes_vaga RESTRICT) | **RESOLVIDO** | `schema.sql:332, 335` RESTRICT em ambas FKs. |
| **Lógico ALTA-06** (mapeamento §12) | **RESOLVIDO** | §8 novo com tabela de 4 relatórios × tabelas × SQL × view. Duas views novas: `vw_reservas_por_grupo_patio_cidade` (12.c) e `vw_grupos_alugados_por_origem_cliente` (12.d). |
| **Físico ALTO-01** (CNH categoria × tipo) | **RESOLVIDO** | Novo tipo `categoria_cnh_enum`; coluna `tipos_veiculo.categoria_cnh_minima`; função auxiliar `fn_cnh_habilita()` IMMUTABLE com escada DETRAN; `fn_cnh_valida_retirada` reescrita para consumir `v_cnh_categoria`. |
| **Físico ALTO-02** (estorno × valor 0) | **RESOLVIDO (com ressalva)** | Convertido em CONSTRAINT TRIGGER AFTER INS/UPD DEFERRABLE INITIALLY DEFERRED. Guard de re-entrada. Checagem ocorre no COMMIT após recálculo. Ver D01. |
| **Físico ALTO-03** (foto VISTORIA órfã) | **RESOLVIDO** | `fn_foto_vistoria_requer_vinculo()` + CONSTRAINT TRIGGER DEFERRED em `fotos`. Se `finalidade <> 'PROPAGANDA'` exige EXISTS em `fotos_vistoria_locacao`. |
| **Físico ALTO-04** (FK composta fotos_vistoria_locacao) | **RESOLVIDO** | UNIQUE composto `uq_locacoes_id_veic`; coluna nova `veiculo_id_loc` com backfill; CHECK `ck_fvl_veiculo_coerente`; FK composta `fk_fvl_locacao_veiculo`. |

**Placar:** 10/10 ALTOS RESOLVIDOS.

---

## 2. Regressões e achados novos introduzidos pela v2

### [D01] SEV: média — trigger de estorno depende de comportamento PG não-ANSI

**Onde:** `fisico/schema.sql:1080-1086` (guard) + `1126-1129` (trigger).
**Descrição.** Em CONSTRAINT TRIGGER AFTER DEFERRED no PostgreSQL, `NEW.valor_total` é lido no fire-time (COMMIT) e já reflete o recálculo pelo trigger AFTER dos itens — tecnicamente correto, mas não ANSI e não documentado em comentário.
**Recomendação.** Acrescentar comentário na função explicando o comportamento PG, ou ler `valor_total` via SELECT explícito para independência. Não bloqueia.

### [D02] SEV: baixa — DEFAULT 'B' em `categoria_cnh_minima` aplicado retroativamente

**Onde:** `schema.sql:1319-1320`.
**Descrição.** `ALTER TABLE ... ADD COLUMN ... NOT NULL DEFAULT 'B'` classifica silenciosamente qualquer TipoVeiculo pré-existente como "carro de passeio".
**Recomendação.** Fresh-install (DROP SCHEMA linha 33) torna o default inócuo. Documentar mais explicitamente no dicionário.

### [D03] SEV: baixa — versão PostgreSQL mínima não declarada no cabeçalho

**Onde:** `schema.sql:37-40` declara só `btree_gist`; V2.3 usa `range_agg`/`tstzmultirange` (PG ≥ 14).
**Recomendação.** Adicionar `-- Requer PostgreSQL >= 14 por uso de multirange / range_agg (ALTA-03).` no cabeçalho.

### [D04] SEV: baixa — Assimetria DELETE entre triggers de totalidade

**Onde:** `schema.sql:1289-1292`.
**Descrição.** Em `clientes` o trigger é AFTER INSERT OR UPDATE; nas subclasses é AFTER INSERT OR UPDATE OR DELETE. Intencional e correto (DELETE cascateia); registrar em comentário inline.

### [D05] SEV: baixa — Cabeçalho do schema.sql ainda cita "logico v1"

**Onde:** `schema.sql:15`.
**Recomendação.** Atualizar para `logico/esquema-logico.md (v2)` e incluir marca de iteração v2.

### [D06] SEV: baixa — Sintaxe `CONSTRAINT TRIGGER ... UPDATE OF` (PG ≥ 11)

**Onde:** `schema.sql:1456-1459`. Combinação incomum mas válida. Sem ação.

### [D07] SEV: baixa — `veiculo_id_loc` redundante em `fotos_vistoria_locacao`

**Onde:** `schema.sql:1506-1528`. Denormalização justificada + CHECK de coerência. Sem ação.

### Não-regressões verificadas:

- `btree_gist` declarado — OK.
- Cabeçalho DRE+grupo presente — OK.
- ALTER TABLE V2 não contradiz CREATE TABLE inicial.
- Fresh-install (DROP SCHEMA) torna backfill de `veiculo_id_loc` inócuo.
- Triggers `trg_cliente_totalidade_*` não entram em deadlock (DEFERRED, check no COMMIT).
- Dicionário reflete novas FKs, CHECKs, triggers, views — cobertura ok.
- §8 do lógico e as views novas referenciam os mesmos 4 relatórios §12.

---

## 3. Coerência entre fases

- **Conceitual v2 ↔ Lógico v2:** `cor` em Veiculo nos dois. Entidades PF/PJ batem. OK.
- **Lógico v2 ↔ Físico v2:** ALTAs 01-06 com correspondência SQL declarada. OK.
- **Físico v2 ↔ Dicionário v2:** novas constraints/triggers/views refletidas. OK.

---

## 4. Veredito final

**APROVADO PARA DOCUMENTADOR** (com ressalvas documentais leves D01-D05).

Os 10 ALTOS foram efetivamente resolvidos com mecanismos tecnicamente corretos. Nenhuma regressão estrutural. Pendências D01-D05 são pequenas melhorias de documentação e não invalidam a entrega.
