<!--
Avaliação 01 — Modelagem de DW — Parte I
Grupo:
  - Gustavo Oliveira Pessanha da Silva (DRE 122051824)
  - André Vinícius Lobo Giron (DRE 122050404)
Arquivo: docs/relatorio-final.md
Data: 2026-04-18
-->

# Avaliação 01 — Modelagem de Data Warehouse — Parte I

## Modelagem do Sistema Transacional (OLTP) de uma Locadora de Veículos

---

**Disciplina:** Modelagem de Data Warehouse
**Avaliação:** 01 — Parte I (Projeto do Banco de Dados Relacional do Sistema Transacional)
**Data de entrega:** 18 de abril de 2026
**Repositório GitHub:** `https://github.com/<usuario>/locadora-dw-parte1` (placeholder — a URL final deve ser preenchida no momento da postagem)

### Grupo

| Nome completo | DRE |
|---|---|
| Gustavo Oliveira Pessanha da Silva | 122051824 |
| André Vinícius Lobo Giron | 122050404 |

---

## Sumário

1. Sumário executivo
2. Contexto do problema
3. Escopo do trabalho
4. Modelo conceitual (MER/EER)
5. Modelo lógico (relacional)
6. Modelo físico (DDL PostgreSQL)
7. Dicionário de dados
8. Processo de revisão adversarial
9. Pendências e ressalvas conscientes
10. Referências bibliográficas
11. Anexos — lista de artefatos entregues

---

## 1. Sumário executivo

Esta entrega corresponde à **Parte I** da Avaliação 01. O objeto é o projeto do banco de dados **OLTP (transacional)** de UMA das seis locadoras associadas que compartilham pátios — cumprindo o item 9 do enunciado ("o seu grupo fará o papel de uma empresa de consultoria de TIC que é responsável pelos sistemas operativos de UMA das empresas"). O DW integrado é objeto da Parte II e não está modelado aqui.

**Metodologia.** Aplicou-se um pipeline de três fases com revisão adversarial independente em cada etapa:

1. Modelo **conceitual** em MER Estendido, notação Elmasri & Navathe (7ª ed., caps. 3, 4 e 10) — artefato `conceitual/modelo-conceitual.md`.
2. Modelo **lógico** relacional pelos sete passos de mapeamento de E&N cap. 9, com normalização pelo cap. 14 — artefato `logico/esquema-logico.md`.
3. Modelo **físico** em DDL PostgreSQL, compatível com ANSI SQL:1999+ — artefato `fisico/schema.sql`; acompanhado de `dicionario/dicionario-dados.md`.

Cada fase passou por **revisão adversarial** (agente `revisor-adversarial`): conceitual (7 ALTOS + 9 MÉDIOS + 6 BAIXOS); lógico (6 ALTOS + 9 MÉDIOS + 6 BAIXOS); físico (4 ALTOS + 7 MÉDIOS + 6 BAIXOS). Os 17 achados de severidade ALTA foram todos **corrigidos em iteração v2**, verificada em revisão delta (`docs/revisao-v2-delta.md`) que emitiu **APROVADO PARA DOCUMENTADOR**, restando apenas pendências documentais leves (D01–D05) absorvidas neste relatório (§9).

**Resultado.** Um OLTP com 26 tabelas, 13 tipos ENUM, ≈40 FKs nomeadas, ≈35 CHECKs, 14 triggers (incluindo 6 `CONSTRAINT TRIGGER DEFERRED` para regras intra-transação), `EXCLUDE USING gist` para não-sobreposição temporal, 5 views gerenciais alinhadas aos 4 relatórios de `§12` do enunciado e uma view-insumo para a matriz de Markov do `§13`. Todas as tabelas estão em **3FN ou superior**, com quatro desnormalizações deliberadas e documentadas (snapshot de tarifa, grupo replicado em reserva, total derivado em cobrança, coluna gerada em item de cobrança).

---

## 2. Contexto do problema

Seis locadoras independentes — cada uma operando um pátio em um dos pontos estratégicos do Rio de Janeiro (Galeão, Santos Dumont, Rodoviária, Rio Sul, Nova América, Barra Shopping) — decidiram **compartilhar os pátios**: o veículo alugado numa delas pode ser retirado e devolvido em qualquer dos seis pátios. Cada empresa mantém seu próprio OLTP (sistema transacional); a integração se dá a posteriori em um Data Warehouse (objeto da Parte II).

Os cinco **conceitos centrais do universo de discurso** (enunciado, item 11) são: **cliente, veículo (frota), pátio, reserva e locação**. O OLTP deve suportar também **cobrança**, **prontuário de veículo**, **fotos de vistoria** e **controle de vagas nos pátios**.

O banco de dados deve viabilizar quatro **relatórios gerenciais** (enunciado, item 12):

- **12.a — Controle de pátio:** quantitativo de veículos por grupo e por origem (frota própria × frota das cinco associadas).
- **12.b — Controle das locações:** quantitativo por grupo, tempo decorrido e tempo restante para devolução.
- **12.c — Controle de reservas:** reservas por grupo, pátio, cidade de origem do cliente e janela temporal.
- **12.d — Grupos mais alugados** cruzados com origem do cliente.

E uma **análise estocástica** (item 13): matriz de Markov para previsão de ocupação de pátios, a partir de percentuais de movimentação entre pátios de retirada e entrega.

Nossa locadora específica — modelada aqui — compartilha pátios com as outras cinco. O modelo precisa acomodar (i) `Patio.tipo ∈ {PROPRIO, PARCEIRO}` para distinguir pátio próprio de pátio de parceira, (ii) quatro papéis de pátio em `Locacao` (retirada/entrega previstas e reais) para alimentar 12.c e a matriz de Markov, (iii) Grupo como entidade de primeira classe por ser elemento-chave dos 4 relatórios, e (iv) distinção entre **tipo** de veículo (marca/modelo/versão/mecanização) e **instância** (placa/chassi).

---

## 3. Escopo do trabalho

### 3.1 Dentro de escopo (esta Parte I)

- Cadastro de **clientes** PF e PJ, com especialização total e disjunta.
- Cadastro de **condutores** (entidade forte; ClientePF 1:1, ClientePJ autoriza M:N).
- Catálogo de **frota**: Grupo → TipoVeiculo → Veiculo; acessórios; prontuário; fotos.
- **Pátios e vagas**: pátios próprios e parceiros; ocupação atual de vagas.
- **Reservas** (com fila de espera como estado) e **locações** (com pátios previstos × reais).
- **Cobrança**: inicial, ajuste final, no-show, cancelamento, estorno (auto-relacionamento); ligada a Locacao XOR Reserva.
- **Proteções adicionais** contratadas.
- Integridade declarativa e procedural: PK, FK, UNIQUE, CHECK, ENUM, TRIGGER, `EXCLUDE` (btree_gist).
- Views gerenciais alinhadas aos 4 relatórios de `§12`.

### 3.2 Fora de escopo

Conforme o enunciado item 10:

- Sistemas auxiliares de **RH**, **Compras**, **Fornecedores**.
- Integração financeira externa (gateway de pagamento).
- Modelagem dimensional do **Data Warehouse** (Parte II, em duas semanas).
- Dashboards e relatórios gerenciais **globais** (Parte II).

---

## 4. Modelo conceitual

Notação: MER Estendido (EER) segundo Elmasri & Navathe, 7ª ed. (caps. 3, 4, 10). Fonte normativa: `conceitual/modelo-conceitual.md`.

### 4.1 Entidades (19)

1. **Cliente** (superclasse).
2. **ClientePF** (subclasse total/disjunta).
3. **ClientePJ** (subclasse total/disjunta).
4. **Condutor** (entidade forte, PK natural CPF).
5. **Grupo**.
6. **TarifaGrupo** (fraca de Grupo; vigência histórica).
7. **TipoVeiculo**.
8. **Acessorio**.
9. **Veiculo** (instância).
10. **Prontuario** (fraca 1:1 de Veiculo).
11. **ItemProntuario** (fraca de Prontuario).
12. **Foto** (fraca de Veiculo; finalidade enumerada).
13. **Patio**.
14. **Vaga** (fraca de Patio).
15. **Reserva**.
16. **Locacao**.
17. **ProtecaoAdicional**.
18. **Cobranca**.
19. **ItemCobranca** (fraca de Cobranca).

### 4.2 Relacionamentos (32)

Os relacionamentos estão enumerados em `conceitual/modelo-conceitual.md` §3. Destacam-se:

- **Cliente ↔ Reserva/Locacao** (1:N em cada).
- **ClientePF ↔ Condutor** 1:1 (mesmo CPF); **ClientePJ ↔ Condutor** M:N (`autoriza`, com atributos de vigência).
- **Condutor_dirige_Locacao** — promovido a M:N com atributos `dataInicioPeriodo`, `dataFimPeriodo`, `principal` para acomodar motoristas rotativos em contratos PJ longos (N03).
- **Reserva_mira** → Grupo (obrigatório), TipoVeiculo (opcional), Veiculo (opcional) — consistência triádica formalizada como regra R04.
- **Locacao** tem **quatro** papéis de Pátio: retirada/entrega × previsto/real — permite aderência planejado×realizado e alimenta Markov (A04).
- **Cobranca** liga-se a Locacao XOR Reserva (R12); auto-relacionamento `estorna` (N05, N06).
- **TipoVeiculo ↔ Acessorio** M:N; **TipoVeiculo ↔ Grupo** 1:N.

### 4.3 Especializações

- **Cliente → {ClientePF, ClientePJ}** — total, disjunta, discriminador `tipoPessoa`. Justificativa: divergência de identificador natural (CPF × CNPJ), atributos e relacionamentos.
- **Condutor NÃO é subclasse** — é entidade forte. Essa decisão (A03) elimina duplicação de CPF/CNH quando uma pessoa física é simultaneamente ClientePF e condutor autorizado de uma PJ.

### 4.4 Diagrama ER (Mermaid)

O diagrama completo está em `conceitual/modelo-conceitual.md §5` (renderizável no GitHub). Reprodução condensada:

```mermaid
erDiagram
    CLIENTE ||--o| CLIENTE_PF : "especializa"
    CLIENTE ||--o| CLIENTE_PJ : "especializa"
    CLIENTE_PF ||--|| CONDUTOR : "eh (1:1)"
    CLIENTE_PJ }o--o{ CONDUTOR : "autoriza (M:N)"
    CLIENTE ||--o{ RESERVA : "realiza"
    CLIENTE ||--o{ LOCACAO : "firma"
    CONDUTOR ||--o{ LOCACAO : "dirige (1:N via período)"
    RESERVA |o--o| LOCACAO : "origina"
    RESERVA }o--|| GRUPO : "mira"
    LOCACAO }o--|| VEICULO : "envolve"
    LOCACAO }o--|| PATIO : "retirada/entrega x previsto/real"
    VEICULO }o--|| TIPO_VEICULO : "pertence"
    TIPO_VEICULO }o--|| GRUPO : "classificado"
    TIPO_VEICULO }o--o{ ACESSORIO : "possui"
    GRUPO ||--|{ TARIFA_GRUPO : "vigência (fraca)"
    VEICULO ||--|| PRONTUARIO : "possui (fraca)"
    VEICULO ||--o{ FOTO : "possui (fraca)"
    FOTO }o--o{ LOCACAO : "vistoria"
    PATIO ||--|{ VAGA : "contém (fraca)"
    VEICULO |o--o| VAGA : "ocupa"
    COBRANCA ||--|{ ITEM_COBRANCA : "contém (fraca)"
    COBRANCA |o--o{ COBRANCA : "estorna"
    LOCACAO ||--o{ COBRANCA : "gera"
    RESERVA ||--o{ COBRANCA : "gera"
```

### 4.5 Decisões-chave de modelagem

As 18 decisões estruturais estão detalhadas em `conceitual/modelo-conceitual.md §6`. Síntese:

| # | Decisão | Referência |
|---|---------|-----------|
| 1 | **Grupo** como entidade (não atributo) — relatórios §12 centram em Grupo | E&N cap. 3 |
| 2 | **TipoVeiculo** separado de Veiculo — reserva por tipo sem fixar placa | E&N cap. 3 |
| 3 | **TarifaGrupo** fraca histórica — preservar tarifa da época | E&N cap. 4 |
| 4 | **Patio** com atributo `tipo` em vez de especialização Proprio/Parceiro — economia | E&N cap. 4 |
| 5 | **Vaga** fraca; ocupação como estado atual | E&N cap. 10 |
| 6 | **Reserva** aponta Grupo (obrig.) + TipoVeiculo (opc.) + Veiculo (opc.) | enunciado |
| 7 | Fila de espera como **estado** da reserva, não entidade | E&N cap. 10 |
| 8 | Múltiplas **Cobrancas** por Locacao/Reserva (inicial + ajuste final + no-show) | enunciado |
| 9 | **Foto** com discriminador `finalidade` (enum) — evita subclasses de foto | A02 |
| 10 | `Veiculo_origem_Patio` explícito — alimenta 12.a e Markov | enunciado |
| 11 | **Snapshot de tarifa** em Locacao (`valor_diaria_aplicada`, `valor_km_excedente_aplicado`) — imune a edição retroativa (A01, R16) | auditoria |
| 12 | Domínio enumerado de `Foto.finalidade` — vistoria retirada/devolução/avaria (A02) | enunciado |
| 13 | **Condutor promovido a entidade forte** com PK natural CPF (A03) | integridade |
| 14 | **4 papéis de Patio em Locacao** — previsto × real, retirada × entrega (A04) | Markov |
| 15 | **Cobranca XOR (Locacao, Reserva)** + auto-relacionamento de estorno (A05) | no-show |
| 16 | Atributos de **combustível e política** em Locacao (A06) | enunciado |
| 17 | **Consistência Grupo↔Tipo↔Veiculo na Reserva** formalizada como R04 (A07) | integridade |
| 18 | `cor` em Veiculo (não em TipoVeiculo) — propriedade de instância (M03 resolvido) | corrige ALTA-01 do lógico |

---

## 5. Modelo lógico

Fonte normativa: `logico/esquema-logico.md`. Mapeamento pelos **8 passos de E&N cap. 9** (os 7 clássicos + passo dedicado à especialização).

### 5.1 Resumo do mapeamento

26 tabelas produzidas:

- **Entidades fortes** (11): `clientes`, `condutores`, `grupos`, `tipos_veiculo`, `acessorios`, `veiculos`, `patios`, `reservas`, `locacoes`, `protecoes_adicionais`, `cobrancas`.
- **Entidades fracas** (6): `tarifas_grupo`, `prontuarios`, `itens_prontuario`, `fotos`, `vagas`, `itens_cobranca`.
- **Associativas M:N** (5): `clientes_pj_autoriza_condutor`, `tipos_veiculo_acessorios`, `locacao_protecao`, `fotos_vistoria_locacao`, `locacao_condutor`.
- **Especialização (3 tabelas, estratégia 8B)**: `clientes` (superclasse) + `clientes_pf` + `clientes_pj`.
- **Multivalorado** (1): `clientes_telefones`.
- **Ocupação de vaga**: `ocupacoes_vaga`.

### 5.2 Estratégia de especialização

Adotou-se **8B — classe-por-subclasse** (3 tabelas): `clientes` com discriminador `tipo_pessoa` + `clientes_pf` + `clientes_pj`, cada subclasse referenciando a superclasse com FK UNIQUE. Alternativas 8A (tabela única com NULLs estruturais), 8C (sem superclasse) e 8D (múltiplas heranças) foram descartadas com justificativa em `logico/esquema-logico.md §2.8`.

**Integridade da especialização (ALTA-02 resolvido na v2).** A totalidade e coerência da especialização é imposta por **três mecanismos complementares**: (i) discriminador replicado nas subclasses com CHECK fixo (`tipo_pessoa='PF'` / `'PJ'`); (ii) UNIQUE composto `(id_cliente, tipo_pessoa)` em `clientes` com FKs compostas das subclasses; (iii) três `CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED` que validam no COMMIT que todo cliente PF tem exatamente uma linha em `clientes_pf` (e nenhuma em `clientes_pj`) — e simétrico para PJ.

### 5.3 Normalização

Análise tabela-por-tabela em `logico/esquema-logico.md §5`. Síntese:

- Todas as tabelas em **3FN ou superior** (a maioria em BCNF).
- **Quatro desnormalizações deliberadas e documentadas**:
  1. `reservas.grupo_id` replicado mesmo quando derivável de `veiculo_id` — **preserva a intenção declarada do cliente** (A07, R04). Reserva pode ter só Grupo sem Tipo/Veiculo, então a denormalização é também necessidade estrutural.
  2. `locacoes.valor_diaria_aplicada` / `valor_km_excedente_aplicado` — **snapshot de tarifa** para imunizar contra edição retroativa em `tarifas_grupo` (A01, R16).
  3. `cobrancas.valor_total` — atributo derivado, mantido por trigger (`trg_itens_cobranca_total`) por performance e auditoria.
  4. `itens_cobranca.valor_total` — **coluna gerada** (`GENERATED ALWAYS AS (quantidade*valor_unitario) STORED`) — traz a derivação para o nível DDL.

### 5.4 Mapeamento para os relatórios §12 do enunciado

A §8 do lógico (nova na v2, em resposta a ALTA-06) mapeia explicitamente cada um dos 4 relatórios do enunciado para tabelas-fonte, esboço SQL e view de apoio:

| Relatório | View de apoio | Tabelas fonte |
|---|---|---|
| 12.a Controle de pátio | `vw_veiculos_disponiveis_por_patio` | `veiculos`, `tipos_veiculo`, `grupos`, `patios` |
| 12.b Controle das locações | `vw_locacoes_em_andamento` | `locacoes`, `veiculos`, `tipos_veiculo`, `grupos` |
| 12.c Controle de reservas | `vw_reservas_por_grupo_patio_cidade` (nova v2) | `reservas`, `clientes`, `patios`, `grupos` |
| 12.d Grupos mais alugados × origem | `vw_grupos_alugados_por_origem_cliente` (nova v2) | `locacoes`, `clientes`, `veiculos`, `tipos_veiculo`, `grupos` |
| 13. Matriz de Markov | `vw_movimentacao_patio` | `locacoes` (pátios reais) |

### 5.5 Diagrama lógico (Mermaid)

Fonte: `logico/esquema-logico.md §4`. Reproduzido aqui (condensado):

```mermaid
erDiagram
    clientes ||--o| clientes_pf : especializa
    clientes ||--o| clientes_pj : especializa
    clientes_pf }o--|| condutores : "eh"
    clientes_pj ||--o{ clientes_pj_autoriza_condutor : autoriza
    condutores ||--o{ clientes_pj_autoriza_condutor : autorizado_por
    clientes ||--o{ reservas : realiza
    clientes ||--o{ locacoes : firma
    condutores ||--o{ locacao_condutor : dirige
    locacoes ||--|{ locacao_condutor : tem_condutor
    grupos ||--|{ tarifas_grupo : vigencias
    grupos ||--o{ tipos_veiculo : classifica
    tipos_veiculo ||--o{ tipos_veiculo_acessorios : possui
    acessorios ||--o{ tipos_veiculo_acessorios : aparece_em
    tipos_veiculo ||--o{ veiculos : tipo_de
    patios ||--o{ veiculos : origem_de
    veiculos ||--|| prontuarios : possui
    prontuarios ||--o{ itens_prontuario : registra
    veiculos ||--o{ fotos : possui
    fotos ||--o{ fotos_vistoria_locacao : vistoria_em
    locacoes ||--o{ fotos_vistoria_locacao : vistoriada_por
    patios ||--|{ vagas : contem
    veiculos ||--o| ocupacoes_vaga : ocupa
    vagas ||--o| ocupacoes_vaga : ocupada_por
    reservas |o--o| locacoes : origina
    locacoes ||--o{ locacao_protecao : contrata
    protecoes_adicionais ||--o{ locacao_protecao : oferta
    locacoes ||--o{ cobrancas : gera
    reservas ||--o{ cobrancas : gera
    cobrancas ||--o{ cobrancas : estorna
    cobrancas ||--|{ itens_cobranca : contem
```

---

## 6. Modelo físico

Fonte normativa: `fisico/schema.sql` (1.587 linhas). Dialeto: **PostgreSQL ≥ 14** (compatível com ANSI SQL:1999+ exceto onde explicitamente anotado). Schema lógico: `locadora`.

### 6.1 Estatísticas do DDL

| Elemento | Quantidade |
|---|---|
| Tabelas | 26 |
| Tipos ENUM | 13 |
| Primary keys | 26 |
| Unique (não-PK) | 17 (incluindo `uq_clientes_id_tipo` e `uq_locacoes_id_veic` da v2) |
| Foreign keys nomeadas | ≈ 40 |
| CHECKs nomeados | ≈ 35 |
| Triggers | 14 (6 são `CONSTRAINT TRIGGER DEFERRED`) |
| Funções PL/pgSQL | 11 |
| Views gerenciais | 5 |
| Índices não-triviais | ≈ 17 |
| Extensões requeridas | `btree_gist` (+ uso de `range_agg`/`tstzmultirange`, disponíveis a partir do PostgreSQL 14) |

### 6.2 Estratégias de integridade

**Declarativa (preferencial).**

- **ENUMs** para os 13 domínios fechados (`tipo_pessoa_enum`, `tipo_patio_enum`, `status_vaga_enum`, `situacao_veiculo_enum`, `mecanizacao_enum`, `finalidade_foto_enum`, `estado_reserva_enum`, `status_locacao_enum`, `nivel_combustivel_enum`, `politica_combustivel_enum`, `tipo_cobranca_enum`, `status_cobranca_enum`, `categoria_cnh_enum`). Em ANSI puro, cada ENUM equivale a `CHECK (coluna IN (...))`.
- **UNIQUE simples** em chaves naturais (`placa`, `chassi`, `renavam`, `cpf`, `cnpj`, `email`, `cnh_numero`, `codigo` de Grupo e de Patio, `numero_contrato` de Locacao, `nome` de Acessorio/ProtecaoAdicional).
- **UNIQUE composto** para suportar FKs compostas: `uq_clientes_id_tipo (id_cliente, tipo_pessoa)` (ALTA-02) e `uq_locacoes_id_veic (id_locacao, veiculo_id)` (ALTO-04).
- **CHECKs simples** para domínios de valor (UF = 2 caracteres, km ≥ 0, datas ordenadas, política-cheio-cheio exige saída `8_8`).
- **CHECKs XOR** para integridade de escolha: `ck_cobrancas_xor_alvo` garante `(locacao_id IS NOT NULL) <> (reserva_id IS NOT NULL)`.
- **EXCLUDE USING gist** (extensão `btree_gist`) para não-sobreposição temporal de `tarifas_grupo` por Grupo (R09).
- **`ON DELETE RESTRICT`** em FKs históricas (evidência, contrato); **CASCADE** apenas em relações fraca-forte (itens, telefones, tarifas).

**Procedural (quando a declarativa não basta).**

- **Triggers `BEFORE`** para não-sobreposição de locações e reservas por veículo (R02, R03), validação de CNH (categoria, expiração, ativo — R01, R05), consistência Grupo↔Tipo↔Veículo em Reserva (R04), vínculo e temporalidade de fotos de vistoria (R14, R18), cobertura de condutor autorizado (R17).
- **`CONSTRAINT TRIGGER ... DEFERRABLE INITIALLY DEFERRED`** para regras que precisam avaliar-se no COMMIT (após todos os UPDATEs encadeados da transação): `trg_cliente_totalidade_*` (ALTA-02), `trg_lc_cobertura_locacoes`/`trg_lc_cobertura_locacao_condutor` (ALTA-03, cobertura temporal de condutor quando `status='CONCLUIDA'`), `trg_locacao_concluida_fotos` (N02), `trg_locacao_tem_condutor` (N03), `trg_foto_vistoria_requer_vinculo` (ALTO-03), `trg_cobranca_estorno_valida` (ALTO-02, N05, N06).

### 6.3 Trechos ilustrativos

**(a) Tabela central `locacoes` com UNIQUE composto para ALTO-04 e snapshot de tarifa:**

```sql
CREATE TABLE locacoes (
    id_locacao                  SERIAL PRIMARY KEY,
    numero_contrato             VARCHAR(30) NOT NULL UNIQUE,
    reserva_id                  INTEGER UNIQUE REFERENCES reservas (id_reserva)
                                    ON DELETE RESTRICT ON UPDATE CASCADE,   -- ALTA-04
    cliente_id                  INTEGER NOT NULL REFERENCES clientes (id_cliente),
    veiculo_id                  INTEGER NOT NULL REFERENCES veiculos (id_veiculo),
    patio_retirada_prevista_id  INTEGER NOT NULL REFERENCES patios (id_patio),
    patio_retirada_real_id      INTEGER          REFERENCES patios (id_patio),
    patio_entrega_prevista_id   INTEGER NOT NULL REFERENCES patios (id_patio),
    patio_entrega_real_id       INTEGER          REFERENCES patios (id_patio),
    data_hora_retirada_prevista TIMESTAMPTZ NOT NULL,
    data_hora_devolucao_prevista TIMESTAMPTZ NOT NULL,
    data_hora_retirada_real      TIMESTAMPTZ,
    data_hora_devolucao_real     TIMESTAMPTZ,
    valor_diaria_aplicada        NUMERIC(12,2) NOT NULL,  -- snapshot R16
    valor_km_excedente_aplicado  NUMERIC(12,4) NOT NULL,
    politica_combustivel         politica_combustivel_enum NOT NULL,
    status                       status_locacao_enum NOT NULL,
    -- … demais atributos omitidos aqui …
    CONSTRAINT ck_locacoes_datas_previstas
        CHECK (data_hora_devolucao_prevista > data_hora_retirada_prevista),
    CONSTRAINT ck_locacoes_status_coerencia  -- N04
        CHECK ( /* tabela verdade status × pátios reais × timestamps reais */ )
);
-- ALTO-04: permite FK composta a partir de fotos_vistoria_locacao
ALTER TABLE locacoes ADD CONSTRAINT uq_locacoes_id_veic UNIQUE (id_locacao, veiculo_id);
```

**(b) Trigger `CONSTRAINT TRIGGER DEFERRED` para totalidade da especialização Cliente (ALTA-02):**

```sql
CREATE OR REPLACE FUNCTION fn_cliente_totalidade() RETURNS TRIGGER AS $$
DECLARE v_tipo tipo_pessoa_enum; v_id INTEGER;
        v_cnt_pf INTEGER; v_cnt_pj INTEGER;
BEGIN
    IF TG_TABLE_NAME = 'clientes' THEN
        IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
        v_id := NEW.id_cliente; v_tipo := NEW.tipo_pessoa;
    ELSE
        v_id := COALESCE(NEW.cliente_id, OLD.cliente_id);
        SELECT tipo_pessoa INTO v_tipo FROM clientes WHERE id_cliente = v_id;
        IF v_tipo IS NULL THEN RETURN COALESCE(NEW, OLD); END IF;  -- já cascateado
    END IF;
    SELECT COUNT(*) INTO v_cnt_pf FROM clientes_pf WHERE cliente_id = v_id;
    SELECT COUNT(*) INTO v_cnt_pj FROM clientes_pj WHERE cliente_id = v_id;
    IF v_tipo = 'PF' AND v_cnt_pf <> 1 THEN
        RAISE EXCEPTION 'ALTA-02: cliente % PF deve ter 1 linha em clientes_pf (%)', v_id, v_cnt_pf;
    END IF;
    IF v_tipo = 'PJ' AND v_cnt_pj <> 1 THEN
        RAISE EXCEPTION 'ALTA-02: cliente % PJ deve ter 1 linha em clientes_pj (%)', v_id, v_cnt_pj;
    END IF;
    IF v_tipo = 'PF' AND v_cnt_pj > 0 THEN
        RAISE EXCEPTION 'ALTA-02: cliente % PF não pode estar em clientes_pj', v_id;
    END IF;
    IF v_tipo = 'PJ' AND v_cnt_pf > 0 THEN
        RAISE EXCEPTION 'ALTA-02: cliente % PJ não pode estar em clientes_pf', v_id;
    END IF;
    RETURN COALESCE(NEW, OLD);
END; $$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_cliente_totalidade_clientes
    AFTER INSERT OR UPDATE ON clientes
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION fn_cliente_totalidade();
-- (+ triggers análogos em clientes_pf e clientes_pj, incluindo DELETE)
```

### 6.4 Views gerenciais

Alinhadas aos relatórios `§12` e `§13` do enunciado:

- `vw_veiculos_disponiveis_por_patio` — 12.a.
- `vw_locacoes_em_andamento` — 12.b.
- `vw_reservas_por_grupo_patio_cidade` — 12.c (nova na v2).
- `vw_grupos_alugados_por_origem_cliente` — 12.d (nova na v2).
- `vw_movimentacao_patio` — insumo para a matriz de Markov `§13`.

### 6.5 Script completo

O DDL completo (1.587 linhas) está em `fisico/schema.sql`. Ele contém três blocos: (i) criação inicial das tabelas, triggers, views; (ii) bloco **V2 — CORREÇÕES** com `ALTER TABLE` e `DROP/CREATE TRIGGER` aplicando os 10 achados ALTA do lógico e do físico (V2.1 a V2.4); (iii) comentários explicativos. **Pendências documentais D01–D05 da revisão delta estão absorvidas em §9 deste relatório**.

---

## 7. Dicionário de dados

Fonte normativa: `dicionario/dicionario-dados.md` (783 linhas).

O dicionário cobre todas as 26 tabelas com: descrição, fonte no conceitual, tabela de colunas (tipo, nulidade, domínio/CHECK, descrição), lista de PKs/UNIQUEs/FKs/CHECKs nomeados, triggers aplicáveis, índices e observações. Ao final, há seções consolidadas:

- **Domínios enumerados** (13 ENUMs e seus valores).
- **Restrições de integridade globais** (R01–R18 + N02–N06 + ALTA-02 a ALTA-06 + ALTO-01 a ALTO-04), com indicação de implementação.
- **Resumo de constraints nomeadas** (PKs, UNIQUEs, FKs, CHECKs) e **triggers**.
- **Funções auxiliares** e **índices não-triviais**.
- **Views gerenciais** ligadas a `§12` e `§13`.
- **Alterações desta iteração (v2)** — tabela de rastreamento ALTA-01…ALTO-04 × impacto no dicionário.

O dicionário segue as convenções de nomenclatura do DDL (`pk_`, `uq_`, `fk_`, `ck_`, `ix_`, `trg_`, `fn_`).

---

## 8. Processo de revisão adversarial

O trabalho seguiu o pipeline definido em `CLAUDE.md`: cada fase é produzida por um subagente e submetida a um **revisor adversarial independente**, cuja postura é tentar **quebrar** o modelo (não endossá-lo). Apenas depois da aprovação do humano a próxima fase começa.

### 8.1 Rodadas executadas

| Fase | v1 | Revisão v1 | v2 (correções) | Revisão delta | Veredito final |
|---|---|---|---|---|---|
| Conceitual | `modelo-conceitual.md` | `revisao-conceitual.md` — 7A + 9M + 6B | Iteração aplicando A01–A07 | `revisao-conceitual-v2.md` — aprovado com ressalvas (N01–N09) | Aprovado |
| Lógico | `esquema-logico.md` v1 | `revisao-logico.md` — 6A + 9M + 6B | Iteração aplicando ALTA-01–06 | Consolidada em `revisao-v2-delta.md` | Aprovado |
| Físico | `schema.sql` + `dicionario-dados.md` v1 | `revisao-fisico.md` — 4A + 7M + 6B | Iteração aplicando ALTO-01–04 | `revisao-v2-delta.md` | Aprovado com ressalvas leves (D01–D05) |

### 8.2 Achados ALTOS por fase — antes e depois

| ID | Descrição curta | Veredito v2 |
|---|---|---|
| Conceitual A01 | Fotografia de tarifa não materializada | **RESOLVIDO** (snapshot em Locacao + R16) |
| Conceitual A02 | Finalidade de Foto ambígua | **RESOLVIDO** (domínio enumerado + R14/R18) |
| Conceitual A03 | Duplicação de condutor entre PF e PJ | **RESOLVIDO** (Condutor entidade forte, PK CPF) |
| Conceitual A04 | Pátio previsto × real não distinguidos em Locacao | **RESOLVIDO** (4 papéis) |
| Conceitual A05 | Cobrança só ligada a Locacao (no-show fora) | **RESOLVIDO** (XOR Locacao/Reserva + estorno) |
| Conceitual A06 | Combustível/política ausentes | **RESOLVIDO** (atributos em Locacao) |
| Conceitual A07 | Consistência Grupo↔Tipo↔Veiculo sem regra | **RESOLVIDO** (R04 formal, trigger na física) |
| Lógico ALTA-01 | `cor` divergia entre conceitual e lógico | **RESOLVIDO** (M03 resolvido, cor em `veiculos`) |
| Lógico ALTA-02 | Especialização PF/PJ sem integridade declarativa | **RESOLVIDO** (UNIQUE composto + FK composta + 3 triggers DEFERRED) |
| Lógico ALTA-03 | Cobertura temporal de condutor opcional | **RESOLVIDO** (obrigatória quando CONCLUIDA; trigger DEFERRED com `range_agg`) |
| Lógico ALTA-04 | `locacoes.reserva_id` com SET NULL | **RESOLVIDO** (RESTRICT) |
| Lógico ALTA-05 | `ocupacoes_vaga` com CASCADE incoerente | **RESOLVIDO** (RESTRICT) |
| Lógico ALTA-06 | Mapeamento §12 ausente | **RESOLVIDO** (§8 com 4 relatórios × views) |
| Físico ALTO-01 | CNH categoria × tipo do veículo não checada | **RESOLVIDO** (`categoria_cnh_minima` + `fn_cnh_habilita`) |
| Físico ALTO-02 | Estorno comparava valor_total=0 | **RESOLVIDO** (CONSTRAINT TRIGGER DEFERRED + guard de re-entrada) |
| Físico ALTO-03 | Foto de vistoria órfã | **RESOLVIDO** (`trg_foto_vistoria_requer_vinculo`) |
| Físico ALTO-04 | FK composta fotos_vistoria_locacao | **RESOLVIDO** (UNIQUE composto + FK composta + CHECK coerência) |

**Placar final:** 17 / 17 ALTOS resolvidos nas três fases.

### 8.3 Revisão delta

A revisão delta (`docs/revisao-v2-delta.md`) confirmou que todos os 10 ALTOS de lógico+físico foram **efetivamente resolvidos** com mecanismos tecnicamente corretos, sem regressões estruturais, e emitiu **APROVADO PARA DOCUMENTADOR** com ressalvas documentais leves (D01–D05, absorvidas na §9).

---

## 9. Pendências e ressalvas conscientes

Esta seção consolida todas as pendências não-bloqueantes registradas nas revisões. Elas NÃO invalidam a entrega; são explicitadas para honestidade acadêmica e para pautar a Parte II / iterações futuras.

### 9.1 Pendências documentais D01–D05 (revisão delta v2 — absorvidas aqui)

**[D01 — severidade média] Comportamento específico do PostgreSQL em CONSTRAINT TRIGGER DEFERRED de estorno.**
Localização: `fisico/schema.sql` linhas 1080–1086 (guard) e 1126–1129 (trigger). Em um `CONSTRAINT TRIGGER AFTER ... DEFERRABLE INITIALLY DEFERRED`, a leitura de `NEW.valor_total` ocorre no *fire-time* (no COMMIT), momento em que o valor já foi recalculado pelo trigger AFTER dos itens. Isso é **tecnicamente correto**, mas não é comportamento ANSI e não está documentado como comentário inline. **Decisão:** mantido; recomenda-se, em iteração futura, adicionar comentário no corpo da função `fn_cobranca_estorno_valida` explicitando o acoplamento à semântica PG (ou substituir por `SELECT valor_total FROM cobrancas WHERE id_cobranca = NEW.id_cobranca` para independência). **Não bloqueia a entrega.**

**[D02 — severidade baixa] `DEFAULT 'B'` em `tipos_veiculo.categoria_cnh_minima`.**
Localização: `fisico/schema.sql` linhas 1319–1320. A `ALTER TABLE ... ADD COLUMN ... NOT NULL DEFAULT 'B'` classifica silenciosamente qualquer registro pré-existente em `tipos_veiculo` como "carro de passeio". Como o script é `DROP SCHEMA` (linha 33) na primeira execução (fresh-install), o default é **inócuo**: nenhum registro pré-existe. Em ambientes de produção com dados prévios, o operador deve classificar cada tipo manualmente antes de aplicar a migração.

**[D03 — severidade baixa] Versão mínima do PostgreSQL não declarada no cabeçalho.**
O cabeçalho do `schema.sql` (linhas 37–40) declara apenas a extensão `btree_gist`. A v2 passou a usar `range_agg` e `tstzmultirange` (`fn_locacao_condutor_cobertura_total`, ALTA-03), disponíveis a partir de **PostgreSQL 14**. **Nota explícita nesta documentação e no README**: o DDL requer PostgreSQL ≥ 14.

**[D04 — severidade baixa] Assimetria intencional de `DELETE` entre triggers de totalidade PF/PJ.**
Localização: `fisico/schema.sql` linhas 1289–1292. Na tabela `clientes` o trigger é `AFTER INSERT OR UPDATE`; nas subclasses é `AFTER INSERT OR UPDATE OR DELETE`. Isso é **intencional e correto**: um DELETE na superclasse cascateia automaticamente para as subclasses (via `ON DELETE CASCADE` das FKs compostas), então não é necessário disparar o trigger de totalidade na superclasse em DELETE; já um DELETE direto na subclasse precisa ser interceptado para detectar o estado inválido. **Recomenda-se** adicionar comentário inline explicando a assimetria.

**[D05 — severidade baixa] Cabeçalho do `schema.sql` cita "lógico v1".**
Localização: `fisico/schema.sql` linha 15. O comentário de entrada ainda referencia `logico/esquema-logico.md (v1)` enquanto a v2 já foi aplicada (bloco V2 presente no próprio arquivo). **Pendência puramente documental**; não afeta execução. Recomenda-se corrigir para `(v2)` em futura limpeza.

### 9.2 Pendências MÉDIAS e BAIXAS do conceitual (§7.2 do modelo conceitual)

Aceitas como limitações conscientes:

- **[M01]** Cliente estrangeiro sem CPF/CNPJ — fora de escopo da Parte I.
- **[M02]** Histórico de fila de espera — mutável; CDC para o DW na Parte II.
- **[M03]** Cor em TipoVeiculo — **resolvido** na v2 (ALTA-01: movido para `veiculos`).
- **[M04]** Sobreposição temporal de Locacao — formalizado como R02 (trigger).
- **[M05]** Ocupação de Vaga única — R06 (UNIQUE duplo).
- **[M06]** Origem histórica de Veiculo após venda — atributo estático; snapshot `origemNoMomento` em Locacao é evolução futura.
- **[M07]** Meios de pagamento e log de transições de Cobranca — integração financeira externa, fora de escopo.
- **[M08]** CNH vence durante locação longa — `cnh_validada_em` e `cnh_validade_na_retirada` capturados em `locacoes`; validação formal adiada para a lógica de negócio.
- **[M09]** Sobreposição de vigências de TarifaGrupo — R09 (EXCLUDE).
- **[B01]** `idade` derivada em ClientePF — não materializada; calculada na consulta.
- **[B02]** `valor_total` derivado em Cobranca — trigger.
- **[B03]** Domínios enumerados — todos declarados.
- **[B04]** Acessório no TipoVeiculo (não no Veiculo específico) — característica de fábrica.
- **[B05]** Unicidade de `numero_contrato` — R13.
- **[B06]** Divergências Mermaid × texto — §5 do conceitual declara o texto como normativo.

### 9.3 Pendências MÉDIAS e BAIXAS do lógico (revisao-logico.md)

- **[MED-01]** R04 sem os 3 casos explícitos — trigger foi ampliada para cobrir (Grupo), (Grupo+Tipo), (Grupo+Tipo+Veículo) na iteração v2.
- **[MED-02]** `valor_diaria_aplicada` sem coluna-referência à `tarifas_grupo` de origem — aceito; auditoria via timestamp da retirada + `tarifas_grupo`.
- **[MED-03]** `fotos_vistoria_locacao` aceita `finalidade=PROPAGANDA` via trigger (não FK composta com finalidade) — trigger atende.
- **[MED-04]** `cobrancas` sem discriminador `tipo_alvo` — CHECK XOR atende; evolução futura opcional.
- **[MED-05]** PK composta em `locacao_condutor` inclui `data_inicio_periodo` — correção exige DELETE+INSERT; aceito.
- **[MED-06]** Índices faltantes — alguns incluídos na v2 (`ix_reservas_grupo_estado`, `ix_locacoes_veiculo_status`); outros diferidos.
- **[MED-07]** Participação total Veiculo↔Prontuario não enforçada — trigger `AFTER INSERT veiculos` é evolução futura.
- **[MED-08]** Matriz de transições `reservas.estado` / `locacoes.status` ausente — regras textuais.
- **[MED-09]** `clientes_pj_autoriza_condutor` PK sem histórico de revogação — mantido; atributo `ativo` indica estado atual.
- **[BAI-01]** a **[BAI-06]**: empresa_operadora como texto livre; canal sem enum; UNIQUE natural opcional em `tipos_veiculo`; km_atual derivado; `tipo_pessoa` em `clientes` (v2 resolve via CHECK); normatividade do lógico vs. conceitual. Aceitos.

### 9.4 Pendências MÉDIAS e BAIXAS do físico (revisao-fisico.md)

- **[MED-01]** R04 só em Reserva — estendido na v2 para considerar walk-in (Locacao sem `reserva_id`).
- **[MED-02]** R16 não materializada como trigger de validação contra `tarifas_grupo` vigente — aceito; operador é responsável.
- **[MED-03]** N02 não detecta DELETE tardio em `fotos_vistoria_locacao` — trigger DEFERRABLE coobre o caso canônico.
- **[MED-04]** Vaga em pátio PARCEIRO não barrada por CHECK direto — regra textual; pátios parceiros não têm operação de vagas ativa.
- **[MED-05]** R17 usa `CURRENT_DATE` em vez de `locacoes.data_hora_retirada_real` — aceito; documentado.
- **[MED-06]** Recursão T1 × T10 — resolvida com guard de re-entrada em ALTO-02.
- **[MED-07]** Uso pesado de extensões PG sem tabela de mapeamento ANSI — **declarado na introdução do script**.
- **[BAI-01]** a **[BAI-06]**: `data_nascimento` duplicada entre `clientes_pf` e `condutores` (CHECK de coerência via `ck_clientes_pf_cpf_condutor_igual`); CHECK em `veiculos.data_aquisicao`; `locacao_condutor` sem CHECK de janela; ENUM `nivel_combustivel` com underlines; falta de views 12.c/12.d (resolvido na v2); `clientes_telefones` sem índice em `telefone`. Todos aceitos ou resolvidos na v2.

### 9.5 Regras textuais sem enforcement automatizado (do conceitual v2)

- **[N01]** Extensão de locação que cruze virada de vigência de tarifa — **regra de negócio textual**: o operador abre nova Locacao encadeada via `reserva_id`, preservando o snapshot de cada período.
- **[N07]** Parâmetros de multa de combustível (R$/litro, capacidade do tanque) — cálculo **manual**, fora do modelo.
- **[N08]** Fotos vinculadas semanticamente à Locacao mas fracas de Veiculo — mitigado por `ON DELETE RESTRICT` em `veiculos` e baixa lógica (`situacao='BAIXADO'`).
- **[N09]** Ambiguidade ClientePF-que-é-Condutor-de-PJ — **documental**; consulta via `condutores.cpf` resolve.

---

## 10. Considerações para a Parte II

A Parte II modelará o **Data Warehouse integrado** das seis empresas, usando a metodologia dimensional de **Kimball & Ross** (*The Data Warehouse Toolkit*, 3rd ed.). A Parte I entrega aqui deixa os seguintes insumos prontos:

- **Fato "Locação"** — grão: uma linha por Locacao encerrada. Medidas aditivas: `diarias_realizadas`, `km_rodados` (= `km_chegada − km_saida`), `valor_total_cobrancas`. Dimensões: Cliente (com `cidade_origem` como atributo), Veículo (→ TipoVeiculo → Grupo), Pátio-Retirada-Real, Pátio-Entrega-Real, Data-Retirada, Data-Devolução, Condutor-Principal.
- **Fato "Reserva"** — grão: uma linha por Reserva. Alimenta 12.c.
- **Fato "Ocupação de Pátio"** (snapshot diário) — alimenta 12.a e a matriz de Markov.
- **Fato "Cobrança"** — grão: uma linha por Cobranca (já inclui estornos via `cobranca_estornada_id`).
- **Dimensões conformadas** entre as seis empresas: Data, Pátio (as seis unidades), Grupo.

Os **snapshots deliberados do OLTP** (tarifa aplicada em `locacoes`, cor em `veiculos`, valor_total derivado em `cobrancas`) foram projetados para **facilitar a carga incremental do DW** via CDC (Change Data Capture), evitando reconstrução histórica frágil. A rastreabilidade OLTP→DW fica explícita.

---

## 11. Referências bibliográficas

### Primárias

- **ELMASRI, R.; NAVATHE, S. B.** *Fundamentals of Database Systems*. 7ª edição. Pearson, 2016.
  - Capítulo 3 — Data Modeling Using the Entity-Relationship Model.
  - Capítulo 4 — The Enhanced Entity-Relationship (EER) Model.
  - Capítulos 6 e 7 — SQL básico e avançado.
  - Capítulo 9 — Relational Database Design by ER- and EER-to-Relational Mapping.
  - Capítulo 10 — Practical Database Design Methodology.
  - Capítulo 14 — Basics of Functional Dependencies and Normalization for Relational Databases.
- **SILBERSCHATZ, A.; KORTH, H. F.; SUDARSHAN, S.** *Database System Concepts*. 7ª edição. McGraw-Hill, 2020. Capítulos relevantes: 6 (Database Design Using the E-R Model), 7 (Relational Database Design), 15 (Query Processing — referência para as views).

### Para a Parte II (mencionadas para continuidade)

- **KIMBALL, R.; ROSS, M.** *The Data Warehouse Toolkit: The Definitive Guide to Dimensional Modeling*. 3ª edição. Wiley, 2013.

### Documentação de ferramenta

- **PostgreSQL Documentation** — versão 14+. Tópicos consultados: `CREATE TRIGGER` (incluindo `CONSTRAINT TRIGGER DEFERRABLE`), `EXCLUDE USING gist`, `CREATE TYPE AS ENUM`, `range_agg` / `tstzmultirange`, extensão `btree_gist`, `GENERATED ALWAYS AS ... STORED`.

### Referências armazenadas no repositório

Os arquivos em `docs/referencias/` documentam os pontos específicos dos livros de E&N usados como apoio:

- `01-elmasri-cap03-modelo-er.md`
- `02-elmasri-cap04-eer.md`
- `03-elmasri-cap09-mapeamento.md`
- `04-elmasri-cap06-07-sql.md`
- `05-elmasri-cap14-normalizacao.md`
- `06-elmasri-cap10-metodologia.md`
- `07-elmasri-cap05-relacional.md`
- `_INDEX.md`

---

## 12. Anexos — lista de artefatos entregues

Todos os arquivos relativos à raiz do repositório:

| Pasta / arquivo | Descrição |
|---|---|
| `README.md` | Visão geral do repositório, grupo, como reproduzir |
| `docs/grupo.md` | Identificação do grupo (nomes + DREs) |
| `docs/enunciado.md` | Enunciado original da avaliação |
| `docs/relatorio-final.md` | **Este documento** |
| `docs/relatorio-final.pdf` | Versão PDF deste documento |
| `docs/folha-de-rosto.md` | Folha de rosto genérica para integrantes que não postam o PDF principal |
| `conceitual/modelo-conceitual.md` | Modelo conceitual MER/EER (v2) |
| `logico/esquema-logico.md` | Esquema lógico relacional (v2) |
| `fisico/schema.sql` | DDL PostgreSQL completo (v2) |
| `dicionario/dicionario-dados.md` | Dicionário de dados (v2) |
| `docs/revisao-conceitual.md` | Revisão adversarial do conceitual v1 (7A + 9M + 6B) |
| `docs/revisao-conceitual-v2.md` | Revisão do conceitual v2 |
| `docs/revisao-logico.md` | Revisão adversarial do lógico (6A + 9M + 6B) |
| `docs/revisao-fisico.md` | Revisão adversarial do físico (4A + 7M + 6B) |
| `docs/revisao-v2-delta.md` | Revisão delta v2 (aprovado com D01–D05) |
| `docs/referencias/*.md` | Extratos de Elmasri & Navathe consultados |

O DDL completo e o dicionário de dados completo **não são colados neste relatório** por extensão (1.587 linhas de SQL e 783 linhas de dicionário); o arquivo `.md` deste relatório funciona como índice normativo, e os artefatos canônicos são os fontes acima.

---

*Fim do Relatório Final — Parte I.*
