# Elmasri & Navathe — Cap 6 e 7: SQL (DDL, Constraints, Views, Triggers)

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulos 6 e 7.

**Relevante para o agente:** `projetista-relacional`

**Tempo estimado de leitura:** ~75min (Cap 6: ~40min, Cap 7: ~35min)

---

## 1. Conceitos-chave

SQL é o padrão de facto para bancos relacionais. Dividido em quatro subconjuntos:

- **DDL (Data Definition Language):** define estrutura — `CREATE`, `ALTER`, `DROP`.
- **DML (Data Manipulation Language):** manipula dados — `INSERT`, `UPDATE`, `DELETE`, `SELECT`.
- **DCL (Data Control Language):** permissões — `GRANT`, `REVOKE`.
- **TCL (Transaction Control):** controle de transação — `COMMIT`, `ROLLBACK`, `SAVEPOINT`.

Para a Parte I do trabalho, o foco é DDL com restrições, mais views e triggers.

### Conceitos de DDL

- **Schema:** agrupamento lógico de objetos (tabelas, views, etc.). `CREATE SCHEMA locadora`.
- **Catálogo:** agrupamento de schemas. Na prática, coincide com "banco de dados" em muitos SGBDs.
- **Domínio (`DOMAIN`):** tipo nomeado definido pelo usuário. Ex.: `CREATE DOMAIN email_type AS VARCHAR(120) CHECK (VALUE LIKE '%_@_%._%')`. Nem todo SGBD suporta plenamente — PostgreSQL sim, MySQL não.
- **Tipos básicos ANSI:**
  - Numéricos: `INTEGER`, `SMALLINT`, `BIGINT`, `NUMERIC(p,s)`, `DECIMAL(p,s)`, `REAL`, `DOUBLE PRECISION`.
  - Strings: `CHAR(n)` (fixo, padding), `VARCHAR(n)` (variável, até n), `TEXT` (extensão Postgres, não ANSI).
  - Data/hora: `DATE`, `TIME`, `TIMESTAMP`, `INTERVAL`.
  - Lógico: `BOOLEAN`.
  - Grandes: `BLOB`, `CLOB`.

### Restrições de integridade declarativas

- **`NOT NULL`:** coluna é obrigatória.
- **`DEFAULT valor`:** valor padrão se não especificado no INSERT.
- **`PRIMARY KEY (cols)`:** chave primária. Implícito `NOT NULL` e `UNIQUE`. Uma por tabela.
- **`UNIQUE (cols)`:** chave candidata. Pode haver várias. Aceita NULL em SGBDs que seguem o padrão (cuidado: NULLs não são iguais a si mesmos, então múltiplas tuplas com NULL na coluna UNIQUE são permitidas).
- **`FOREIGN KEY (cols) REFERENCES Outra(cols)`:** chave estrangeira.
  - **`ON DELETE`** e **`ON UPDATE`** aceitam: `CASCADE`, `SET NULL`, `SET DEFAULT`, `RESTRICT`, `NO ACTION`.
- **`CHECK (condição)`:** predicado booleano que cada tupla deve satisfazer. Pode referenciar apenas colunas da própria tabela (em padrão ANSI).
- **`ASSERTION`:** predicado que atravessa tabelas. Parte do ANSI SQL mas raramente implementado (PostgreSQL não tem). Alternativa prática: triggers.

### Nomear constraints

Sempre nomear. Facilita manutenção e mensagens de erro legíveis:

```sql
CONSTRAINT pk_cliente PRIMARY KEY (id),
CONSTRAINT fk_cliente_endereco FOREIGN KEY (id_endereco) REFERENCES endereco(id),
CONSTRAINT uq_cliente_cpf UNIQUE (cpf),
CONSTRAINT ck_cliente_tipo CHECK (tipo_cliente IN ('PF','PJ'))
```

### Views

- **View:** tabela virtual derivada de uma consulta. `CREATE VIEW v_veiculos_disponiveis AS SELECT ...`.
- **Updatable view:** em certos casos (projeção de uma única tabela, sem agregação) pode receber `INSERT`/`UPDATE`/`DELETE` que se propagam à tabela base. Maioria dos casos é read-only.
- **Materialized view:** resultado armazenado, atualizado sob demanda ou por evento. Não é ANSI padrão; PostgreSQL tem.

### Triggers e procedures

- **Trigger:** bloco de código que dispara automaticamente antes ou depois de um evento (`INSERT`, `UPDATE`, `DELETE`) em uma tabela.
- **Granularidade:** por linha (`FOR EACH ROW`) ou por statement (`FOR EACH STATEMENT`).
- **Tempo:** `BEFORE`, `AFTER`, `INSTEAD OF` (para views).
- **Uso válido:** quando a regra não cabe em constraint declarativa. Ex.: "não permitir locação se CNH do condutor estiver vencida" atravessa tabelas.
- **Uso abusivo:** tentar substituir todas as constraints por triggers. Triggers são mais caros e mais opacos.

### Propagação de restrições

Quando você deleta um pai de uma FK, o SGBD decide conforme o `ON DELETE`:

- **`RESTRICT` / `NO ACTION`:** recusa a operação se houver filhos. `RESTRICT` checa imediatamente; `NO ACTION` checa no final da instrução (para constraints diferidos).
- **`CASCADE`:** deleta os filhos junto. **Perigoso para dados históricos** — apagar um cliente não deveria apagar locações passadas dele.
- **`SET NULL`:** coluna FK do filho vai a NULL. Só funciona se a FK aceita NULL.
- **`SET DEFAULT`:** vai para o DEFAULT declarado.

## 2. Sintaxe essencial (PostgreSQL-compatível com ANSI SQL:1999+)

### CREATE TABLE completo

```sql
CREATE TABLE cliente (
    id              INTEGER GENERATED ALWAYS AS IDENTITY,
    tipo_cliente    CHAR(2) NOT NULL,
    email           VARCHAR(120) NOT NULL,
    data_cadastro   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status          VARCHAR(20) NOT NULL DEFAULT 'ATIVO',
    CONSTRAINT pk_cliente PRIMARY KEY (id),
    CONSTRAINT uq_cliente_email UNIQUE (email),
    CONSTRAINT ck_cliente_tipo CHECK (tipo_cliente IN ('PF','PJ')),
    CONSTRAINT ck_cliente_status CHECK (status IN ('ATIVO','INATIVO','BLOQUEADO'))
);

COMMENT ON TABLE cliente IS 'Supertipo de clientes da locadora (PF e PJ)';
COMMENT ON COLUMN cliente.tipo_cliente IS 'Discriminador: PF=Pessoa Fisica, PJ=Pessoa Juridica';
```

### FK com ação referencial

```sql
CREATE TABLE locacao (
    id              INTEGER GENERATED ALWAYS AS IDENTITY,
    id_cliente      INTEGER NOT NULL,
    id_veiculo      INTEGER NOT NULL,
    data_retirada   TIMESTAMP NOT NULL,
    data_devolucao_prevista TIMESTAMP NOT NULL,
    CONSTRAINT pk_locacao PRIMARY KEY (id),
    CONSTRAINT fk_locacao_cliente FOREIGN KEY (id_cliente)
        REFERENCES cliente(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacao_veiculo FOREIGN KEY (id_veiculo)
        REFERENCES veiculo(id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_locacao_datas CHECK (data_devolucao_prevista > data_retirada)
);
```

### Índice

```sql
CREATE INDEX idx_locacao_cliente ON locacao(id_cliente);
CREATE INDEX idx_locacao_datas ON locacao(data_retirada, data_devolucao_prevista);
```

### View

```sql
CREATE VIEW v_veiculos_disponiveis AS
SELECT v.id, v.placa, v.modelo, p.nome AS patio
FROM veiculo v
JOIN patio p ON v.id_patio_atual = p.id
WHERE v.status = 'DISPONIVEL'
  AND NOT EXISTS (
      SELECT 1 FROM locacao l
      WHERE l.id_veiculo = v.id AND l.status = 'ATIVA'
  );
```

### Trigger (PostgreSQL PL/pgSQL)

```sql
CREATE OR REPLACE FUNCTION impede_locacao_cnh_vencida()
RETURNS TRIGGER AS $$
BEGIN
    IF (SELECT validade_cnh FROM condutor WHERE id = NEW.id_condutor) < CURRENT_DATE THEN
        RAISE EXCEPTION 'CNH do condutor esta vencida';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tg_locacao_cnh
    BEFORE INSERT OR UPDATE ON locacao
    FOR EACH ROW
    EXECUTE FUNCTION impede_locacao_cnh_vencida();
```

## 3. Regras de decisão

**Tipo de dado para chaves:**

- PKs surrogadas: `INTEGER GENERATED ALWAYS AS IDENTITY` (ANSI SQL:2003+, preferido) ou `SERIAL` (extensão PostgreSQL).
- PKs naturais: use tipo real da chave (`CHAR(11)` para CPF, `CHAR(14)` para CNPJ, `VARCHAR(8)` para placa brasileira).
- Em dúvida, surrogate + UNIQUE na natural. Dá flexibilidade sem perder integridade.

**`CHAR` vs. `VARCHAR`:**

- `CHAR(n)` para tamanho fixo garantido (CPF, CNPJ, placa). Padding com espaços à direita.
- `VARCHAR(n)` para variável (nomes, emails, endereços).
- Evite `VARCHAR` sem limite — poucos casos justificam. Sem limite explícito, sujeito a abuso.
- `TEXT` do PostgreSQL é ilimitado; evite se for portar para outro SGBD.

**Dinheiro:** SEMPRE `NUMERIC(p,s)` ou `DECIMAL(p,s)`. Ex.: `NUMERIC(10,2)` para valores em reais até R$ 99.999.999,99. **Nunca** `FLOAT` ou `REAL` para dinheiro — problemas de arredondamento binário são inaceitáveis em transações financeiras.

**Datas:**

- `DATE` para só a data. `TIMESTAMP` para data+hora.
- `TIMESTAMP WITH TIME ZONE` se o sistema é multi-fuso. Para locadora num único país, `TIMESTAMP` simples geralmente basta.

**Booleanos:**

- `BOOLEAN` em PostgreSQL funciona.
- Em SGBDs sem booleano nativo (Oracle antigo), use `CHAR(1)` com `CHECK (col IN ('S','N'))`.

**Quando usar CHECK vs. trigger:**

- **CHECK:** predicado sobre colunas da mesma linha (ou mesma tabela). Ex.: `CHECK (data_fim > data_inicio)`.
- **Trigger:** predicado que atravessa tabelas ou linhas. Ex.: "não pode haver locação ativa sobreposta para a mesma placa".

**Quando usar view:**

- Consultas recorrentes complexas que aparecem em relatórios.
- Encapsulamento de regra de negócio (ex.: "veículo disponível" = não baixado + sem locação ativa + em pátio ativo).
- Controle de acesso: usuários leem views, não tabelas base.

**Quando criar índice:**

- Sempre em FK (evita table scan em JOIN).
- Colunas de busca frequente (placa, CPF, CNPJ, email).
- Colunas de ordenação frequente (data_cadastro, data_retirada).
- **Não crie** índice em cada coluna — custo de escrita, e otimizador pode ignorar.

## 4. Armadilhas comuns

- **FK sem `ON DELETE` explícito:** o default é `NO ACTION`, que pode surpreender. Seja explícito.
- **`ON DELETE CASCADE` em tabelas históricas:** perigosíssimo. Deletar cliente não deve apagar locações dele.
- **`VARCHAR(255)` sem pensar:** o número 255 vem de legado do MySQL. Escolha o tamanho pela realidade do dado.
- **`CHECK` com subquery:** a maioria dos SGBDs não permite (ANSI teoricamente permite, na prática poucos implementam). Use trigger.
- **Trigger que se chama recursivamente sem controle:** infinite loop. Use flags ou condições de parada.
- **Dinheiro em FLOAT:** `0.1 + 0.2 ≠ 0.3` em ponto flutuante binário. Nunca use FLOAT para dinheiro.
- **Chave candidata sem UNIQUE:** placa, CPF, CNPJ, chassi precisam de UNIQUE explícito, mesmo que a tabela tenha PK surrogate.
- **Esquecer `NOT NULL` em FK obrigatória:** default é nullable. Se o relacionamento tem participação total, a FK deve ser `NOT NULL`.
- **Criar índice em coluna booleana:** baixíssima seletividade. Otimizador quase nunca usa. Só vale com índice parcial (`CREATE INDEX ... WHERE ativo = true`).
- **DROP TABLE sem CASCADE esquecendo as FKs:** falha quando há dependências. Saiba o que está derrubando.

## 5. Aplicação ao projeto da locadora

**Ordem de criação das tabelas** (respeitando dependências de FK):

1. `grupo_veiculo` (sem dependências)
2. `patio` (sem dependências)
3. `cliente` (sem dependências — supertipo)
4. `cliente_pf` (FK para cliente)
5. `cliente_pj` (FK para cliente)
6. `condutor` (FK para cliente_pj opcional)
7. `veiculo` (FK para grupo, FK para patio_atual)
8. `foto_veiculo` (FK para veiculo)
9. `reserva` (FK para cliente, veiculo ou grupo, patios)
10. `locacao` (FK para cliente, veiculo, condutor, patios, reserva opcional)
11. `cobranca` (FK para locacao)
12. Tabelas auxiliares (acessórios, protecoes, fotos_estado, etc.)

**Constraints que merecem atenção:**

- `cliente_pf.cpf` e `cliente_pj.cnpj`: `UNIQUE` e `NOT NULL`.
- `veiculo.placa` e `veiculo.chassi`: `UNIQUE` e `NOT NULL`.
- `locacao.data_devolucao_prevista > data_retirada`: CHECK.
- `locacao.patio_saida` e `locacao.patio_chegada`: ambos FK obrigatórios para `patio`.
- `grupo_veiculo.valor_diaria`: `NUMERIC(8,2)` com `CHECK (valor_diaria > 0)`.
- `cliente.tipo_cliente`: CHECK enumerado.
- `condutor.categoria_cnh`: CHECK enumerado (A, B, C, D, E, AB, AC, AD, AE).
- `reserva.status`: CHECK enumerado (PENDENTE, CONFIRMADA, CANCELADA, EXPIRADA, CONVERTIDA).
- `locacao.status`: CHECK enumerado (ATIVA, ENCERRADA, CANCELADA).

**Triggers candidatos:**

- Impedir locação com CNH vencida.
- Impedir reserva sobreposta (mesma placa, mesmo período).
- Impedir locação quando veículo não está no pátio de retirada.
- Atualizar `status` do veículo para `ALUGADO` ao criar locação e `DISPONIVEL` ao encerrar.
- Gerar cobrança automaticamente ao encerrar locação.

**Views úteis:**

- `v_veiculos_disponiveis`
- `v_ocupacao_patio` (quantos veículos por pátio, por status)
- `v_locacoes_ativas`
- `v_clientes_ativos`

**Preservação de histórico:**

- Na tabela `locacao`, guarde `valor_diaria_cobrado` além da FK para grupo. Assim se a diária do grupo mudar, a locação histórica mantém o valor original.
- Nunca delete fisicamente cliente, veículo ou locação. Use soft delete (campo `status` ou `ativo BOOLEAN`).

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 6 (SQL Basics), p. 208-237; Cap. 7 (More SQL), p. 238-269.
