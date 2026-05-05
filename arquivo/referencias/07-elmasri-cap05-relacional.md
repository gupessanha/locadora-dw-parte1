# Elmasri & Navathe — Cap 5: Modelo Relacional e Restrições

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 5.

**Relevante para o agente:** `projetista-relacional`

**Tempo estimado de leitura:** ~40min

---

## 1. Conceitos-chave

O modelo relacional foi proposto por Edgar Codd em 1970. Representa dados como coleção de relações (tabelas). É o modelo subjacente a todo SGBD relacional.

### Terminologia formal vs. coloquial

| Formal               | Coloquial                 |
| -------------------- | ------------------------- |
| Relação              | Tabela                    |
| Tupla                | Linha / registro          |
| Atributo             | Coluna / campo            |
| Grau (arity)         | Número de colunas         |
| Cardinalidade        | Número de linhas          |
| Domínio              | Tipo de dado + restrições |
| Esquema de relação   | Definição da tabela       |
| Instância de relação | Estado atual da tabela    |

### Definições precisas

- **Domínio `D`:** conjunto de valores atômicos permitidos. Ex.: `Placa = {strings de 7 caracteres no formato brasileiro}`.
- **Esquema de relação `R(A1, A2, ..., An)`:** nome `R` mais lista de atributos `Ai`, cada um com domínio `dom(Ai)`.
- **Tupla `t`:** lista ordenada `<v1, v2, ..., vn>` com `vi ∈ dom(Ai)` ou NULL.
- **Relação `r(R)`:** conjunto de tuplas sobre `R`. Ser conjunto implica: sem tuplas duplicadas, ordem das tuplas não importa.
- **Valor NULL:** marca para "desconhecido", "inaplicável" ou "sem valor". Tratamento especial em comparações — `NULL = NULL` não é verdadeiro, é NULL.

### Propriedades das relações

- **Ordem das tuplas é irrelevante:** `r = {t1, t2}` e `r = {t2, t1}` são a mesma relação. Na prática, bancos armazenam fisicamente ordenado por eficiência, mas a semântica é de conjunto.
- **Ordem dos atributos é irrelevante:** definição formal usa conjunto não-ordenado. Na prática, SQL trata como lista ordenada.
- **Valores são atômicos:** 1FN já no nível do modelo.
- **Tuplas são distintas:** decorrência da definição de conjunto. Na prática, SQL permite duplicatas (usa _multiset_ em vez de _set_), mas PKs garantem unicidade onde importa.

### Tipos de chave

Hierarquia de conceitos:

- **Super-chave `SK`:** conjunto de atributos tal que não existem duas tuplas com mesmo valor em `SK`. Toda relação tem pelo menos uma super-chave (a própria lista completa de atributos).
- **Chave candidata `K`:** super-chave mínima — remover qualquer atributo dela deixa de ser super-chave.
- **Chave primária `PK`:** uma chave candidata escolhida como identificador principal. Escolha com critérios de estabilidade, simplicidade e uso.
- **Chave alternativa:** chave candidata não escolhida como PK. Ainda implementa `UNIQUE`.
- **Chave estrangeira `FK`:** atributo(s) de uma relação que referencia PK de outra (ou da mesma, em auto-relacionamento). Implementa a conexão entre relações.
- **Chave parcial:** atributo de entidade fraca que identifica instâncias no contexto da entidade identificadora. Combinada com PK do pai, forma a PK completa.

### Restrições de integridade

Classificadas em três categorias:

**1. Restrições baseadas no esquema (inerentes ao modelo)**

- **Restrição de domínio:** todo valor de atributo pertence ao seu domínio. Inclui tipo e, opcionalmente, restrições adicionais (CHECK).
- **Restrição de chave:** não pode haver duas tuplas com mesmo valor nas chaves candidatas.
- **Restrição de integridade de entidade:** a PK não pode ser NULL em nenhuma tupla. Fundamento lógico: se PK é identificador e há NULL, a identidade está perdida.
- **Restrição de integridade referencial:** se uma tupla tem FK com valor não-nulo, esse valor deve coincidir com a PK de alguma tupla da relação referenciada. FK pode ser NULL se o relacionamento é opcional.

**2. Restrições baseadas em aplicação (regras de negócio)**

- Regras semânticas que não decorrem do modelo. Exemplo: "data de devolução prevista > data de retirada", "CNH do condutor tem validade futura no momento da locação".
- Implementadas via `CHECK`, `ASSERTION` (quando disponível) ou triggers.

**3. Restrições baseadas em dados (dependências)**

- Dependências funcionais, multivaloradas, de junção.
- Tratadas pelo processo de normalização (Cap 14).

### Operações de atualização e propagação

Três operações mudam o estado das relações:

- **INSERT:** adiciona tupla. Pode violar: integridade de chave, entidade, referencial, domínio.
- **DELETE:** remove tupla. Pode violar: integridade referencial (se alguma FK aponta para esta).
- **UPDATE:** modifica atributos. Pode violar: qualquer uma, dependendo do que muda.

Para DELETE violar integridade referencial, três opções padronizadas:

- **Rejeitar:** a operação é abortada.
- **Propagar (CASCADE):** deletar também as tuplas que referenciavam.
- **Modificar (SET NULL / SET DEFAULT):** zerar as FKs referenciadoras.

### Álgebra relacional (contexto)

O Cap 5 também introduz álgebra relacional, que é base teórica das consultas. Operadores principais:

- `σ` (seleção): filtra linhas.
- `π` (projeção): escolhe colunas.
- `⋈` (junção): combina relações via condição.
- `∪, ∩, −` (união, interseção, diferença).
- `×` (produto cartesiano).
- `ρ` (renomeação).

Para a Parte I do trabalho, álgebra relacional é apenas background. Relevante para entender o que otimizadores fazem, mas você não precisa escrever expressões algébricas no relatório.

## 2. Notação

### Esquema em notação textual

Um esquema relacional é geralmente escrito como:

```
Cliente(id, tipo_cliente, email, data_cadastro, status)
ClientePF(id, cpf, nome, data_nascimento)
    id ⊂ Cliente(id)
    UNIQUE(cpf)
Locacao(id, id_cliente, id_veiculo, id_condutor, data_retirada, ...)
    id_cliente ⊂ Cliente(id)
    id_veiculo ⊂ Veiculo(id)
    id_condutor ⊂ Condutor(id)
```

Convenções:

- PK: sublinhada ou em negrito.
- FK: indicada por `⊂` seguida da relação referenciada, ou seta (`→`).
- Restrições adicionais (UNIQUE, CHECK) listadas abaixo.

### Diagrama de esquema lógico

Representa cada tabela como um retângulo com:

- Nome da tabela no topo.
- Lista de colunas, com PK destacada.
- Linhas conectando FKs às PKs referenciadas.

Em Mermaid:

```mermaid
erDiagram
    CLIENTE ||--o{ LOCACAO : realiza
    CLIENTE {
        int id PK
        string tipo_cliente
        string email
    }
    LOCACAO {
        int id PK
        int id_cliente FK
        int id_veiculo FK
        timestamp data_retirada
    }
```

## 3. Regras de decisão

**PK natural ou surrogate?**

| Critério         | PK natural                  | PK surrogate                |
| ---------------- | --------------------------- | --------------------------- |
| Estabilidade     | Ruim se pode mudar          | Ótima (nunca muda)          |
| Legibilidade     | Boa (`CPF` faz sentido)     | Ruim (id = 42 sem contexto) |
| Tamanho          | Depende (CPF=11, CNPJ=14)   | Sempre fixo (int = 4)       |
| JOIN performance | Depende                     | Normalmente melhor          |
| Exposição em URL | Ruim (revela dado sensível) | Boa                         |

**Recomendação para a locadora:**

- `Cliente.id` surrogate + UNIQUE(`cpf`) ou UNIQUE(`cnpj`) na subclasse.
- `Veiculo.id` surrogate + UNIQUE(`placa`) + UNIQUE(`chassi`).
- `Patio.id` surrogate + UNIQUE(`codigo_patio`).
- Tabelas associativas: PK composta das FKs, ou surrogate + UNIQUE composta.

**Quando FK pode ser NULL?**
Se o relacionamento é opcional (min=0 no conceitual). Ex.: `Locacao.id_reserva` pode ser NULL se a locação foi walk-in (sem reserva prévia).

**Ação referencial para histórico:**
Entidades com histórico (Cliente, Veículo, Locação) devem usar `ON DELETE RESTRICT` por padrão. Alternativa: soft delete (campo `ativo BOOLEAN` ou `status`), preservando a tupla.

**NULL vs. valor sentinela:**
Evite valores sentinela (`''`, `0`, `'N/A'`). NULL tem semântica clara de "ausência". Sentinelas confundem consultas e estatísticas.

## 4. Armadilhas comuns

- **PK composta herdada em cascata:** entidades fracas de entidades fracas geram PKs cada vez maiores. Considere surrogate para a cadeia.
- **FK apontando para atributo que não é PK:** às vezes tentador (`FK para veiculo(placa)`). ANSI permite FK para UNIQUE, mas complica. Prefira FK para PK.
- **Confundir UNIQUE com PK:** ambos garantem unicidade, mas só PK implica NOT NULL. UNIQUE aceita múltiplos NULLs (cada um é distinto).
- **Integridade referencial violada em batch load:** inserir filhos antes de pais causa erro. Use `DEFERRABLE INITIALLY DEFERRED` em constraints para postergar a checagem até o fim da transação (suporte varia por SGBD).
- **Ignorar NULL em CHECKs:** `CHECK (coluna > 0)` passa se `coluna IS NULL`. Se você quer proibir negativo E nulo, `CHECK (coluna IS NOT NULL AND coluna > 0)` ou use `NOT NULL` separado.
- **Ordem de inserção em carga inicial:** inserir `Locacao` antes de `Cliente` viola FK. Use ordem topológica dos relacionamentos.
- **Comparar NULL com `=`:** `valor = NULL` nunca é verdade. Use `IS NULL` / `IS NOT NULL`.
- **Chave candidata ignorada em normalização:** se você só considera a PK na análise de FDs, pode perder violações envolvendo chaves alternativas.

## 5. Aplicação ao projeto da locadora

### Domínios a declarar

- `email_type`: VARCHAR(120) com CHECK de formato.
- `cpf_type`: CHAR(11) com CHECK de apenas dígitos.
- `cnpj_type`: CHAR(14) com CHECK de apenas dígitos.
- `placa_type`: VARCHAR(8) com CHECK de formato Mercosul ou antigo.
- `telefone_type`: VARCHAR(20) com CHECK relaxado.

PostgreSQL suporta `CREATE DOMAIN`. Use.

### Chaves do projeto

| Tabela        | PK                                              | Chaves candidatas adicionais (UNIQUE) |
| ------------- | ----------------------------------------------- | ------------------------------------- |
| cliente       | id (surrogate)                                  | email                                 |
| cliente_pf    | id (FK para cliente)                            | cpf                                   |
| cliente_pj    | id (FK para cliente)                            | cnpj                                  |
| condutor      | id (surrogate)                                  | (cnh, categoria_cnh)                  |
| veiculo       | id (surrogate)                                  | placa, chassi, renavam                |
| grupo_veiculo | id (surrogate)                                  | nome                                  |
| patio         | id (surrogate)                                  | codigo_patio                          |
| vaga          | id (surrogate) + (id_patio, codigo_vaga) UNIQUE |                                       |
| reserva       | id (surrogate)                                  |                                       |
| locacao       | id (surrogate)                                  |                                       |
| cobranca      | id (surrogate)                                  | (id_locacao) se 1:1 com locação       |

### Restrições de integridade de entidade (todas implícitas na PK)

Cada tabela tem PK NOT NULL. Isso é automático ao declarar `PRIMARY KEY`.

### Restrições de integridade referencial críticas

- `cliente_pf.id → cliente.id` — ON DELETE CASCADE (se deleta o subtipo, remove do supertipo? Ou inverso? Decisão de projeto. Preferível: CASCADE no subtipo quando supertipo é apagado — mas supertipo nunca deveria ser apagado para preservar histórico).
- `veiculo.id_grupo → grupo_veiculo.id` — ON DELETE RESTRICT (não permite apagar grupo com veículos).
- `veiculo.id_patio_atual → patio.id` — ON DELETE RESTRICT.
- `locacao.id_cliente → cliente.id` — ON DELETE RESTRICT.
- `locacao.id_veiculo → veiculo.id` — ON DELETE RESTRICT.
- `locacao.id_reserva → reserva.id` — ON DELETE SET NULL (reserva apagada não invalida locação; locação preserva dados em si).

### Restrições baseadas em regras de negócio

- `CHECK (locacao.data_devolucao_prevista > locacao.data_retirada)`.
- `CHECK (locacao.valor_diaria_cobrado > 0)`.
- `CHECK (cliente.tipo_cliente IN ('PF','PJ'))`.
- `CHECK (reserva.status IN ('PENDENTE','CONFIRMADA','CANCELADA','EXPIRADA','CONVERTIDA'))`.
- Trigger: condutor deve ter CNH válida na data de retirada da locação.
- Trigger: veículo não pode estar em duas locações ATIVAS simultaneamente.
- Trigger: reserva não pode sobrepor outra CONFIRMADA para o mesmo veículo.

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 5, p. 180-206.
