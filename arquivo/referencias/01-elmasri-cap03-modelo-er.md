# Elmasri & Navathe — Cap 3: Modelo Entidade-Relacionamento (ER)

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 3.

**Relevante para o agente:** `modelador-conceitual`

**Tempo estimado de leitura:** ~60min

---

## 1. Conceitos-chave

- **Entidade:** objeto do mundo real com existência independente (ex.: um carro específico, um cliente específico). Um _tipo de entidade_ é a classe de todas as entidades com a mesma estrutura.
- **Atributo:** propriedade descritiva de uma entidade. Variações:
  - **Simples vs. composto:** `Endereço` é composto (rua, número, bairro, cidade); `Placa` é simples.
  - **Monovalorado vs. multivalorado:** `CPF` é monovalorado; `Telefones` pode ser multivalorado.
  - **Armazenado vs. derivado:** `DataNascimento` é armazenado; `Idade` é derivado dele.
- **Chave (key) de entidade:** atributo ou conjunto cujo valor é único entre as instâncias do tipo. Pode haver múltiplas chaves candidatas.
- **Domínio:** conjunto de valores válidos para um atributo.
- **Relacionamento:** associação entre duas ou mais entidades. Um _tipo de relacionamento_ é a classe de tais associações.
- **Cardinalidade:** quantas instâncias de cada lado participam da associação. Duas visões:
  - **Razão de cardinalidade:** 1:1, 1:N, M:N (simplificada)
  - **Restrição de participação e razão (min,max):** par em cada lado indicando mínimo e máximo de participações. Mais preciso que só 1:N.
- **Entidade fraca:** existência depende de outra entidade (a "identificadora"). Não tem chave própria completa — usa _chave parcial_ + a chave da identificadora. Exemplo: `Dependente` de um `Funcionário`.
- **Grau do relacionamento:** binário (2), ternário (3), ou n-ário. A maioria é binário; ternários existem mas frequentemente podem ser decompostos.
- **Atributo de relacionamento:** algum relacionamento tem atributos próprios (ex.: `Aluga` entre `Cliente` e `Veículo` tem `data_retirada`).
- **Papel (role):** nome da função que uma entidade exerce num relacionamento. Útil quando a mesma entidade participa duas vezes (ex.: `Pessoa` como supervisor e como supervisionado em `Supervisiona`).

## 2. Notação (Chen, com cardinalidade (min,max))

Convenções para os diagramas do trabalho:

- **Entidade forte:** retângulo com nome dentro.
- **Entidade fraca:** retângulo com borda dupla.
- **Atributo:** elipse ligada à entidade.
  - **Chave:** nome sublinhado.
  - **Parcial (de fraca):** nome com sublinhado tracejado.
  - **Multivalorado:** elipse com borda dupla.
  - **Derivado:** elipse com borda tracejada.
  - **Composto:** elipse ligada a sub-elipses.
- **Relacionamento:** losango com nome dentro.
- **Cardinalidade (min,max):** escrita sobre a linha que liga entidade ao losango, em cada lado.

Quando você usar Mermaid (`erDiagram`), a sintaxe nativa dele cobre apenas cardinalidade relacional. Para registrar (min,max), use comentários ao lado ou descreva na seção textual do modelo. Exemplo Mermaid:

```mermaid
erDiagram
    CLIENTE ||--o{ LOCACAO : realiza
    VEICULO ||--o{ LOCACAO : e-alugado-em
```

Legenda Mermaid:

- `||--o{` = um-para-muitos com participação obrigatória do "um"
- `}o--o{` = muitos-para-muitos
- `||--||` = um-para-um obrigatório dos dois lados

## 3. Regras de decisão

- **É entidade ou atributo?** Se o conceito tem atributos próprios ou participa de outros relacionamentos, vire entidade. Se é um valor puro ligado a uma única entidade, vire atributo. Exemplo: `Cor do veículo` provavelmente é atributo simples; `Modelo do veículo` pode ser entidade se você quer listar todos os modelos da frota independentemente de haver veículos.
- **É entidade fraca?** Se a instância só faz sentido na presença de outra (uma `Foto` só existe ligada a um `Veículo`; sumindo o veículo, as fotos também), é fraca.
- **Atributo multivalorado vs. entidade separada?** Se os valores são simples e sem atributos próprios, multivalorado. Se cada valor tem sub-atributos, vire entidade. Exemplo: `Telefone` como multivalorado está ok; `Acessório do veículo` pode virar entidade se acessórios têm marca, modelo, data de instalação.
- **Relacionamento binário ou ternário?** Ternários são mais raros do que parecem. Pergunte: "preciso dos três ao mesmo tempo, ou posso decompor em pares?". A `Locação` na locadora é um caso legítimo — envolve Cliente, Veículo e Pátio simultaneamente, e geralmente é modelada como entidade associativa em vez de relacionamento ternário puro.
- **Cardinalidade (0,1) vs. (1,1):** decide se a participação é opcional. Afeta diretamente se a FK resultante aceita NULL.

## 4. Armadilhas comuns

- **Chave não identificadora de fato:** escolher como PK um atributo que pode mudar (nome, placa sem verificação). Placa é razoável no Brasil (é única), mas se um veículo trocar de placa, o modelo precisa saber tratar.
- **Relacionamento escondido como atributo:** pôr `id_pátio_de_saída` como atributo de `Locação` quando deveria ser relacionamento explícito com `Pátio`. No conceitual, modele o relacionamento; o mapeamento para lógico vai gerar a FK.
- **Esquecer participação mínima:** assumir que todo cliente tem ao menos uma locação. Geralmente `(0,N)` é o certo — um cliente cadastrado pode ainda não ter alugado.
- **Multivalorado sem limite semântico:** um cliente ter 200 telefones é estranho. Se isso importa, modele a restrição.
- **Especialização confundida com relacionamento:** `Cliente PJ` e `Cliente PF` são _subtipos_, não _relacionados_ com `Cliente`. Isso é assunto do Cap 4 (EER).

## 5. Aplicação ao projeto da locadora

Entidades fortes óbvias: `Cliente`, `Veículo`, `Pátio`, `Reserva`, `Locação`.

Candidatos a entidade fraca: `Foto` (dependente de `Veículo`), `ItemProntuário` (dependente de `Veículo`), `Condutor` de cliente PJ (dependente da `ClientePJ`), talvez `ProteçãoContratada` (dependente de `Locação`).

Atributos multivalorados candidatos: `Telefone` do cliente, `EmailAdicional`, `AcessórioOpcional` do veículo (ou virar entidade se tiver estrutura).

Relacionamentos com atributos: `Locação` é quase certamente entidade associativa (tem data, hora, valor, estado de entrega, proteções). Não modele como relacionamento puro.

Papéis: `Pátio` aparece duas vezes em `Locação` (saída e chegada). Nomeie os dois papéis explicitamente.

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 3, p. 90-135.
