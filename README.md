<!--
Avaliação 01 — Modelagem de DW — Parte I
Grupo:
  - Gustavo Oliveira Pessanha da Silva (DRE 122051824)
  - André Vinícius Lobo Giron (DRE 122050404)
Arquivo: README.md
Data: 2026-04-18
-->

# Locadora de Veículos — Avaliação 01 Parte I (Modelagem OLTP)

Repositório da **Parte I** da Avaliação 01 da disciplina de **Modelagem de Data Warehouse**. O escopo é o projeto do banco de dados **transacional (OLTP)** de UMA das seis locadoras associadas que compartilham pátios no Rio de Janeiro. O Data Warehouse integrado (Parte II) não faz parte desta entrega.

## Grupo

| Nome completo | DRE |
|---|---|
| Gustavo Oliveira Pessanha da Silva | 122051824 |
| André Vinícius Lobo Giron | 122050404 |

## Descrição do projeto

Projeto de banco de dados relacional para o sistema transacional de uma locadora. Cobre os cinco conceitos centrais do universo de discurso — **cliente, veículo, pátio, reserva, locação** — mais **cobrança**, **prontuário de veículo**, **fotos de vistoria** e **controle de vagas**. A modelagem passa por três fases (conceitual MER/EER, lógico relacional, físico DDL PostgreSQL), cada uma revisada adversarialmente antes de avançar. O banco é ANSI SQL:1999+ compatível (com extensões PostgreSQL documentadas) e suporta os quatro relatórios gerenciais `§12` do enunciado e a matriz de Markov `§13`.

## Estrutura do repositório

```
locadora-dw-parte1/
├── README.md                          <- este arquivo
├── CLAUDE.md                          <- política do pipeline de modelagem
│
├── conceitual/
│   └── modelo-conceitual.md           <- MER/EER (v2), notação E&N 7ª ed.
│
├── logico/
│   └── esquema-logico.md              <- esquema relacional (v2), 7 passos de E&N cap.9
│
├── fisico/
│   └── schema.sql                     <- DDL PostgreSQL (v2), 1587 linhas
│
├── dicionario/
│   └── dicionario-dados.md            <- dicionário das 26 tabelas (v2)
│
└── docs/
    ├── grupo.md                       <- identificação dos integrantes
    ├── enunciado.md                   <- enunciado original
    ├── relatorio-final.md             <- relatório consolidado (Markdown)
    ├── relatorio-final.pdf            <- relatório consolidado (PDF)
    ├── folha-de-rosto.md              <- folha de rosto para integrantes
    ├── revisao-conceitual.md          <- revisão adversarial conceitual v1
    ├── revisao-conceitual-v2.md       <- revisão da v2 do conceitual
    ├── revisao-logico.md              <- revisão adversarial lógico
    ├── revisao-fisico.md              <- revisão adversarial físico
    ├── revisao-v2-delta.md            <- revisão delta v2 (APROVADO)
    └── referencias/                   <- extratos de E&N usados
```

## Ordem recomendada de leitura

1. `docs/enunciado.md` — contexto.
2. `docs/relatorio-final.pdf` (ou `.md`) — visão consolidada.
3. `conceitual/modelo-conceitual.md` — entidades, relacionamentos, decisões.
4. `logico/esquema-logico.md` — mapeamento ER→Relacional, normalização.
5. `fisico/schema.sql` — DDL completo.
6. `dicionario/dicionario-dados.md` — referência por tabela.
7. Revisões em `docs/revisao-*.md` para entender o raciocínio adversarial.

## Como executar o DDL

### Requisitos

- **PostgreSQL ≥ 14** (necessário para `range_agg`, `tstzmultirange` e `CONSTRAINT TRIGGER ... UPDATE OF`).
- Extensão **`btree_gist`** (para `EXCLUDE USING gist` em `tarifas_grupo` — não-sobreposição de vigências).
- Usuário com permissão para criar schema, extensões, tipos ENUM, tabelas, funções e triggers.

### Passo a passo (local, com `psql`)

```bash
# 1. crie o banco (uma única vez)
createdb locadora_parte1

# 2. execute o DDL
psql -d locadora_parte1 -f fisico/schema.sql
```

O script inicia com `DROP SCHEMA IF EXISTS locadora CASCADE` seguido de `CREATE SCHEMA locadora`, então é **idempotente** em ambientes dedicados (**atenção:** apaga o schema `locadora` pré-existente).

### Passo a passo (Docker)

```bash
docker run -d --name pg-locadora \
  -e POSTGRES_PASSWORD=postgres \
  -p 5432:5432 \
  postgres:16

# aguardar alguns segundos para o Postgres subir
docker exec -i pg-locadora psql -U postgres -c "CREATE DATABASE locadora_parte1;"
docker exec -i pg-locadora psql -U postgres -d locadora_parte1 < fisico/schema.sql
```

### Verificação pós-instalação

```sql
SET search_path TO locadora, public;
SELECT COUNT(*) FROM information_schema.tables
    WHERE table_schema = 'locadora';   -- deve retornar 26
SELECT typname FROM pg_type
    WHERE typnamespace = 'locadora'::regnamespace
      AND typtype = 'e';               -- deve listar 13 ENUMs
SELECT viewname FROM pg_views
    WHERE schemaname = 'locadora';     -- deve listar 5 views
```

## Status de entrega

- ✅ **Parte I — OLTP** — **completa**, aprovada via pipeline de revisão adversarial (17 ALTOS corrigidos em iteração v2, aprovada na revisão delta com ressalvas documentais absorvidas).
- ⏳ **Parte II — Data Warehouse dimensional (Kimball)** — **planejada**, duas semanas após a entrega da Parte I.

## Documentos principais

- [Relatório final (PDF)](docs/relatorio-final.pdf)
- [Relatório final (Markdown)](docs/relatorio-final.md)
- [Modelo conceitual](conceitual/modelo-conceitual.md)
- [Esquema lógico](logico/esquema-logico.md)
- [Script DDL](fisico/schema.sql)
- [Dicionário de dados](dicionario/dicionario-dados.md)
