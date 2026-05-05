<!--
Avaliação 01 — Modelagem de DW — Parte I
Grupo:
  - Gustavo Oliveira Pessanha da Silva (DRE 122051824)
  - André Vinícius Lobo Giron (DRE 122050404)
-->

# Locadora de Veículos — Avaliação 01 Parte I (Modelagem OLTP)

Repositório da **Parte I** da Avaliação 01 da disciplina de **Modelagem de Data Warehouse**. Escopo: projeto do banco de dados **transacional (OLTP)** de UMA das seis locadoras associadas que compartilham pátios.

## Grupo

| Nome completo | DRE |
|---|---|
| Gustavo Oliveira Pessanha da Silva | 122051824 |
| André Vinícius Lobo Giron | 122050404 |

## Descrição

Banco de dados relacional para uma locadora de veículos. Cobre os cinco conceitos centrais do enunciado — **cliente, veículo, pátio, reserva, locação** — mais **grupo** (categoria/tarifa) e **cobrança**.

A modelagem tem três fases: conceitual (MER/EER), lógica (mapeamento ER→Relacional) e física (DDL). O DDL é compatível com **ANSI SQL:1999+** (testado em PostgreSQL).

## Estrutura do repositório

```
locadora-dw-parte1/
├── README.md                       <- este arquivo
├── conceitual/
│   └── modelo-conceitual.md        <- MER/EER (11 entidades)
├── logico/
│   └── esquema-logico.md           <- esquema relacional (11 tabelas)
├── fisico/
│   └── schema.sql                  <- DDL PostgreSQL
├── dicionario/
│   └── dicionario-dados.md         <- dicionário das tabelas
├── docs/
│   ├── grupo.md
│   ├── enunciado.md
│   ├── relatorio-final.md
│   ├── relatorio-final.pdf
│   └── folha-de-rosto.md
└── arquivo/                        <- versões anteriores arquivadas
```

## Ordem de leitura

1. `docs/enunciado.md` — contexto.
2. `docs/relatorio-final.pdf` (ou `.md`) — relatório consolidado.
3. `conceitual/modelo-conceitual.md` — entidades, relacionamentos, decisões.
4. `logico/esquema-logico.md` — mapeamento ER→Relacional, normalização.
5. `fisico/schema.sql` — DDL completo.
6. `dicionario/dicionario-dados.md` — referência por tabela.

## Como executar o DDL

```bash
createdb locadora_parte1
psql -d locadora_parte1 -f fisico/schema.sql
```

Ou via Docker:

```bash
docker run -d --name pg-locadora -e POSTGRES_PASSWORD=postgres -p 5432:5432 postgres:16
docker exec -i pg-locadora psql -U postgres -c "CREATE DATABASE locadora_parte1;"
docker exec -i pg-locadora psql -U postgres -d locadora_parte1 < fisico/schema.sql
```

## Documentos principais

- [Relatório final (PDF)](docs/relatorio-final.pdf)
- [Relatório final (Markdown)](docs/relatorio-final.md)
- [Modelo conceitual](conceitual/modelo-conceitual.md)
- [Esquema lógico](logico/esquema-logico.md)
- [Script DDL](fisico/schema.sql)
- [Dicionário de dados](dicionario/dicionario-dados.md)
