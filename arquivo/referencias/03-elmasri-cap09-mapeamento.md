# Elmasri & Navathe — Cap 9: Mapeamento ER/EER para Modelo Relacional

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 9, seções 9.1 e 9.2.

**Relevante para o agente:** `projetista-relacional`

**Tempo estimado de leitura:** ~45min

---

## 1. Conceitos-chave

- **Mapeamento ER→Relacional:** procedimento sistemático de 7 passos que transforma um modelo conceitual em esquema relacional.
- **Mapeamento EER→Relacional:** acrescenta um oitavo passo para especialização/generalização, com quatro estratégias alternativas.
- **Chave primária da tabela resultante:** normalmente herdada da chave da entidade; para entidades fracas, é composta.
- **Estratégias para especialização:** quatro opções, cada uma com trade-offs de normalização, performance e nulabilidade.

## 2. Os 7 passos (canônicos)

### Passo 1 — Entidades fortes regulares

Cada entidade forte vira uma tabela. Atributos simples viram colunas. A chave primária da entidade vira PK da tabela. Atributos compostos são achatados em colunas individuais (ou agrupados conforme preferência). **Multivalorados e compostos complexos ficam para os passos seguintes.**

### Passo 2 — Entidades fracas

Cada entidade fraca vira uma tabela. A PK da tabela é composta: chave parcial da fraca + PK da entidade identificadora (entra como FK).

### Passo 3 — Relacionamentos binários 1:1

Três opções, em ordem de preferência:

1. **Abordagem da chave estrangeira (preferida):** inclua a PK de uma das entidades como FK na tabela da outra. Escolha a que tem participação total se houver — FK vira NOT NULL ali.
2. **Abordagem da tabela cruzada:** cria tabela à parte com PKs dos dois lados. Use se ambos os lados forem opcionais.
3. **Abordagem da mesclagem:** funde as duas tabelas numa só. Use raramente, só se as entidades tiverem existência totalmente acoplada.

### Passo 4 — Relacionamentos binários 1:N

A PK do lado "1" vira FK no lado "N". Atributos do relacionamento vão junto para a tabela do lado "N".

Exemplo: `Pátio (1) — possui — (N) Veículo` → `Veiculo` ganha coluna `id_patio` como FK.

### Passo 5 — Relacionamentos binários M:N

Cria uma nova tabela associativa. PK composta das PKs dos dois lados (ambas como FK). Atributos do relacionamento viram colunas dessa nova tabela.

Exemplo: se `Cliente — interessou-se — Veiculo` fosse M:N com data de interesse, você criaria `ClienteInteresseVeiculo(cpf_cliente, placa_veiculo, data)` com PK composta.

### Passo 6 — Atributos multivalorados

Cada atributo multivalorado vira uma tabela própria. Colunas: a PK da entidade dona (como FK) + o valor. PK da tabela é o par (FK, valor), ou uma surrogate se fizer sentido.

Exemplo: `Telefones` de um `Cliente` vira `ClienteTelefone(cpf, telefone)`.

### Passo 7 — Relacionamentos n-ários (n ≥ 3)

Cria tabela associativa com as PKs de todas as entidades participantes como FKs. PK da tabela é a combinação (ou subconjunto dela, se o relacionamento permite). Atributos do relacionamento viram colunas.

### Passo 8 — Especialização/Generalização (só EER)

Quatro estratégias. Escolha baseada em: quantidade de atributos específicos das subclasses, frequência de consultas por subtipo vs. supertipo, e tolerância a NULLs.

1. **Múltiplas tabelas (supertipo + subtipos):** tabela para a superclasse com atributos comuns; tabela para cada subclasse com atributos específicos + FK para a superclasse. Boa para hierarquias com muitos atributos específicos por subclasse. Requer JOIN para reconstruir a visão completa.
2. **Múltiplas tabelas (só subtipos):** uma tabela por subclasse contendo tanto atributos comuns quanto específicos. Não há tabela para a superclasse. Funciona só para especialização **total disjunta**. Consultas sobre "todos" exigem UNION.
3. **Tabela única com atributo discriminador:** uma única tabela para superclasse + subclasses. Colunas específicas de cada subclasse ficam NULL para instâncias de outros subtipos. Bom quando as subclasses têm poucos atributos específicos. Rápido para consultas, mas tolerante a NULL.
4. **Tabela única com múltiplos atributos booleanos:** variante da 3 usada quando há sobreposição (um objeto pode ser de dois subtipos). Colunas `é_subtipo_A`, `é_subtipo_B` etc.

## 3. Regras de decisão para o projeto da locadora

**Cliente PF e PJ (provável especialização disjunta total):**

- Recomendação: estratégia 1 (supertipo + subtipos). `Cliente` com dados comuns (id, endereço, contato); `ClientePF(id, cpf, nome, cnh, ...)`; `ClientePJ(id, cnpj, razao_social, ...)`. Evita colunas com muitos NULLs e é fácil de consultar por tipo.
- Alternativa: estratégia 3 (tabela única) se o esquema ficar mais simples e os atributos específicos forem poucos. Documente a escolha.

**Veículo com grupo/categoria:** relacionamento 1:N de `Grupo → Veiculo`. Passo 4 direto. Grupo vira tabela separada com a faixa de valor da diária (que muda ao longo do tempo — cuidado com histórico).

**Locação como entidade associativa:** não é relacionamento ternário puro. Vire entidade fraca ou forte com FKs para Cliente, Veículo, PátioSaída, PátioChegada. Justifique no seu lógico.

**Reserva similar a Locação:** mesma estratégia. FKs + atributos próprios.

**Foto de veículo:** passo 2 (entidade fraca). PK composta: `(placa_veiculo, sequencia)`.

**Acessórios do veículo:** decisão. Se são só labels ("ar-condicionado", "cadeirinha"), passo 6 (multivalorado → tabela). Se têm atributos próprios, vire entidade e use passo 4 ou 5.

## 4. Armadilhas comuns

- **Esquecer a FK no lado "N" de um 1:N:** erro típico em quem faz o mapeamento visualmente. Verifique que cada relacionamento do conceitual virou coluna FK em alguma tabela.
- **FK sem ação referencial explícita:** `ON DELETE`/`ON UPDATE` não é opcional. Padrão implícito de alguns SGBDs é `NO ACTION`, que não é o que você quer em muitos casos. Cascade em dados históricos é perigoso; RESTRICT costuma ser o seguro.
- **Multivalorado virando coluna string separada por vírgula:** anti-padrão clássico. Sempre tabela separada.
- **Atributo composto achatado perdendo semântica:** `rua`, `numero`, `bairro`, `cidade`, `cep` em `Cliente` é aceitável; às vezes melhor virar tabela `Endereco` se a composição for reutilizada.
- **Especialização achatada sem motivo:** colocar `tipo_cliente CHAR(2)` com `'PF'` ou `'PJ'` e nada mais não captura que PJ tem condutores. Se as subclasses têm atributos/relacionamentos próprios, EER e estratégia 1 ou 2 é melhor.
- **PK surrogate cobrindo PK natural:** usar `id SERIAL` em todas as tabelas é cômodo, mas **você ainda precisa de UNIQUE** na chave natural (placa, chassi, CPF). Senão está abrindo espaço para duplicatas.

## 5. Aplicação ao projeto da locadora

Percorra os passos na ordem, partindo do modelo conceitual aprovado. Para cada entidade e relacionamento, documente no `logico/esquema-logico.md` qual passo foi aplicado. Isso é exatamente o que o agente `projetista-relacional` faz na seção 2 do output dele — o rastro do mapeamento.

Teste se seu mapeamento está completo com uma lista de checagem:

- [ ] Toda entidade forte do conceitual virou tabela?
- [ ] Toda entidade fraca virou tabela com PK composta?
- [ ] Todo relacionamento 1:N gerou uma FK em algum lado?
- [ ] Todo M:N gerou tabela associativa?
- [ ] Todo atributo multivalorado tem tabela própria?
- [ ] Toda especialização foi mapeada com estratégia justificada?

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 9, p. 320-337.
