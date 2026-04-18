# Elmasri & Navathe — Cap 14: Dependências Funcionais e Normalização

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 14.

**Relevante para o agente:** `projetista-relacional`, `revisor-adversarial`

**Tempo estimado de leitura:** ~60min (foco em seções 14.1 a 14.5)

---

## 1. Conceitos-chave

Normalização é o processo formal de refinar um esquema relacional para eliminar redundâncias e anomalias. Baseia-se em dependências funcionais entre atributos.

### Anomalias que a normalização combate

- **Anomalia de inserção:** não conseguir inserir um fato sem inserir outro. Ex.: se `Cliente` e `Endereço` estão na mesma tabela, não posso cadastrar um endereço sem cliente.
- **Anomalia de atualização:** precisar atualizar o mesmo dado em vários lugares. Ex.: nome do grupo "SUV Premium" armazenado em cada linha de `Veiculo` — mudar o nome exige UPDATE em N linhas e risco de inconsistência parcial.
- **Anomalia de exclusão:** apagar uma tupla perde informação que deveria persistir. Ex.: deletar o último veículo de um grupo apaga o grupo do banco.

### Dependência funcional (FD)

Notação: `X → Y` ("X determina funcionalmente Y") significa: para toda tupla `t1, t2` na relação, se `t1[X] = t2[X]` então `t1[Y] = t2[Y]`. Em linguagem prática: "conhecido o valor de X, o valor de Y está determinado".

Exemplos na locadora:

- `cpf → nome, data_nascimento` (em `ClientePF`)
- `placa → chassi, modelo, marca` (em `Veiculo`)
- `id_grupo → nome_grupo, valor_diaria_atual` (em `GrupoVeiculo`)

**Não confunda com causalidade.** FD é sobre determinação de valor no esquema, não sobre causa no mundo real.

### Tipos de FD

- **FD trivial:** `X → Y` onde `Y ⊆ X`. Sempre verdadeira, sem informação.
- **FD não-trivial:** `X → Y` com `Y ⊄ X`.
- **FD completa:** `X → Y` em que nenhum subconjunto próprio de X determina Y. Se X é composto, todos os atributos de X são necessários.
- **FD parcial:** `X → Y` em que algum subconjunto próprio de X já determina Y. Indicador de violação de 2FN.
- **FD transitiva:** `X → Y` e `Y → Z` implicam `X → Z`. Se Y não for chave, isso viola 3FN.

### Axiomas de Armstrong

Regras de inferência para derivar FDs a partir de um conjunto dado:

1. **Reflexividade:** se `Y ⊆ X`, então `X → Y`.
2. **Aumento:** se `X → Y`, então `XZ → YZ`.
3. **Transitividade:** se `X → Y` e `Y → Z`, então `X → Z`.

Derivadas: 4. **União:** `X → Y` e `X → Z` ⇒ `X → YZ`. 5. **Decomposição:** `X → YZ` ⇒ `X → Y` e `X → Z`. 6. **Pseudotransitividade:** `X → Y` e `WY → Z` ⇒ `WX → Z`.

### Fecho e chave

- **Fecho de atributos `X⁺`:** conjunto de todos os atributos que X determina, via FDs e axiomas. Algoritmo iterativo: parte de `X⁺ = X`, adiciona qualquer Y tal que exista FD `Z → Y` com `Z ⊆ X⁺`, até estabilizar.
- **Super-chave:** conjunto X de atributos tal que `X⁺ = R` (todos os atributos da relação).
- **Chave candidata:** super-chave mínima — nenhum subconjunto próprio dela é super-chave.
- **Chave primária:** uma chave candidata escolhida como PK.
- **Atributo primo:** atributo que pertence a alguma chave candidata.
- **Atributo não-primo:** atributo que não pertence a nenhuma chave candidata.

### Formas normais

Cada forma normal impõe restrições progressivamente mais fortes.

**1FN (Primeira Forma Normal):** toda coluna contém valor atômico. Sem atributos multivalorados ou compostos na tabela.

- Violação típica: coluna `telefones` com `"111-1111, 222-2222"`.
- Correção: tabela separada para telefones.

**2FN (Segunda Forma Normal):** está em 1FN e todo atributo não-primo depende completamente (não parcialmente) da PK.

- Violação típica: tabela `LocacaoItem(id_locacao, id_item, nome_item, qtd)` onde `nome_item` depende só de `id_item`, não do par. `id_item → nome_item` é parcial em relação à PK composta.
- Correção: separar `Item(id_item, nome_item)` de `LocacaoItem(id_locacao, id_item, qtd)`.
- Relações com PK simples (não-composta) estão automaticamente em 2FN.

**3FN (Terceira Forma Normal):** está em 2FN e não há FD transitiva de atributo não-primo para atributo não-primo passando pela PK.

- Definição formal: para toda FD não-trivial `X → A` com A não-primo, X é super-chave.
- Violação típica: `Veiculo(placa, id_grupo, nome_grupo, valor_diaria)` onde `placa → id_grupo → nome_grupo`. `nome_grupo` depende transitivamente de `placa`.
- Correção: separar `GrupoVeiculo(id_grupo, nome_grupo, valor_diaria)` e deixar `Veiculo(placa, id_grupo)`.

**BCNF (Boyce-Codd):** mais estrita que 3FN. Para toda FD não-trivial `X → A`, X é super-chave (sem exceção de "A primo").

- Em muitos casos práticos, 3FN e BCNF coincidem. BCNF é estritamente mais forte quando há múltiplas chaves candidatas compostas sobrepostas.
- Decomposição em BCNF pode perder preservação de dependências. 3FN garante preservação.

**4FN e 5FN:** tratam de dependências multivaloradas e dependências de junção. Raramente aparecem na prática didática em sistemas de negócio comuns. Pode mencionar para completude, mas o trabalho da locadora dificilmente precisa ir além de 3FN/BCNF.

### Decomposição

- **Preservação de dependências:** a união das FDs válidas nas sub-relações derivadas deve implicar as FDs originais. Propriedade desejável para que constraints locais garantam a semântica global.
- **Junção sem perdas (lossless-join):** é possível reconstruir a relação original via JOIN das sub-relações. Propriedade **essencial** — decomposição com perda de informação é inaceitável.
- Toda decomposição em 3FN pode preservar dependências. Decomposição em BCNF pode não preservar; às vezes é melhor aceitar ficar em 3FN.

## 2. Algoritmo prático de análise

Para cada tabela candidata do modelo lógico:

1. **Liste as FDs conhecidas** a partir do conceitual e das regras de negócio.
2. **Identifique as chaves candidatas** calculando fechos de atributos plausíveis.
3. **Escolha a PK**.
4. **Teste 1FN:** há atributo multivalorado ou composto? Se sim, separe.
5. **Teste 2FN:** a PK é composta? Se sim, há FD parcial? Se sim, separe.
6. **Teste 3FN:** há FD de atributo não-primo para atributo não-primo? Se sim, separe.
7. **(Opcional) Teste BCNF:** toda FD tem LHS super-chave? Se não, decida se decompõe perdendo preservação ou mantém em 3FN.

Documente cada teste. O professor provavelmente vai querer ver o raciocínio, não só o resultado final.

## 3. Regras de decisão

**Desnormalizar é sempre errado?**
Não. Desnormalização **justificada** é prática comum em DW e em OLTPs com muita leitura. Casos legítimos:

- **Preservação de histórico:** guardar `valor_diaria_cobrado` em `Locacao` junto de `id_grupo` é tecnicamente uma desnormalização (viola 3FN — `id_grupo → valor_diaria`), **mas a semântica é outra**: o valor cobrado é propriedade da locação, não do grupo. Isso é normalização correta. O que parece FD `id_grupo → valor_diaria` só vale para o valor atual, não para valores históricos.
- **Cache de agregações:** contador de veículos por pátio. Denormalizado por performance, reconciliado periodicamente.

**Como distinguir desnormalização justificada de modelagem ruim?**
Pergunte: "Esse atributo é propriedade da entidade A ou da entidade B no contexto desta tupla?". Se a resposta muda com o tempo (o preço atual do grupo é do grupo; o preço cobrado nesta locação é da locação), são atributos diferentes, não duplicação.

**3FN basta?**
Para OLTP de sistemas de negócio como esta locadora, sim. BCNF só faz diferença em casos com múltiplas chaves candidatas compostas sobrepostas, raros em cadastros operacionais.

**Posso pular a análise de normalização?**
Tecnicamente, se seu mapeamento ER→Relacional foi correto e seu conceitual está bem feito, o resultado tende a estar em 3FN naturalmente. Mas o trabalho pede a análise explícita — documente pelo menos uma tabela com FDs listadas e forma normal identificada, para cada tabela relevante.

## 4. Armadilhas comuns

- **Confundir FD com "sempre verdade no meu dataset":** FD é propriedade do esquema, não dos dados de exemplo. `nome → cpf` pode parecer verdade nos seus 10 clientes de teste mas não é FD real (homônimos existem).
- **Modelar FDs que não existem:** assumir que `cep → rua, bairro` é FD. Não é: um CEP brasileiro pode cobrir mais de uma rua em certas cidades.
- **Esquecer FD de chave natural:** toda chave natural é super-chave, logo todas as FDs onde ela está à esquerda são triviais. Mas continuam existindo.
- **Normalizar a ponto de explodir em tabelas minúsculas:** `Endereco(id, rua)`, `Endereco(id, numero)`, `Endereco(id, bairro)` é ridículo. Atributos de valor atômico que sempre aparecem juntos pertencem à mesma tabela.
- **Decomposição com perda:** separar mal pode perder tuplas quando se faz JOIN. Sempre verifique junção sem perdas.
- **Confundir 2FN com 1FN:** 2FN só importa se a PK é composta. Tabela com PK simples está automaticamente em 2FN (se estiver em 1FN).
- **Confundir 3FN com BCNF:** se a tabela tem só uma chave candidata simples, 3FN e BCNF coincidem.
- **Atribuir a uma tabela FDs que são de outra:** em `Locacao(id, id_cliente, id_veiculo, data_retirada)`, a FD `id_cliente → nome_cliente` não está nesta tabela — nome não é atributo dela. Cuidado ao listar FDs.

## 5. Aplicação ao projeto da locadora

### Tabela `cliente`

PK: `id`. FDs: `id → tipo_cliente, email, data_cadastro, status`. `email → id` (se email é único).

- Candidatas: `{id}`, `{email}`.
- 3FN: sim (tabela simples, sem FDs transitivas).

### Tabela `cliente_pf`

PK: `id` (herdada). `cpf` é UNIQUE.

- FDs: `id → cpf, nome, data_nascimento, cnh`. `cpf → id` (se CPF identifica).
- 3FN: sim.

### Tabela `veiculo`

PK: `id`. `placa` e `chassi` são UNIQUE.

- FDs: `id → placa, chassi, id_grupo, id_patio_atual, cor, ano`.
- Atenção: se eu tivesse incluído `nome_grupo` aqui, haveria violação de 3FN (`id → id_grupo → nome_grupo`). Por isso `GrupoVeiculo` é tabela separada.

### Tabela `grupo_veiculo`

PK: `id`. `nome` é UNIQUE provavelmente.

- FDs: `id → nome, descricao, valor_diaria_atual`.
- 3FN: sim.

### Tabela `locacao` — caso interessante

PK: `id`. FDs relevantes:

- `id → id_cliente, id_condutor, id_veiculo, data_retirada, data_devolucao_prevista, data_devolucao_real, id_patio_saida, id_patio_chegada, valor_diaria_cobrado, valor_total_previsto, valor_total_final`.
- `id_cliente` não determina os dados do cliente nesta tabela — nome, CPF etc. não estão aqui. Estão em `cliente`/`cliente_pf`. Sem violação.
- `id_veiculo` não determina placa/modelo nesta tabela — mesmo motivo.
- `valor_diaria_cobrado` **parece** determinado por `id_veiculo` (via grupo), mas **semanticamente é outra coisa**: é o valor cobrado no momento da locação. `id_grupo → valor_diaria_atual`, mas `id_locacao → valor_diaria_cobrado`. FDs diferentes. Sem violação.
- 3FN: sim.

### Tabela hipotética violando 3FN (para estudo)

`LocacaoDesnormalizada(id, id_cliente, nome_cliente, cpf_cliente, id_veiculo, placa, modelo, id_grupo, nome_grupo, valor_diaria, ...)`.

- Violações: múltiplas. `id_cliente → nome_cliente, cpf_cliente` (transitiva via não-primo). `id_veiculo → placa, modelo, id_grupo`. `id_grupo → nome_grupo`.
- Correção: normalizar em `Cliente`, `Veiculo`, `GrupoVeiculo`, `Locacao`.

### Tabelas associativas

`reserva_protecao(id_reserva, id_protecao, valor)` — PK composta. Em 2FN se `valor` depende do par. Se `valor` depende só de `id_protecao`, violação de 2FN — separe.

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 14, p. 490-533.
