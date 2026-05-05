# Tutorial — Executar `fisico/schema.sql` localmente

> **Grupo**
> - Gustavo Oliveira Pessanha da Silva — DRE 122051824
> - André Vinícius Lobo Giron — DRE 122050404
>
> Referência do grupo: [`docs/grupo.md`](../docs/grupo.md)

Este tutorial mostra como rodar o script DDL `fisico/schema.sql` em um PostgreSQL **efêmero via Docker**, validar a criação dos objetos e derrubar o ambiente ao final. A abordagem isola o teste do PostgreSQL do sistema e é 100% descartável.

---

## 1. Pré-requisitos

| Requisito | Verificação |
|---|---|
| Docker instalado e rodando | `docker --version` |
| Porta `5433` livre no host | `ss -ltn 'sport = :5433'` (nada listado = livre) |
| Arquivo `fisico/schema.sql` presente | `ls fisico/schema.sql` |

> Se preferir **Podman**, basta trocar `docker` por `podman` em todos os comandos. A sintaxe é compatível.

---

## 2. Subir um PostgreSQL efêmero

```bash
docker run --rm -d \
  --name pg-locadora \
  -e POSTGRES_PASSWORD=locadora \
  -e POSTGRES_DB=locadora \
  -p 5433:5432 \
  postgres:16
```

**O que cada flag faz:**

- `--rm` — remove o container automaticamente ao parar.
- `-d` — executa em background (detached).
- `--name pg-locadora` — nome fixo para referenciar o container.
- `-e POSTGRES_PASSWORD=locadora` — senha do superusuário `postgres`.
- `-e POSTGRES_DB=locadora` — cria o banco `locadora` no start.
- `-p 5433:5432` — mapeia porta do host → container (evita conflito com Postgres local na 5432).
- `postgres:16` — imagem oficial, versão estável.

### Aguardar o banco ficar pronto

```bash
for i in {1..20}; do
  docker exec pg-locadora pg_isready -U postgres -d locadora >/dev/null 2>&1 && echo "ready" && break
  sleep 1
done
```

Saída esperada: `ready` (geralmente em 3–5s).

---

## 3. Executar o script DDL

Na raiz do repositório:

```bash
docker exec -i pg-locadora \
  psql -U postgres -d locadora -v ON_ERROR_STOP=1 \
  < fisico/schema.sql \
  2>&1 | tee /tmp/schema-run.log
```

- `-i` — redireciona o `schema.sql` para o `stdin` do `psql` dentro do container.
- `-v ON_ERROR_STOP=1` — aborta no **primeiro erro** (comportamento desejado para validação).
- `tee /tmp/schema-run.log` — salva a saída completa para inspeção posterior.

### Saída esperada (final do log)

```text
CREATE SCHEMA
CREATE EXTENSION
CREATE TYPE
...
CREATE TABLE
...
CREATE FUNCTION
CREATE TRIGGER
...
CREATE VIEW
...
```

O único `NOTICE` aceitável na primeira execução é:

```text
NOTICE:  schema "locadora" does not exist, skipping
```

Ele vem do `DROP SCHEMA IF EXISTS locadora CASCADE` no topo do script, e desaparece em execuções subsequentes.

---

## 4. Validar os objetos criados

### 4.1 Contagem rápida pelo log

```bash
for tipo in TABLE INDEX VIEW FUNCTION TRIGGER TYPE; do
  n=$(grep -cE "^CREATE ${tipo}" /tmp/schema-run.log)
  printf "CREATE %-10s %d\n" "$tipo" "$n"
done
```

**Esperado** (versão atual do schema):

| Objeto | Quantidade |
|---|---|
| Tabelas | 26 |
| Índices | 18 |
| Views | 5 |
| Funções | 15 |
| Triggers | 16 |
| Tipos (ENUM) | 13 |

### 4.2 Listar tabelas dentro do psql

```bash
docker exec -it pg-locadora psql -U postgres -d locadora -c "\dt locadora.*"
```

### 4.3 Outros metacomandos úteis

```bash
# Views
docker exec -it pg-locadora psql -U postgres -d locadora -c "\dv locadora.*"

# Funções
docker exec -it pg-locadora psql -U postgres -d locadora -c "\df locadora.*"

# Tipos (ENUMs)
docker exec -it pg-locadora psql -U postgres -d locadora -c "\dT locadora.*"

# Triggers de uma tabela específica
docker exec -it pg-locadora psql -U postgres -d locadora -c "\d locadora.locacoes"
```

### 4.4 Sessão psql interativa

```bash
docker exec -it pg-locadora psql -U postgres -d locadora
```

Dentro do prompt `locadora=#` o `search_path` já está configurado para `locadora, public` (ver linha 35 do `schema.sql`), então você pode consultar tabelas sem o prefixo:

```sql
SELECT COUNT(*) FROM clientes;
\q   -- sai
```

---

## 5. Conectar a partir do host (opcional)

Se quiser usar seu cliente SQL local (DBeaver, DataGrip, `psql` do host):

| Parâmetro | Valor |
|---|---|
| Host | `localhost` |
| Porta | `5433` |
| Banco | `locadora` |
| Usuário | `postgres` |
| Senha | `locadora` |
| Schema | `locadora` |

Exemplo com `psql` do host:

```bash
PGPASSWORD=locadora psql -h localhost -p 5433 -U postgres -d locadora
```

---

## 6. Re-executar o script (ciclo de desenvolvimento)

O `schema.sql` é **idempotente por design**: começa com `DROP SCHEMA IF EXISTS locadora CASCADE`. Basta rodar de novo o comando da seção 3 após editar o arquivo.

Se preferir recriar o container do zero (estado 100% limpo):

```bash
docker stop pg-locadora          # remove (--rm cuida disso)
# e repita as seções 2 e 3
```

---

## 7. Derrubar o ambiente

```bash
docker stop pg-locadora
```

Como o container foi criado com `--rm`, ele é removido automaticamente. Nenhum dado persiste — exatamente o desejado para um teste de DDL.

Para confirmar que nada ficou:

```bash
docker ps -a --filter name=pg-locadora
```

Saída esperada: apenas o cabeçalho, sem linhas.

---

## 8. Troubleshooting

| Sintoma | Causa provável | Solução |
|---|---|---|
| `Error response from daemon: ... port is already allocated` | Porta 5433 em uso | Trocar para `-p 5434:5432` e ajustar o host nos comandos |
| `psql: error: connection to server ... failed` | Banco ainda não ficou pronto | Rodar o loop `pg_isready` da seção 2 |
| `ERROR: extension "btree_gist" is not available` | Imagem customizada sem a extensão | Usar `postgres:16` oficial (a extensão vem por padrão) |
| `permission denied while trying to connect to the Docker daemon` | Usuário fora do grupo `docker` | `sudo usermod -aG docker $USER` + relogar, **ou** usar `sudo docker ...` |
| Script para em `CREATE EXTENSION btree_gist` | Postgres < 9.6 ou imagem alpine mínima | Usar `postgres:16` (não `postgres:16-alpine3.x` customizado) |

---

## 9. Alternativa — PostgreSQL do sistema (Fedora)

Se não quiser usar Docker:

```bash
sudo /usr/bin/postgresql-setup --initdb
sudo systemctl enable --now postgresql
sudo -u postgres createdb locadora
sudo -u postgres psql -d locadora -f fisico/schema.sql
```

Desvantagens: altera estado do sistema, mistura com outros projetos, não é descartável. Por isso **Docker é o caminho recomendado para validação**.

---

## Referências

- Artefato-alvo: [`fisico/schema.sql`](./schema.sql)
- Modelo lógico: [`logico/esquema-logico.md`](../logico/esquema-logico.md)
- Dicionário de dados: [`dicionario/dicionario-dados.md`](../dicionario/dicionario-dados.md)
- Revisão física: [`docs/revisao-fisico.md`](../docs/revisao-fisico.md)