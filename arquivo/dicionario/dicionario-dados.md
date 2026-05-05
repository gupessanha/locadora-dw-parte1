# Dicionário de Dados — OLTP da Locadora de Veículos

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo (ver `docs/grupo.md`):**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato:** dicionário do banco transacional PostgreSQL.
**Entradas:** `conceitual/modelo-conceitual.md` (v2), `logico/esquema-logico.md`, `fisico/schema.sql`.
**Schema:** `locadora`.

**Convenções:** tipos expressos em ANSI SQL:1999+ (PostgreSQL entre parênteses quando há extensão). Domínios ENUM são extensão PostgreSQL equivalente a `CHECK (coluna IN (...))` em ANSI puro. Nomes de constraints seguem prefixos `pk_`, `fk_`, `uq_`, `ck_`, `ix_`.

---

## Índice

1. `patios`
2. `vagas`
3. `grupos`
4. `tarifas_grupo`
5. `tipos_veiculo`
6. `acessorios`
7. `tipos_veiculo_acessorios`
8. `veiculos`
9. `prontuarios`
10. `itens_prontuario`
11. `fotos`
12. `ocupacoes_vaga`
13. `condutores`
14. `clientes`
15. `clientes_telefones`
16. `clientes_pf`
17. `clientes_pj`
18. `clientes_pj_autoriza_condutor`
19. `reservas`
20. `locacoes`
21. `locacao_condutor`
22. `protecoes_adicionais`
23. `locacao_protecao`
24. `fotos_vistoria_locacao`
25. `cobrancas`
26. `itens_cobranca`

Domínios enumerados, restrições globais e resumo de constraints nomeadas estão nas seções finais.

---

## 1. `patios`

**Descrição:** pátios físicos de retirada/entrega de veículos. Inclui tanto pátios próprios (operados pela locadora) quanto parceiros (das cinco outras empresas do consórcio).
**Fonte:** entidade `Patio` (§2.13 do conceitual).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| id_patio | INTEGER (SERIAL) | — | N | seq | >0 | PK artificial. |
| codigo | VARCHAR | 20 | N | — | livre, UNIQUE | Código de negócio do pátio. |
| nome | VARCHAR | 100 | N | — | — | Nome amigável (ex.: "Galeão"). |
| tipo | tipo_patio_enum | — | N | — | {PROPRIO, PARCEIRO} | R07 — natureza operacional. |
| empresa_operadora | VARCHAR | 100 | N | — | — | Empresa responsável pelo pátio. |
| end_logradouro | VARCHAR | 150 | N | — | — | Endereço. |
| end_numero | VARCHAR | 20 | N | — | — | — |
| end_complemento | VARCHAR | 50 | S | — | — | — |
| end_bairro | VARCHAR | 80 | N | — | — | — |
| end_cidade | VARCHAR | 80 | N | — | — | — |
| end_uf | CHAR | 2 | N | — | 2 letras | — |
| end_cep | VARCHAR | 9 | N | — | — | — |
| capacidade_vagas | INTEGER | — | N | — | ≥0 | Capacidade total. |

- **PK:** `pk_patios` (id_patio)
- **UNIQUEs:** `uq_patios_codigo`
- **CHECKs:**
  - `ck_patios_capacidade`: `capacidade_vagas >= 0`
  - `ck_patios_uf`: UF com 2 caracteres
- **Índices:** implícitos de PK e UNIQUE.

---

## 2. `vagas`

**Descrição:** vaga física dentro de um pátio (entidade fraca).
**Fonte:** entidade fraca `Vaga` identificada por `Patio` (§2.14).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| patio_id | INTEGER | — | N | — | FK | — |
| codigo_alfanumerico | VARCHAR | 20 | N | — | — | Identificador da vaga. |
| setor | VARCHAR | 30 | S | — | — | — |
| coberta | BOOLEAN | — | N | FALSE | — | — |
| status | status_vaga_enum | — | N | 'LIVRE' | {LIVRE, OCUPADA, BLOQUEADA} | Estado operacional. |

- **PK:** `pk_vagas` (patio_id, codigo_alfanumerico)
- **FK:** `fk_vagas_patios` → `patios` (ON DELETE CASCADE, ON UPDATE CASCADE)

---

## 3. `grupos`

**Descrição:** categoria comercial dos veículos; base de precificação.
**Fonte:** entidade `Grupo` (§2.5).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| id_grupo | INTEGER (SERIAL) | — | N | seq | >0 | PK. |
| codigo | VARCHAR | 10 | N | — | UNIQUE | Ex.: "A", "B", "LUXO". |
| nome | VARCHAR | 80 | N | — | — | — |
| descricao | TEXT | — | S | — | — | — |
| franquia_km_diaria | INTEGER | — | N | — | ≥0 | Quilometragem livre por dia. |
| classe_luxo | VARCHAR | 30 | N | — | — | — |

- **PK:** `pk_grupos`
- **UNIQUE:** `uq_grupos_codigo`
- **CHECK:** `ck_grupos_franquia`

---

## 4. `tarifas_grupo`

**Descrição:** vigências históricas de tarifa por grupo.
**Fonte:** entidade fraca `TarifaGrupo` (§2.6).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| grupo_id | INTEGER | — | N | — | FK | — |
| data_inicio_vigencia | DATE | — | N | — | — | Chave parcial. |
| data_fim_vigencia | DATE | — | S | — | > inicio | NULL = aberta. |
| valor_diaria | NUMERIC(12,2) | — | N | — | ≥0 | Valor diária do grupo. |
| valor_km_excedente | NUMERIC(10,4) | — | N | — | ≥0 | R$/km acima da franquia. |

- **PK:** `pk_tarifas_grupo` (grupo_id, data_inicio_vigencia)
- **FK:** `fk_tarifas_grupo_grupo` → `grupos`
- **CHECKs:**
  - `ck_tarifas_grupo_periodo`: `fim > inicio` ou fim nulo
  - `ck_tarifas_grupo_valores`: não-negativos
- **EXCLUDE (R09):** `ck_tarifas_grupo_sem_sobreposicao` — não-sobreposição de vigências do mesmo grupo (extensão PostgreSQL via `btree_gist`; em ANSI puro equivale a trigger).

---

## 5. `tipos_veiculo`

**Descrição:** tipo comercial que agrega veículos homogêneos (marca+modelo+versão+mecanização).
**Fonte:** entidade `TipoVeiculo` (§2.7).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| id_tipo_veiculo | INTEGER (SERIAL) | — | N | seq | >0 | PK. |
| grupo_id | INTEGER | — | N | — | FK | Grupo comercial. |
| marca | VARCHAR | 50 | N | — | — | — |
| modelo | VARCHAR | 60 | N | — | — | — |
| versao | VARCHAR | 50 | N | — | — | Trim (S-Design, etc.). |
| ano_modelo | INTEGER | — | N | — | 1950–2100 | — |
| mecanizacao | mecanizacao_enum | — | N | — | {MANUAL, AUTOMATICA} | — |
| tem_ar_condicionado | BOOLEAN | — | N | FALSE | — | — |
| tem_cadeirinha | BOOLEAN | — | N | FALSE | — | — |
| tem_bebe_conforto | BOOLEAN | — | N | FALSE | — | — |
| adaptado_cadeirante | BOOLEAN | — | N | FALSE | — | Acessibilidade. |
| numero_portas | SMALLINT | — | N | — | 2–5 | — |
| capacidade_passageiros | SMALLINT | — | N | — | 1–9 | — |
| dim_comprimento_cm | INTEGER | — | S | — | — | — |
| dim_largura_cm | INTEGER | — | S | — | — | — |
| dim_altura_cm | INTEGER | — | S | — | — | — |
| dim_porta_malas_l | INTEGER | — | S | — | — | Volume do porta-malas. |
| categoria_cnh_minima | categoria_cnh_enum | — | N | 'B' | {A,B,AB,C,AC,D,AD,E,AE} | **v2/ALTO-01**: categoria CNH mínima exigida; consumida por `fn_cnh_valida_retirada`. |

- **PK:** `pk_tipos_veiculo`
- **FK:** `fk_tipos_veiculo_grupo` → `grupos` (RESTRICT)
- **CHECKs:** `ck_tipos_veiculo_portas`, `ck_tipos_veiculo_lotacao`, `ck_tipos_veiculo_ano`
- **Regra consumida (v2/ALTO-01):** `categoria_cnh_minima` é comparada em `fn_cnh_valida_retirada` via `fn_cnh_habilita` (ver §V2.2 do `schema.sql`).

---

## 6. `acessorios`

**Descrição:** catálogo de acessórios disponíveis como característica de TipoVeiculo.
**Fonte:** entidade `Acessorio` (§2.8).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| id_acessorio | INTEGER (SERIAL) | — | N | seq | — | PK. |
| nome | VARCHAR | 60 | N | — | UNIQUE | — |
| descricao | TEXT | — | S | — | — | — |

- **PK:** `pk_acessorios`; **UNIQUE:** `uq_acessorios_nome`.

---

## 7. `tipos_veiculo_acessorios`

**Descrição:** tabela associativa M:N TipoVeiculo × Acessorio.
**Fonte:** relacionamento `TipoVeiculo_possui_Acessorio` (§3.19).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| tipo_veiculo_id | INTEGER | N | FK. |
| acessorio_id | INTEGER | N | FK. |
| observacao | TEXT | S | Texto descritivo. |

- **PK:** (tipo_veiculo_id, acessorio_id)
- **FKs:** `fk_tva_tipo` (CASCADE), `fk_tva_acessorio` (RESTRICT)

---

## 8. `veiculos`

**Descrição:** instância física de veículo da frota.
**Fonte:** entidade `Veiculo` (§2.9).

| Coluna | Tipo | Tam. | Nulo? | Default | Domínio | Descrição |
|---|---|---|---|---|---|---|
| id_veiculo | INTEGER (SERIAL) | — | N | seq | — | PK. |
| tipo_veiculo_id | INTEGER | — | N | — | FK | — |
| patio_origem_id | INTEGER | — | N | — | FK | Pátio da frota proprietária. |
| placa | VARCHAR | 10 | N | — | UNIQUE | Chave natural. |
| chassi | VARCHAR | 30 | N | — | UNIQUE | Chave natural. |
| renavam | VARCHAR | 20 | N | — | UNIQUE | — |
| cor | VARCHAR | 30 | N | — | — | Promovido de TipoVeiculo (M03). |
| ano_fabricacao | INTEGER | — | N | — | 1950–2100 | — |
| km_atual | INTEGER | — | N | 0 | ≥0 | Odômetro atual. |
| data_aquisicao | DATE | — | N | — | — | — |
| situacao | situacao_veiculo_enum | — | N | 'DISPONIVEL' | {DISPONIVEL, ALUGADO, MANUTENCAO, RESERVADO, BAIXADO} | Estado operacional. |

- **PK:** `pk_veiculos`
- **UNIQUEs:** placa, chassi, renavam
- **FKs:** `fk_veiculos_tipo` (RESTRICT), `fk_veiculos_patio_origem` (RESTRICT)
- **CHECKs:** `ck_veiculos_km`, `ck_veiculos_ano`
- **Índices:** `ix_veiculos_situacao`, `ix_veiculos_tipo`, `ix_veiculos_patio_origem`
- **Nota (M03):** atributo `cor` ficou em `veiculos` (não em `tipos_veiculo`) para acomodar repinturas sem fragmentar tipos.
- **Nota (N08):** baixa é lógica (`situacao='BAIXADO'`) — não há DELETE físico de veículo com locações históricas (FK RESTRICT protege).

---

## 9. `prontuarios`

**Descrição:** prontuário técnico 1:1 com veículo.
**Fonte:** entidade fraca `Prontuario` (§2.10).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| veiculo_id | INTEGER | N | PK = FK. |
| data_abertura | DATE | N | — |
| observacoes_gerais | TEXT | S | — |

- **PK:** `pk_prontuarios`; **FK:** `fk_prontuarios_veiculo` (RESTRICT)

---

## 10. `itens_prontuario`

**Descrição:** eventos registrados no prontuário.
**Fonte:** entidade fraca `ItemProntuario` (§2.11).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| veiculo_id | INTEGER | N | FK → `prontuarios`. |
| data_registro | TIMESTAMP WITH TIME ZONE | N | Chave parcial. |
| tipo_evento | VARCHAR(40) | N | — |
| descricao | TEXT | N | — |
| km_no_evento | INTEGER | S | ≥0. |
| pressao_pneus | NUMERIC(5,2) | S | psi/bar. |
| nivel_oleo | VARCHAR(20) | S | — |
| estado_conservacao | VARCHAR(30) | S | — |
| responsavel | VARCHAR(80) | S | — |

- **PK:** (veiculo_id, data_registro)
- **FK:** `fk_itens_prontuario_prontuario` (CASCADE)
- **CHECK:** `ck_itens_prontuario_km`

---

## 11. `fotos`

**Descrição:** fotos do veículo (propaganda e vistoria); fraca de `veiculos`.
**Fonte:** entidade fraca `Foto` (§2.12).

| Coluna | Tipo | Tam. | Nulo? | Domínio | Descrição |
|---|---|---|---|---|---|
| veiculo_id | INTEGER | — | N | FK | — |
| id_foto_local | INTEGER | — | N | — | Chave parcial. |
| url | VARCHAR | 500 | N | — | Endereço da mídia. |
| finalidade | finalidade_foto_enum | — | N | {PROPAGANDA, VISTORIA_RETIRADA, VISTORIA_DEVOLUCAO, AVARIA_REPORTADA} | R14. |
| data_captura | TIMESTAMP WITH TIME ZONE | — | N | — | R18. |
| legenda | VARCHAR | 200 | S | — | — |

- **PK:** (veiculo_id, id_foto_local)
- **FK:** `fk_fotos_veiculo` (RESTRICT)
- **Índice:** `ix_fotos_finalidade` (veiculo_id, finalidade)

---

- **Trigger (v2/ALTO-03):** `trg_foto_vistoria_requer_vinculo` (CONSTRAINT TRIGGER DEFERRED em `fotos`) — toda foto com `finalidade <> 'PROPAGANDA'` exige linha em `fotos_vistoria_locacao`.

---

## 12. `ocupacoes_vaga`

**Descrição:** estado atual de ocupação de vaga. Um veículo em ≤1 vaga; uma vaga com ≤1 veículo (R06).
**Fonte:** relacionamento `Veiculo_ocupa_Vaga` (§3.20).

| Coluna | Tipo | Nulo? | Default | Descrição |
|---|---|---|---|---|
| veiculo_id | INTEGER | N | — | PK. |
| patio_id | INTEGER | N | — | FK composta → `vagas`. |
| codigo_vaga | VARCHAR(20) | N | — | idem. |
| desde_quando | TIMESTAMP WITH TIME ZONE | N | CURRENT_TIMESTAMP | Início da ocupação atual. |

- **PK:** (veiculo_id); **UNIQUE:** `uq_ocupacoes_vaga` (patio_id, codigo_vaga)
- **FKs:** `fk_ocupacoes_vaga_veiculo` (CASCADE), `fk_ocupacoes_vaga_vaga` (CASCADE)
- **Integridade:** R06 (UNIQUE duplo)

---

- **v2/ALTA-05:** `fk_ocupacoes_vaga_veiculo` e `fk_ocupacoes_vaga_vaga` agora `ON DELETE RESTRICT` (era CASCADE).

---

## 13. `condutores`

**Descrição:** pessoa física com CNH; entidade forte com PK natural CPF (A03).
**Fonte:** entidade `Condutor` (§2.4).

| Coluna | Tipo | Nulo? | Domínio | Descrição |
|---|---|---|---|---|
| cpf | CHAR(11) | N | 11 dígitos | PK natural. |
| nome | VARCHAR(120) | N | — | — |
| cnh_numero | VARCHAR(20) | N | UNIQUE | — |
| cnh_categoria | categoria_cnh_enum | N | {A,B,AB,C,AC,D,AD,E,AE} | — |
| cnh_data_expiracao | DATE | N | — | R05. |
| cnh_orgao_emissor | VARCHAR(40) | N | — | — |
| data_nascimento | DATE | N | — | — |
| ativo | BOOLEAN | N | default TRUE | R01. |

- **PK:** `pk_condutores` (cpf); **UNIQUE:** `uq_condutores_cnh`
- **CHECK:** `ck_condutores_cpf` (formato 11 dígitos)

---

## 14. `clientes`

**Descrição:** superclasse de clientes (PF/PJ). Atributos comuns e discriminador.
**Fonte:** superclasse `Cliente` (§2.1).

| Coluna | Tipo | Tam. | Nulo? | Domínio | Descrição |
|---|---|---|---|---|---|
| id_cliente | INTEGER (SERIAL) | — | N | — | PK. |
| tipo_pessoa | tipo_pessoa_enum | — | N | {PF, PJ} | Discriminador. |
| nome_razao_social | VARCHAR | 150 | N | — | — |
| email | VARCHAR | 150 | N | UNIQUE | — |
| data_cadastro | DATE | — | N | default CURRENT_DATE | — |
| cidade_origem | VARCHAR | 80 | N | — | Relatório 12.c/d. |
| end_logradouro..end_cep | — | — | N/S | — | Endereço composto decomposto. |

- **PK:** `pk_clientes`; **UNIQUE:** `uq_clientes_email`; **UNIQUE composto (v2/ALTA-02):** `uq_clientes_id_tipo (id_cliente, tipo_pessoa)`
- **Trigger (v2/ALTA-02):** `trg_cliente_totalidade_clientes` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED)

---

## 15. `clientes_telefones`

**Descrição:** telefones (atributo multivalorado).
**Fonte:** `Cliente.telefone {MV}`.

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| cliente_id | INTEGER | N | FK. |
| telefone | VARCHAR(25) | N | — |

- **PK:** (cliente_id, telefone); **FK:** CASCADE.

---

## 16. `clientes_pf`

**Descrição:** subclasse PF. Relação 1:1 com `condutores` via CPF compartilhado.
**Fonte:** especialização `ClientePF` (§2.2).

| Coluna | Tipo | Nulo? | Domínio | Descrição |
|---|---|---|---|---|
| cliente_id | INTEGER | N | FK UNIQUE | PK = FK para superclasse. |
| cpf | CHAR(11) | N | UNIQUE | — |
| rg | VARCHAR(20) | S | — | — |
| data_nascimento | DATE | N | — | — |
| sexo | CHAR(1) | S | {M,F,O} | — |
| condutor_cpf | CHAR(11) | N | UNIQUE, FK | 1:1 com `condutores`. |
| tipo_pessoa | tipo_pessoa_enum | N | 'PF' | fixo em 'PF' | **v2/ALTA-02**: discriminador replicado da superclasse. |

- **PK:** `pk_clientes_pf` (cliente_id)
- **UNIQUEs:** `uq_clientes_pf_cpf`, `uq_clientes_pf_condutor`
- **FKs:** `fk_clientes_pf_cliente` (CASCADE), `fk_clientes_pf_condutor` (RESTRICT), `fk_clientes_pf_cliente_tipo` (FK composta `(cliente_id, tipo_pessoa)→clientes` — v2/ALTA-02)
- **CHECKs:**
  - `ck_clientes_pf_cpf_formato`: 11 dígitos
  - `ck_clientes_pf_cpf_condutor_igual`: `cpf = condutor_cpf` — garante que ClientePF é O MESMO Condutor (A03)
  - `ck_clientes_pf_sexo`
  - `ck_clientes_pf_tipo` (v2/ALTA-02): `tipo_pessoa = 'PF'`
- **Trigger (v2/ALTA-02):** `trg_cliente_totalidade_pf` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED)

---

## 17. `clientes_pj`

**Descrição:** subclasse PJ.
**Fonte:** especialização `ClientePJ` (§2.3).

| Coluna | Tipo | Nulo? | Domínio | Descrição |
|---|---|---|---|---|
| cliente_id | INTEGER | N | FK UNIQUE | PK. |
| cnpj | CHAR(14) | N | UNIQUE | — |
| inscricao_estadual | VARCHAR(20) | S | — | — |
| nome_fantasia | VARCHAR(150) | S | — | — |
| responsavel_contrato | VARCHAR(150) | N | — | — |
| tipo_pessoa | tipo_pessoa_enum | N | 'PJ' | fixo em 'PJ' | **v2/ALTA-02**: discriminador replicado. |

- **PK:** (cliente_id); **UNIQUE:** `uq_clientes_pj_cnpj`
- **FK:** `fk_clientes_pj_cliente` (CASCADE)
- **CHECK:** `ck_clientes_pj_cnpj_formato` (14 dígitos); `ck_clientes_pj_tipo` (v2/ALTA-02: `tipo_pessoa='PJ'`)
- **FK adicional (v2/ALTA-02):** `fk_clientes_pj_cliente_tipo` (`(cliente_id, tipo_pessoa)→clientes`)
- **Trigger (v2/ALTA-02):** `trg_cliente_totalidade_pj` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED)

---

## 18. `clientes_pj_autoriza_condutor`

**Descrição:** M:N — PJs autorizam condutores.
**Fonte:** relacionamento `ClientePJ_autoriza_Condutor` (§3.4).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| cliente_pj_id | INTEGER | N | FK → `clientes_pj`. |
| condutor_cpf | CHAR(11) | N | FK → `condutores`. |
| data_autorizacao | DATE | N | — |
| data_revogacao | DATE | S | Vigência final. |
| ativo | BOOLEAN | N | — |

- **PK:** (cliente_pj_id, condutor_cpf)
- **FKs:** `fk_pac_pj` (CASCADE), `fk_pac_condutor` (RESTRICT)
- **CHECK:** `ck_pac_periodo`

---

## 19. `reservas`

**Descrição:** reserva de veículo por cliente, em granularidade progressiva Grupo→Tipo→Veiculo.
**Fonte:** entidade `Reserva` (§2.15) + relacionamentos 5–11.

| Coluna | Tipo | Nulo? | Domínio | Descrição |
|---|---|---|---|---|
| id_reserva | INTEGER (SERIAL) | N | — | PK. |
| cliente_id | INTEGER | N | FK | — |
| grupo_id | INTEGER | N | FK | Sempre informado (R04). |
| tipo_veiculo_id | INTEGER | S | FK | Opcional. |
| veiculo_id | INTEGER | S | FK | Opcional; se informado, R04 + R03. |
| patio_retirada_prevista_id | INTEGER | N | FK | — |
| patio_entrega_prevista_id | INTEGER | N | FK | — |
| data_hora_reserva | TIMESTAMPTZ | N | default now | — |
| data_hora_retirada_prevista | TIMESTAMPTZ | N | > now esperado | — |
| data_hora_devolucao_prevista | TIMESTAMPTZ | N | > retirada | R10. |
| estado | estado_reserva_enum | N | {EM_ANALISE, CONFIRMADA, EM_FILA_ESPERA, CANCELADA, NO_SHOW, EXPIRADA, CONCRETIZADA} | — |
| posicao_fila | INTEGER | S | — | Só se estado=EM_FILA_ESPERA. |
| canal | VARCHAR(30) | N | — | Site/app/balcão. |
| observacoes | TEXT | S | — | — |

- **PK:** `pk_reservas`
- **FKs:** RESTRICT em todas.
- **CHECKs:**
  - `ck_reservas_datas`: devolucao > retirada
  - `ck_reservas_fila_estado`: `posicao_fila IS NOT NULL` sse estado=EM_FILA_ESPERA
- **Triggers:**
  - `trg_reserva_sem_sobreposicao` — R03
  - `trg_reserva_consistencia` — R04
- **Índices:** `ix_reservas_cliente`, `ix_reservas_grupo_estado`, `ix_reservas_retirada_prev`, `ix_reservas_veiculo` (parcial)

---

## 20. `locacoes`

**Descrição:** contrato de locação efetivado. Snapshot de tarifa congelado.
**Fonte:** entidade `Locacao` (§2.16) + relacionamentos 6, 12–16.

| Coluna | Tipo | Tam. | Nulo? | Domínio | Descrição |
|---|---|---|---|---|---|
| id_locacao | INTEGER (SERIAL) | — | N | — | PK. |
| numero_contrato | VARCHAR | 30 | N | UNIQUE | R13. |
| reserva_id | INTEGER | — | S | UNIQUE, FK | 1:1 opcional com `reservas`. |
| cliente_id | INTEGER | — | N | FK | — |
| veiculo_id | INTEGER | — | N | FK | — |
| patio_retirada_prevista_id | INTEGER | — | N | FK | — |
| patio_retirada_real_id | INTEGER | — | S | FK | NULL até retirada. |
| patio_entrega_prevista_id | INTEGER | — | N | FK | — |
| patio_entrega_real_id | INTEGER | — | S | FK | NULL até devolução. |
| data_hora_retirada_prevista | TIMESTAMPTZ | — | N | — | — |
| data_hora_devolucao_prevista | TIMESTAMPTZ | — | N | > retirada | R10. |
| data_hora_retirada_real | TIMESTAMPTZ | — | S | — | — |
| data_hora_devolucao_real | TIMESTAMPTZ | — | S | > retirada_real | R10. |
| km_saida | INTEGER | — | S | ≥0 | — |
| km_chegada | INTEGER | — | S | ≥km_saida | R11. |
| nivel_combustivel_saida | nivel_combustivel_enum | — | S | {0_8..8_8} | A06. |
| nivel_combustivel_chegada | nivel_combustivel_enum | — | S | idem | — |
| politica_combustivel | politica_combustivel_enum | — | N | {CHEIO_CHEIO, CHEIO_QUALQUER, QUALQUER_QUALQUER} | — |
| valor_diaria_aplicada | NUMERIC(12,2) | — | N | ≥0 | Snapshot tarifa (R16). |
| valor_km_excedente_aplicado | NUMERIC(10,4) | — | N | ≥0 | idem. |
| estado_entrega | VARCHAR | 60 | S | — | Descrição textual. |
| estado_devolucao | VARCHAR | 60 | S | — | — |
| observacoes_retirada | TEXT | — | S | — | — |
| observacoes_devolucao | TEXT | — | S | — | — |
| status | status_locacao_enum | — | N | {EM_ABERTO, EM_ANDAMENTO, CONCLUIDA, CANCELADA_APOS_RETIRADA} | — |
| cnh_validada_em | TIMESTAMPTZ | — | S | — | Log de verificação (M08). |
| cnh_validade_na_retirada | DATE | — | S | — | Snapshot. |

- **PK:** `pk_locacoes`
- **UNIQUEs:** `uq_locacoes_numero_contrato`, `uq_locacoes_reserva`, `uq_locacoes_id_veic (id_locacao, veiculo_id)` — v2/ALTO-04
- **FKs:** reserva RESTRICT (v2/ALTA-04, era SET NULL); demais RESTRICT
- **CHECKs:**
  - `ck_locacoes_datas_previstas`, `ck_locacoes_datas_reais` — R10
  - `ck_locacoes_km` — R11
  - `ck_locacoes_valores`
  - `ck_locacoes_politica_cheio` — N06 parcial (coerência CHEIO_CHEIO × saída 8/8)
  - `ck_locacoes_status_coerencia` — N04 (tabela de coerência status × pátios/timestamps reais)
- **Triggers:**
  - `trg_locacao_sem_sobreposicao` — R02
  - `trg_locacao_concluida_fotos` (deferred) — N02
  - `trg_locacao_tem_condutor` (deferred) — N03
  - `trg_lc_cobertura_locacoes` (CONSTRAINT TRIGGER DEFERRED em UPDATE OF status/real) — v2/ALTA-03
- **Índices:** `ix_locacoes_cliente`, `ix_locacoes_veiculo_status`, `ix_locacoes_retirada_real`, `ix_locacoes_status`

---

## 21. `locacao_condutor`

**Descrição:** (N03) condutores por locação com períodos, permitindo revezamento.
**Fonte:** relacionamento `Condutor_dirige_Locacao` ajustado para (1,N) na revisão v2.

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| locacao_id | INTEGER | N | FK. |
| condutor_cpf | CHAR(11) | N | FK. |
| data_inicio_periodo | TIMESTAMPTZ | N | Início do turno. |
| data_fim_periodo | TIMESTAMPTZ | S | Fim; NULL = aberto. |
| principal | BOOLEAN | N | No máx. um TRUE por locação. |

- **PK:** (locacao_id, condutor_cpf, data_inicio_periodo)
- **FKs:** `fk_lc_locacao` (CASCADE), `fk_lc_condutor` (RESTRICT)
- **CHECK:** `ck_lc_periodo`
- **Índice único parcial:** `uq_locacao_condutor_principal` em `locacao_id` WHERE principal = TRUE
- **Triggers:**
  - `trg_locacao_condutor_autorizado` — R17 (PF=próprio; PJ=autorizado ativo)
  - `trg_cnh_valida_retirada` — R01 (inclui categoria CNH × tipo via `fn_cnh_habilita` — v2/ALTO-01), R05
  - `trg_lc_cobertura_locacao_condutor` (CONSTRAINT TRIGGER DEFERRED) — v2/ALTA-03

---

## 22. `protecoes_adicionais`

**Descrição:** catálogo de proteções adicionais contratáveis.
**Fonte:** entidade `ProtecaoAdicional` (§2.17).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| id_protecao | INTEGER (SERIAL) | N | PK. |
| nome | VARCHAR(80) | N | UNIQUE. |
| descricao | TEXT | S | — |
| valor_diaria | NUMERIC(10,2) | N | ≥0. |
| franquia | NUMERIC(12,2) | N | ≥0. |

- **UNIQUE:** `uq_protecoes_adicionais_nome`
- **CHECK:** `ck_protecoes_valores`

---

## 23. `locacao_protecao`

**Descrição:** M:N Locacao × Proteção, com valor e quantidade.
**Fonte:** relacionamento `Locacao_contrata_ProtecaoAdicional` (§3.23).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| locacao_id | INTEGER | N | FK. |
| protecao_id | INTEGER | N | FK. |
| valor_diaria_cobrada | NUMERIC(10,2) | N | ≥0; snapshot. |
| quantidade_dias | INTEGER | N | >0. |

- **PK:** (locacao_id, protecao_id)
- **FKs:** `fk_lp_locacao` (CASCADE), `fk_lp_protecao` (RESTRICT)
- **CHECK:** `ck_lp_valores`

---

## 24. `fotos_vistoria_locacao`

**Descrição:** M:N Foto × Locação (vistoria).
**Fonte:** relacionamento `Foto_vistoria_Locacao` (§3.30).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| veiculo_id | INTEGER | N | FK composta → `fotos`. |
| id_foto_local | INTEGER | N | idem. |
| locacao_id | INTEGER | N | FK → `locacoes`. |
| veiculo_id_loc | INTEGER | N | **v2/ALTO-04**: redundante com `veiculo_id` (CHECK iguais); serve à FK composta `(locacao_id, veiculo_id_loc)→locacoes(id_locacao, veiculo_id)`. |

- **PK:** (veiculo_id, id_foto_local, locacao_id)
- **FKs:** `fk_fvl_foto` (RESTRICT — preserva evidência N08), `fk_fvl_locacao` (CASCADE), `fk_fvl_locacao_veiculo` (FK composta, CASCADE; v2/ALTO-04)
- **CHECK (v2/ALTO-04):** `ck_fvl_veiculo_coerente` — `veiculo_id_loc = veiculo_id`
- **Trigger:** `trg_foto_vistoria_vinculo` — R14 (finalidade ≠ PROPAGANDA) e R18 (coerência temporal)
- **Índice:** `ix_fvl_locacao`

---

## 25. `cobrancas`

**Descrição:** cobrança financeira; liga-se a Locacao XOR Reserva.
**Fonte:** entidade `Cobranca` (§2.18) + relacionamentos 24–26.

| Coluna | Tipo | Nulo? | Domínio | Descrição |
|---|---|---|---|---|
| id_cobranca | INTEGER (SERIAL) | N | — | PK. |
| locacao_id | INTEGER | S | FK | XOR com reserva_id. |
| reserva_id | INTEGER | S | FK | idem. |
| cobranca_estornada_id | INTEGER | S | FK (auto) | Só se tipo=ESTORNO (R15). |
| data_emissao | TIMESTAMPTZ | N | default now | — |
| tipo_cobranca | tipo_cobranca_enum | N | {INICIAL, AJUSTE_FINAL, NO_SHOW, CANCELAMENTO, ESTORNO, AVULSA} | — |
| valor_total | NUMERIC(14,2) | N | ≥0 | Derivado; mantido por trigger. |
| status | status_cobranca_enum | N | {PENDENTE, PAGA, PARCIAL, CANCELADA, ESTORNADA} | — |

- **PK:** `pk_cobrancas`
- **FKs:** locacao RESTRICT, reserva RESTRICT, estorno RESTRICT
- **CHECKs:**
  - `ck_cobrancas_xor_alvo` — R12 (XOR)
  - `ck_cobrancas_estorno_vinculo` — R15
  - `ck_cobrancas_valor`
- **Triggers:**
  - `trg_cobranca_estorno_valida` — N05 + N06 — **v2/ALTO-02**: convertido para CONSTRAINT TRIGGER DEFERRED com guard contra re-entrada (UPDATE-eco do recálculo de `valor_total`)
  - `trg_itens_cobranca_total` (a partir de `itens_cobranca`) — mantém valor_total derivado
- **Índices:** `ix_cobrancas_locacao`, `ix_cobrancas_reserva`, `ix_cobrancas_status`

---

## 26. `itens_cobranca`

**Descrição:** itens de detalhamento da cobrança.
**Fonte:** entidade fraca `ItemCobranca` (§2.19).

| Coluna | Tipo | Nulo? | Descrição |
|---|---|---|---|
| cobranca_id | INTEGER | N | FK. |
| numero_item | INTEGER | N | Chave parcial. |
| descricao | VARCHAR(200) | N | — |
| tipo_lancamento | VARCHAR(40) | N | Ex.: DIARIA, KM_EXCEDENTE, PROTECAO, COMBUSTIVEL, MULTA. |
| quantidade | NUMERIC(10,3) | N | >0. |
| valor_unitario | NUMERIC(12,4) | N | ≥0. |
| valor_total | NUMERIC(14,2) | N | **coluna gerada** = quantidade × valor_unitario. |

- **PK:** (cobranca_id, numero_item)
- **FK:** `fk_itens_cobranca_cobranca` (CASCADE)
- **CHECKs:** `ck_itens_cobranca_qtd`, `ck_itens_cobranca_vunit`

---

## Domínios enumerados

| Nome ENUM | Valores |
|---|---|
| tipo_pessoa_enum | PF, PJ |
| tipo_patio_enum | PROPRIO, PARCEIRO |
| status_vaga_enum | LIVRE, OCUPADA, BLOQUEADA |
| situacao_veiculo_enum | DISPONIVEL, ALUGADO, MANUTENCAO, RESERVADO, BAIXADO |
| mecanizacao_enum | MANUAL, AUTOMATICA |
| finalidade_foto_enum | PROPAGANDA, VISTORIA_RETIRADA, VISTORIA_DEVOLUCAO, AVARIA_REPORTADA |
| estado_reserva_enum | EM_ANALISE, CONFIRMADA, EM_FILA_ESPERA, CANCELADA, NO_SHOW, EXPIRADA, CONCRETIZADA |
| status_locacao_enum | EM_ABERTO, EM_ANDAMENTO, CONCLUIDA, CANCELADA_APOS_RETIRADA |
| nivel_combustivel_enum | 0_8, 1_8, 2_8, 3_8, 4_8, 5_8, 6_8, 7_8, 8_8 |
| politica_combustivel_enum | CHEIO_CHEIO, CHEIO_QUALQUER, QUALQUER_QUALQUER |
| tipo_cobranca_enum | INICIAL, AJUSTE_FINAL, NO_SHOW, CANCELAMENTO, ESTORNO, AVULSA |
| status_cobranca_enum | PENDENTE, PAGA, PARCIAL, CANCELADA, ESTORNADA |
| categoria_cnh_enum | A, B, AB, C, AC, D, AD, E, AE |

Em ANSI SQL:1999 puro, cada ENUM equivale a `CHECK (coluna IN (...))` aplicado à coluna.

---

## Restrições de Integridade Globais

Regras que atravessam tabelas, materializadas por trigger ou EXCLUDE:

| # | Regra | Implementação |
|---|---|---|
| R01 | Condutor ativo na locação, CNH válida e **categoria compatível** com `tipos_veiculo.categoria_cnh_minima` | `trg_cnh_valida_retirada` + `fn_cnh_habilita` — v2/ALTO-01 |
| R02 | Não-sobreposição de locações por veículo | `trg_locacao_sem_sobreposicao` |
| R03 | Não-sobreposição de reservas CONFIRMADAS com veículo específico | `trg_reserva_sem_sobreposicao` |
| R04 | Consistência Grupo↔TipoVeiculo↔Veiculo na Reserva | `trg_reserva_consistencia` |
| R05 | CNH válida no momento da retirada (subset de R01) | `trg_cnh_valida_retirada` |
| R06 | Vaga ocupada por no máximo um veículo | UNIQUE duplo em `ocupacoes_vaga` |
| R07 | `patios.tipo ∈ {PROPRIO, PARCEIRO}` | ENUM |
| R08 | Enumerações de `estado`, `status`, `finalidade`, `tipoCobranca`, `nivelCombustivel*`, `politicaCombustivel`, `tipoPessoa`, `situacao` | ENUMs |
| R09 | Não-sobreposição de vigências de `tarifas_grupo` | `ck_tarifas_grupo_sem_sobreposicao` (EXCLUDE) |
| R10 | `devolucao_prevista > retirada_prevista` e análogos reais | CHECK |
| R11 | `km_chegada >= km_saida` | CHECK |
| R12 | Cobranca XOR (Locacao, Reserva) | CHECK |
| R13 | `locacoes.numero_contrato` UNIQUE | UNIQUE |
| R14 | Foto com finalidade de vistoria/avaria deve vincular-se à Locacao (duas direções); propaganda não pode | `trg_foto_vistoria_vinculo` + `trg_foto_vistoria_requer_vinculo` (v2/ALTO-03) |
| R15 | `tipo_cobranca=ESTORNO` ⇔ `cobranca_estornada_id IS NOT NULL` | CHECK |
| R16 | `valor_diaria_aplicada`/`valor_km_excedente_aplicado` congelam tarifa vigente na retirada | Documental + coluna em `locacoes`; ETL valida |
| R17 | Condutor PF=próprio; PJ=autorizado ativo | `trg_locacao_condutor_autorizado` |
| R18 | Data de foto de vistoria coerente com evento | `trg_foto_vistoria_vinculo` |
| N02 | Locacao CONCLUIDA exige ≥1 foto de retirada E ≥1 de devolução | `trg_locacao_concluida_fotos` (deferred) |
| N03 | Locacao em status avançado exige ≥1 condutor; no máx. 1 principal | `trg_locacao_tem_condutor` (deferred) + índice único parcial |
| N04 | Coerência status × pátios/timestamps reais | `ck_locacoes_status_coerencia` (CHECK) |
| N05 | Estorno: origem não-estornada, em status PAGA/PARCIAL, soma ≤ original | `trg_cobranca_estorno_valida` |
| N06 | Estorno no mesmo alvo (Locacao XOR Reserva) que a cobrança original | `trg_cobranca_estorno_valida` |
| N06* (combustível) | `politica=CHEIO_CHEIO` ⇒ saída = 8/8 | `ck_locacoes_politica_cheio` |
| derivado | `cobrancas.valor_total = SUM(itens_cobranca.valor_total)` | `trg_itens_cobranca_total` |

| ALTA-02 | Cliente PF/PJ: totalidade e coerência da especialização | `trg_cliente_totalidade_*` (3 triggers deferred) + `uq_clientes_id_tipo` + FKs compostas |
| ALTA-03 | Cobertura temporal total de condutores quando `locacoes.status='CONCLUIDA'` | `trg_lc_cobertura_*` (deferred) via `fn_locacao_condutor_cobertura_total` |
| ALTA-04 | Reserva não pode ser DELETE-limpa se tem locação encadeada | `fk_locacoes_reserva` = RESTRICT |
| ALTA-05 | `ocupacoes_vaga` não apaga em cascata quando veículo/vaga somem | FKs RESTRICT |
| ALTO-01 | Categoria CNH do condutor × tipo do veículo | `fn_cnh_habilita` + `categoria_cnh_minima` em `tipos_veiculo` |
| ALTO-03 | Foto de vistoria exige vínculo em `fotos_vistoria_locacao` (direção reversa de R14) | `trg_foto_vistoria_requer_vinculo` |
| ALTO-04 | Foto de vistoria e locação referem o mesmo veículo | `uq_locacoes_id_veic` + `fk_fvl_locacao_veiculo` + `ck_fvl_veiculo_coerente` |

Pendências conscientes sem enforcement automatizado (documentais): N01 (extensão de contrato cruzando vigência — operador abre nova locação encadeada), N07 (parâmetros de multa de combustível — cálculo manual), N08 (Foto × baixa de Veiculo — mitigado por FK RESTRICT e baixa lógica), N09 (documental PF↔Condutor de PJ).

---

## Resumo de constraints nomeadas

### Primary keys (26)

`pk_patios`, `pk_vagas`, `pk_grupos`, `pk_tarifas_grupo`, `pk_tipos_veiculo`, `pk_acessorios`, `pk_tipos_veiculo_acessorios`, `pk_veiculos`, `pk_prontuarios`, `pk_itens_prontuario`, `pk_fotos`, `pk_ocupacoes_vaga` (implícita via PK simples), `pk_condutores`, `pk_clientes`, `pk_clientes_telefones`, `pk_clientes_pf`, `pk_clientes_pj`, `pk_pj_autoriza_condutor`, `pk_reservas`, `pk_locacoes`, `pk_locacao_condutor`, `pk_protecoes_adicionais`, `pk_locacao_protecao`, `pk_fotos_vistoria_locacao`, `pk_cobrancas`, `pk_itens_cobranca`.

### Unique (não-PK)

`uq_patios_codigo`, `uq_grupos_codigo`, `uq_acessorios_nome`, `uq_veiculos_placa`, `uq_veiculos_chassi`, `uq_veiculos_renavam`, `uq_clientes_email`, `uq_condutores_cnh`, `uq_clientes_pf_cpf`, `uq_clientes_pf_condutor`, `uq_clientes_pj_cnpj`, `uq_locacoes_numero_contrato`, `uq_locacoes_reserva`, `uq_ocupacoes_vaga`, `uq_protecoes_adicionais_nome`, `uq_locacao_condutor_principal` (índice único parcial); **novos na v2:** `uq_clientes_id_tipo (id_cliente, tipo_pessoa)` (ALTA-02), `uq_locacoes_id_veic (id_locacao, veiculo_id)` (ALTO-04).

### Foreign keys (principais)

`fk_vagas_patios`, `fk_tarifas_grupo_grupo`, `fk_tipos_veiculo_grupo`, `fk_tva_tipo`, `fk_tva_acessorio`, `fk_veiculos_tipo`, `fk_veiculos_patio_origem`, `fk_prontuarios_veiculo`, `fk_itens_prontuario_prontuario`, `fk_fotos_veiculo`, `fk_ocupacoes_vaga_veiculo`, `fk_ocupacoes_vaga_vaga`, `fk_clientes_telefones`, `fk_clientes_pf_cliente`, `fk_clientes_pf_condutor`, `fk_clientes_pj_cliente`, `fk_pac_pj`, `fk_pac_condutor`, `fk_reservas_cliente`, `fk_reservas_grupo`, `fk_reservas_tipo`, `fk_reservas_veiculo`, `fk_reservas_patio_ret`, `fk_reservas_patio_ent`, `fk_locacoes_reserva`, `fk_locacoes_cliente`, `fk_locacoes_veiculo`, `fk_locacoes_patio_ret_prev`, `fk_locacoes_patio_ret_real`, `fk_locacoes_patio_ent_prev`, `fk_locacoes_patio_ent_real`, `fk_lc_locacao`, `fk_lc_condutor`, `fk_lp_locacao`, `fk_lp_protecao`, `fk_fvl_foto`, `fk_fvl_locacao`, `fk_cobrancas_locacao`, `fk_cobrancas_reserva`, `fk_cobrancas_estorno`, `fk_itens_cobranca_cobranca`.

**Novas na v2:** `fk_clientes_pf_cliente_tipo`, `fk_clientes_pj_cliente_tipo` (ALTA-02); `fk_fvl_locacao_veiculo` (ALTO-04).

### CHECKs relevantes

`ck_patios_capacidade`, `ck_patios_uf`, `ck_grupos_franquia`, `ck_tarifas_grupo_periodo`, `ck_tarifas_grupo_valores`, `ck_tarifas_grupo_sem_sobreposicao` (EXCLUDE), `ck_tipos_veiculo_portas`, `ck_tipos_veiculo_lotacao`, `ck_tipos_veiculo_ano`, `ck_veiculos_km`, `ck_veiculos_ano`, `ck_itens_prontuario_km`, `ck_condutores_cpf`, `ck_clientes_pf_cpf_formato`, `ck_clientes_pf_cpf_condutor_igual`, `ck_clientes_pf_sexo`, `ck_clientes_pj_cnpj_formato`, `ck_pac_periodo`, `ck_reservas_datas`, `ck_reservas_fila_estado`, `ck_locacoes_datas_previstas`, `ck_locacoes_datas_reais`, `ck_locacoes_km`, `ck_locacoes_valores`, `ck_locacoes_politica_cheio`, `ck_locacoes_status_coerencia`, `ck_lc_periodo`, `ck_lp_valores`, `ck_protecoes_valores`, `ck_cobrancas_xor_alvo`, `ck_cobrancas_estorno_vinculo`, `ck_cobrancas_valor`, `ck_itens_cobranca_qtd`, `ck_itens_cobranca_vunit`.

**Novos na v2:** `ck_clientes_pf_tipo`, `ck_clientes_pj_tipo` (ALTA-02); `ck_fvl_veiculo_coerente` (ALTO-04).

### Triggers

`trg_itens_cobranca_total`, `trg_locacao_sem_sobreposicao`, `trg_reserva_sem_sobreposicao`, `trg_reserva_consistencia`, `trg_foto_vistoria_vinculo`, `trg_locacao_concluida_fotos` (deferred), `trg_locacao_condutor_autorizado`, `trg_cnh_valida_retirada`, `trg_locacao_tem_condutor` (deferred), `trg_cobranca_estorno_valida` (v2: CONSTRAINT TRIGGER DEFERRED).

**Novos na v2:** `trg_cliente_totalidade_clientes`, `trg_cliente_totalidade_pf`, `trg_cliente_totalidade_pj` (ALTA-02); `trg_lc_cobertura_locacao_condutor`, `trg_lc_cobertura_locacoes` (ALTA-03); `trg_foto_vistoria_requer_vinculo` (ALTO-03).

**Funções auxiliares novas:** `fn_cliente_totalidade`, `fn_cnh_habilita`, `fn_locacao_condutor_cobertura_total`, `fn_foto_vistoria_requer_vinculo`.

### Índices não-triviais

`ix_veiculos_situacao`, `ix_veiculos_tipo`, `ix_veiculos_patio_origem`, `ix_fotos_finalidade`, `ix_reservas_cliente`, `ix_reservas_grupo_estado`, `ix_reservas_retirada_prev`, `ix_reservas_veiculo` (parcial), `ix_locacoes_cliente`, `ix_locacoes_veiculo_status`, `ix_locacoes_retirada_real`, `ix_locacoes_status`, `ix_locacao_condutor_cpf`, `ix_fvl_locacao`, `ix_cobrancas_locacao` (parcial), `ix_cobrancas_reserva` (parcial), `ix_cobrancas_status`.

### Views gerenciais

- `vw_veiculos_disponiveis_por_patio` — relatório 12.a do enunciado.
- `vw_locacoes_em_andamento` — relatório 12.b.
- `vw_reservas_por_grupo_patio_cidade` — relatório 12.c (nova, v2/ALTA-06).
- `vw_grupos_alugados_por_origem_cliente` — relatório 12.d (nova, v2/ALTA-06).
- `vw_movimentacao_patio` — insumo para a matriz de Markov do item 13 do enunciado.

---

## Alterações desta iteração (v2 do dicionário)

Esta versão foi reescrita incrementalmente para refletir correções aplicadas no esquema lógico e físico em resposta às revisões adversariais (`docs/revisao-logico.md` e `docs/revisao-fisico.md`).

| ID da revisão | Onde impactou o dicionário |
|---|---|
| ALTA-01 | Sem mudança (físico já armazenava `cor` em `veiculos`); o conceitual foi retificado. |
| ALTA-02 | Nova coluna `tipo_pessoa` em `clientes_pf` e `clientes_pj`; UNIQUE composto em `clientes`; FKs compostas; triggers `trg_cliente_totalidade_*`; CHECKs `ck_clientes_pf_tipo` / `ck_clientes_pj_tipo`. |
| ALTA-03 | Trigger `trg_lc_cobertura_locacao_condutor` e `trg_lc_cobertura_locacoes`; função `fn_locacao_condutor_cobertura_total`. Referenciado em `locacoes` e `locacao_condutor`. |
| ALTA-04 | `fk_locacoes_reserva` alterado para RESTRICT. |
| ALTA-05 | `fk_ocupacoes_vaga_*` alterados para RESTRICT. |
| ALTA-06 | Views `vw_reservas_por_grupo_patio_cidade` e `vw_grupos_alugados_por_origem_cliente`. |
| ALTO-01 | Coluna `tipos_veiculo.categoria_cnh_minima`; função `fn_cnh_habilita`; lógica estendida em `fn_cnh_valida_retirada`. |
| ALTO-02 | `trg_cobranca_estorno_valida` agora CONSTRAINT TRIGGER DEFERRED com guard de re-entrada. |
| ALTO-03 | Trigger `trg_foto_vistoria_requer_vinculo`; função `fn_foto_vistoria_requer_vinculo`. |
| ALTO-04 | Coluna `fotos_vistoria_locacao.veiculo_id_loc`; UNIQUE composto em `locacoes`; FK composta `fk_fvl_locacao_veiculo`; CHECK `ck_fvl_veiculo_coerente`. |

Pendências MÉDIAS e BAIXAS das revisões permanecem não-tratadas nesta iteração — ver §Alterações em `logico/esquema-logico.md` (§10).
