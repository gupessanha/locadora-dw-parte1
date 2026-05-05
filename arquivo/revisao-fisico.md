# Revisão Adversarial — Fase Física (DDL + Dicionário)

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo:**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefatos revisados:** `fisico/schema.sql` (1182 linhas) e `dicionario/dicionario-dados.md`.
**Data:** 2026-04-18.
**Postura:** adversarial — tentar quebrar o DDL com cenários adversariais.

**Sumário:** 4 ALTOS, 7 MÉDIOS, 6 BAIXOS. Cabeçalho com DREs presente; aceitável. Enunciado ANSI:1999+ atendido "no limite" (ver MED-07).

---

## Achados ALTOS

### [SEV: alta] ALTO-01 — R01 não checa categoria CNH × tipo do veículo

**Onde:** `schema.sql:1017-1041` (`fn_cnh_valida_retirada`).
**Problema:** a função declara `v_cnh_categoria` mas nunca a usa. R01 exige categoria compatível com `Veiculo.tipoVeiculo`; o trigger só valida expiração e `ativo`.
**Reprodução:** condutor categoria "A" (moto) aluga veículo grupo pickup/van — passa sem erro.
**Impacto:** regulatório (DETRAN); integridade operacional.
**Recomendação:** criar tabela `categoria_minima_por_tipo` e validar `v_cnh_categoria IN (categorias_compativeis_para_tipo)` dentro do trigger.

### [SEV: alta] ALTO-02 — N05 "soma dos estornos ≤ original" verifica contra `valor_total=0`

**Onde:** `schema.sql:1071-1115` (`fn_cobranca_estorno_valida`), interagindo com `fn_recalcula_cobranca_total` em `schema.sql:761-779`.
**Problema:** `cobrancas.valor_total` tem DEFAULT 0 e é populado por trigger AFTER em `itens_cobranca`. No BEFORE INSERT da cobrança de estorno, `NEW.valor_total=0`, então a checagem `v_soma_estornos + NEW.valor_total > v_orig.valor_total` quase sempre passa indevidamente. Além disso, o UPDATE disparado pelo recalc re-entra no trigger — comportamento frágil.
**Reprodução:** dois estornos parciais de R$600 cada sobre cobrança original de R$1000 — pode passar silenciosamente dependendo da ordem de INSERTs em `itens_cobranca`.
**Impacto:** financeiro; estornos fraudulentos ou por erro somando mais que o cobrado.
**Recomendação:** converter `trg_cobranca_estorno_valida` em CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED, ou exigir `valor_total` síncrono antes dos itens. Adicionar guard `IF TG_OP='UPDATE' AND NEW.tipo_cobranca=OLD.tipo_cobranca AND NEW.cobranca_estornada_id=OLD.cobranca_estornada_id THEN RETURN NEW;` para evitar re-entrada.

### [SEV: alta] ALTO-03 — R14 direção "foto de vistoria DEVE estar em `fotos_vistoria_locacao`" não implementada

**Onde:** `schema.sql:898-931` (`fn_foto_vistoria_vinculo`).
**Problema:** o trigger só valida inserções em `fotos_vistoria_locacao`, bloqueando fotos `PROPAGANDA`. A direção reversa — fotos com `finalidade ∈ {VISTORIA_RETIRADA, VISTORIA_DEVOLUCAO, AVARIA_REPORTADA}` **devem** participar do vínculo — não é checada.
**Reprodução:** `INSERT fotos(..., finalidade='VISTORIA_RETIRADA')` órfão passa sem erro.
**Impacto:** R14 só implementada em uma direção; fotos de vistoria sem locação associada.
**Recomendação:** trigger `AFTER INSERT OR UPDATE ON fotos DEFERRABLE INITIALLY DEFERRED` que exija `EXISTS` em `fotos_vistoria_locacao` quando `finalidade <> 'PROPAGANDA'`.

### [SEV: alta] ALTO-04 — `fotos_vistoria_locacao` não garante que `veiculo_id` da foto = `veiculo_id` da locação

**Onde:** `schema.sql:678-689`.
**Problema:** duas FKs independentes; nada impede vincular foto de V2 à locação de V1.
**Reprodução:** foto de veículo ABC (V1) vinculada a locação do veículo XYZ (V2).
**Impacto:** evidência pericial cruzada; disputas jurídicas.
**Recomendação:**
```sql
ALTER TABLE locacoes ADD CONSTRAINT uq_locacoes_id_veic UNIQUE (id_locacao, veiculo_id);
ALTER TABLE fotos_vistoria_locacao
  ADD CONSTRAINT fk_fvl_locacao_veiculo
  FOREIGN KEY (locacao_id, veiculo_id) REFERENCES locacoes (id_locacao, veiculo_id);
```

---

## Achados MÉDIOS

- **MED-01** R04 só em Reserva, não em Locacao — walk-in sem `reserva_id` não valida cadeia Grupo↔Tipo↔Veículo (`schema.sql:853-888`).
- **MED-02** R16 não materializada — `locacoes.valor_diaria_aplicada` aceita qualquer valor; sem trigger contra `tarifas_grupo` vigente.
- **MED-03** N02 não detecta DELETE tardio em `fotos_vistoria_locacao` — trigger DEFERRABLE só em `locacoes`, `schema.sql:966-969`.
- **MED-04** R07 indireto violável — `vagas` pode ser criada em pátio PARCEIRO; sem CHECK.
- **MED-05** R17 usa `CURRENT_DATE` (`schema.sql:999`) em vez de `locacoes.data_hora_retirada_real`; bloqueia edição legítima posterior à revogação.
- **MED-06** Recursão T1 × T10 — UPDATE de `cobrancas.valor_total` re-dispara `trg_cobranca_estorno_valida`.
- **MED-07** Uso pesado de extensões PG sem tabela de mapeamento — `SERIAL`, `CREATE TYPE AS ENUM`, `EXCLUDE USING gist`, `CONSTRAINT TRIGGER DEFERRABLE`, `~` regex, `tstzrange/daterange`, `%ROWTYPE`, índices parciais; ANSI exige fallbacks documentados explicitamente.

---

## Achados BAIXOS

- **BAI-01** `clientes_pf.data_nascimento` duplica `condutores.data_nascimento` sem CHECK de coerência.
- **BAI-02** sem CHECK em `veiculos.data_aquisicao <= CURRENT_DATE`.
- **BAI-03** `locacao_condutor` não restringe período à janela da locação.
- **BAI-04** ENUM `nivel_combustivel_enum` com sublinhados (`'0_8'`…`'8_8'`) pouco legível.
- **BAI-05** VIEWs só cobrem relatórios 12.a, 12.b e item 13; faltam 12.c e 12.d do enunciado.
- **BAI-06** `clientes_telefones` sem índice em `telefone` (busca reversa).

---

## Mapa Regra → Localização

| Regra | Onde | Status |
|---|---|---|
| R01 | `fn_cnh_valida_retirada` (1017) | INCOMPLETO (ALTO-01) |
| R02 | `fn_locacao_sem_sobreposicao` (786) | OK |
| R03 | `fn_reserva_sem_sobreposicao` (823) | OK |
| R04 | `fn_reserva_consistencia` (853) | PARCIAL (MED-01) |
| R05 | `fn_cnh_valida_retirada` (1017) | OK |
| R06 | UNIQUE `ocupacoes_vaga` (329) | OK |
| R07 | ENUM + implícito | OK (MED-04 no indireto) |
| R08 | CREATE TYPEs (48-60) | OK |
| R09 | EXCLUDE gist (160-164) | OK |
| R10 | CHECKs em reservas/locacoes | OK |
| R11 | `ck_locacoes_km` (566) | OK |
| R12 | `ck_cobrancas_xor_alvo` (717) | OK |
| R13 | `uq_locacoes_numero_contrato` (532) | OK |
| R14 | `fn_foto_vistoria_vinculo` (898) | PARCIAL (ALTO-03) |
| R15 | `ck_cobrancas_estorno_vinculo` (721) | OK |
| R16 | coluna NOT NULL apenas | NÃO MATERIALIZADA (MED-02) |
| R17 | `fn_locacao_condutor_autorizado` (977) | OK (MED-05) |
| R18 | `fn_foto_vistoria_vinculo` (898) | OK |
| N02 | `fn_locacao_concluida_fotos` (937) DEFERRABLE | PARCIAL (MED-03) |
| N03 | `fn_locacao_tem_condutor` (1051) + UNIQUE parcial (637) | OK |
| N04 | `ck_locacoes_status_coerencia` (580) | OK |
| N05 | `fn_cobranca_estorno_valida` (1071) | BUG (ALTO-02) |
| N06 | idem (1094) | OK (depende de N05) |
| N08 | ON DELETE RESTRICT (310) | OK |
| N01/N07/N09 | textuais fora de escopo | Aceitáveis |

---

## Cenários adversariais testados

| # | Cenário | Resultado |
|---|---|---|
| 1 | CNH cat. A × carro cat. B | FALHA (ALTO-01) |
| 2 | Dois estornos parciais somando mais que o original | FALHA (ALTO-02) |
| 3 | Foto `VISTORIA_RETIRADA` órfã | FALHA (ALTO-03) |
| 4 | Foto de V2 vinculada a locação de V1 | FALHA (ALTO-04) |
| 5 | Walk-in com veículo de grupo distinto | FALHA PARCIAL (MED-01) |
| 6 | `valor_diaria_aplicada` forjado | FALHA (MED-02) |
| 7 | Apagar fotos de locação já CONCLUIDA | FALHA (MED-03) |
| 8 | Vaga em pátio PARCEIRO | FALHA (MED-04) |
| 9 | Reserva confirmada sobreposta | PASSA |
| 10 | Tarifas com vigências sobrepostas | PASSA (EXCLUDE) |
| 11 | Cobrança sem locacao e sem reserva | PASSA (XOR) |
| 12 | Vaga com 2 veículos | PASSA |
| 13 | CONCLUIDA sem pátio real | PASSA (N04) |
| 14 | Locação PF com condutor ≠ cliente | PASSA |
| 15 | Dois EM_ANDAMENTO mesmo veículo | PASSA |
| 16 | CHEIO_CHEIO com saida=5/8 | PASSA |
| 17 | EM_FILA_ESPERA com `posicao_fila=NULL` | PASSA |

---

## Veredito

**APROVADO COM RESSALVAS — condicional.** Antes de liberar para o `documentador`, o `projetista-relacional` precisa corrigir os quatro achados ALTO (1 bug semântico crítico em R01, 1 bug lógico em N05, 2 lacunas de integridade referencial em R14 e `fotos_vistoria_locacao`). Os médios e baixos podem ser aceitos como pendências documentadas em §7 do conceitual/lógico, desde que explicitados no relatório final. Qualidade geral do DDL: acima da média — nomenclatura consistente, tipos adequados, ON DELETE coerentes, cabeçalho formal presente. Não aprovar diretamente sem uma segunda iteração.
