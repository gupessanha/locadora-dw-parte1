# Elmasri & Navathe — Cap 4: Modelo ER Estendido (EER)

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 4.

**Relevante para o agente:** `modelador-conceitual`

**Tempo estimado de leitura:** ~45min

---

## 1. Conceitos-chave

O modelo EER estende o ER básico com recursos de abstração orientados a objetos. Nasce da necessidade de modelar hierarquias de tipos, quando um conceito tem subtipos com características próprias.

- **Superclasse (supertipo):** tipo de entidade mais geral. Ex.: `Cliente`.
- **Subclasse (subtipo):** tipo especializado que herda atributos e relacionamentos do supertipo e adiciona os próprios. Ex.: `ClientePF`, `ClientePJ`.
- **Especialização:** processo descendente (top-down) de definir subclasses a partir de um supertipo. Parte do geral para o específico.
- **Generalização:** processo ascendente (bottom-up) de descobrir um supertipo comum a entidades já modeladas. Parte do específico para o geral. Semanticamente produz o mesmo resultado que especialização — muda só o caminho de descoberta.
- **Herança de atributos:** toda subclasse herda todos os atributos do supertipo. Não precisa redeclarar.
- **Herança de relacionamentos:** toda subclasse participa dos relacionamentos do supertipo. Uma `ClientePF` participa do relacionamento `Realiza Reserva` tanto quanto qualquer `Cliente`.
- **Atributo discriminador (defining attribute):** atributo do supertipo cujo valor determina a qual subclasse uma instância pertence. Ex.: `tipo_pessoa ∈ {'PF', 'PJ'}`. Nem toda especialização tem discriminador explícito — às vezes a subclasse é definida por predicado complexo.
- **Restrição de disjunção:** pode ser **disjunta** (uma instância pertence a no máximo uma subclasse) ou **sobreposta** (uma instância pode pertencer a mais de uma).
- **Restrição de completude (participação):** pode ser **total** (toda instância do supertipo pertence a alguma subclasse obrigatoriamente) ou **parcial** (pode existir instância do supertipo que não está em nenhuma subclasse).
- **Hierarquia vs. reticulado (lattice):** uma hierarquia é uma árvore (cada subclasse tem um único supertipo). Um reticulado permite múltipla herança — uma subclasse tem mais de um supertipo. Ex.: `AssistenteEngenheiro` herda de `Funcionário` e de `Estudante`.
- **Subclasse compartilhada (shared subclass):** subclasse com múltiplos supertipos. Só existe em reticulados.
- **Categoria (união de tipos):** subclasse cujo supertipo é a união de vários tipos distintos. Diferente de subclasse compartilhada. Ex.: `ProprietárioDeVeículo` pode ser `PessoaFísica`, `PessoaJurídica` ou `Banco`. Cada instância de `ProprietárioDeVeículo` é uma dessas, mas as três não compartilham supertipo comum. Notação: losango com letra "U" (de union).
- **Abstração agregada:** modelar um relacionamento como se fosse uma entidade. Útil quando o relacionamento em si participa de outro relacionamento. Cuidado: isso também é chamado de "entidade associativa" informalmente. No EER formal é um caso de _aggregation_.

## 2. Notação

Extensão da notação ER clássica:

- **Círculo com letra interna ligando supertipo e subclasses:**
  - `d` = disjunta
  - `o` = sobreposta (do inglês _overlapping_)
- **Linha dupla do supertipo ao círculo:** participação total.
- **Linha simples:** participação parcial.
- **"U" no círculo:** categoria (união de tipos).
- **Símbolo ⊂ (subconjunto) ligando supertipo e subclasse:** indica o "is-a". Alguns dialetos usam seta.

Em Mermaid, EER não tem sintaxe nativa. Estratégias:

- Desenhe no texto e documente na seção de "Especializações".
- Use Mermaid comum e explique com nota de rodapé.
- Para diagramas formais, use ferramentas como draw.io (tem shapes EER prontos) ou dbdiagram.io com anotações.

## 3. Regras de decisão

**Quando usar especialização em vez de apenas atributos?**

- Se as subclasses têm **atributos próprios** que não fazem sentido para as outras, use especialização. `CNH` só existe para PF; `CNPJ` só existe para PJ. Modelar tudo em `Cliente` com esses atributos nullable é semanticamente pior.
- Se as subclasses têm **relacionamentos próprios**, use especialização. Só `ClientePJ` tem `Condutor` associado. `ClientePF` não.
- Se a única diferença é o valor de um atributo categórico e nada mais muda, fique com ER simples e use um atributo discriminador. Ex.: `Veiculo.tipo_combustivel` não justifica virar hierarquia.

**Disjunta ou sobreposta?**

- Regra de ouro: **disjunta** na dúvida. A maioria dos casos do mundo real é disjunta.
- Sobreposta quando o mundo real permite: `Pessoa` pode ser simultaneamente `Funcionário` e `Cliente` de uma empresa.

**Total ou parcial?**

- **Total:** toda instância do supertipo é obrigatoriamente de alguma subclasse. `Cliente` na locadora é total (todo cliente ou é PF ou é PJ).
- **Parcial:** pode existir supertipo sem subclasse. Raro e geralmente indica modelagem incompleta.

**Hierarquia ou reticulado?**

- Prefira **hierarquia**. Múltipla herança complica mapeamento, consultas e manutenção. Use reticulado só se a realidade exigir.

**Categoria ou subclasse compartilhada?**

- **Subclasse compartilhada:** os supertipos estão relacionados entre si e a nova subclasse herda atributos **de todos eles**. Instância tem todos os atributos somados.
- **Categoria:** os supertipos são heterogêneos (não têm supertipo comum) e uma instância é **de apenas um** dos supertipos. Herda atributos do supertipo específico de onde veio.

**Qual estratégia de mapeamento para o relacional?** (isto pertence ao Cap 9, mas a decisão começa no conceitual)

- Supertipo + subclasses → bom quando atributos específicos são muitos.
- Só subclasses (sem tabela de supertipo) → só para disjunta total. Exige UNION para consultas agregadas.
- Tabela única com discriminador → bom quando atributos específicos são poucos; gera NULLs.
- Uma coluna booleana por subtipo → para sobreposta.

## 4. Armadilhas comuns

- **Hierarquia profunda desnecessária:** 4+ níveis raramente se justificam. Vira inferno de JOIN.
- **Especialização para economizar NULLs onde não há tantos assim:** se de 20 atributos, só 2 são específicos de subtipo, talvez não valha a complexidade.
- **Confundir especialização com relacionamento 1:1:** `Cliente` e `Cartão de Fidelidade` não é especialização — é relacionamento opcional 1:1.
- **Esquecer que subclasses herdam relacionamentos:** ao modelar `Locacao — realizada_por — Cliente`, automaticamente `ClientePF` e `ClientePJ` participam. Não precisa desenhar três relacionamentos.
- **Categoria confundida com OR achatado num atributo:** `proprietario_tipo ∈ {PF, PJ, Banco}` com três FKs nullable é a implementação ruim. Categoria EER é a modelagem correta; o mapeamento pode usar três FKs nullable, mas o conceitual não deve achatar.
- **Múltipla herança conflitante:** se duas superclasses definem atributos com o mesmo nome e tipos diferentes, o reticulado é ambíguo. Precisa resolver explicitamente.

## 5. Aplicação ao projeto da locadora

**Cliente:** caso clássico de especialização. Proposta:

- Supertipo: `Cliente` com atributos comuns (id, endereco, email, telefone, data_cadastro, status).
- Subclasses: `ClientePF` (cpf, nome, data_nascimento, cnh, categoria_cnh, validade_cnh) e `ClientePJ` (cnpj, razao_social, inscricao_estadual).
- Restrições: **disjunta** (uma instância ou é PF ou é PJ, não ambos) e **total** (todo cliente é classificado).
- Discriminador: atributo `tipo_cliente ∈ {'PF', 'PJ'}` no supertipo.

**Condutor vs. Cliente:** especial. Um `ClientePJ` tem funcionários que dirigem os veículos. Esses funcionários:

- São `Condutor` (entidade com CNH, categoria, validade).
- NÃO são `Cliente` da locadora.
- A `Locação` de uma PJ precisa apontar para um condutor, que pertence à PJ locatária.

Para `ClientePF`, o próprio cliente é o condutor (tem CNH). Então surge uma decisão: modelar `Condutor` como entidade separada sempre, ou como atributo de `ClientePF` (e só entidade para funcionários de PJ)?

Opção mais limpa: `Condutor` como entidade independente, ligada opcionalmente a `ClientePJ` (quando é funcionário da PJ) e opcionalmente 1:1 a `ClientePF` (quando o próprio cliente). Isso permite uniformizar o modelo de `Locação` (sempre aponta para `Condutor`).

**Veículo:** em geral não precisa de especialização. Atributos como "tem ar-condicionado", "mecanização", "cadeirinha" são atributos, não subtipos. Exceção possível: se a locadora oferece categorias muito distintas (veículos comuns, caminhões, motos, veículos adaptados), pode valer especialização disjunta parcial. Para este trabalho, mantenha simples: entidade única com atributo `grupo` que referencia entidade `GrupoVeiculo`.

**Pátio:** idem. Sem especialização.

**Locação vs. Reserva:** não é especialização de um supertipo comum (`Contrato`?). Os ciclos de vida e atributos são diferentes o bastante para ficarem como entidades separadas relacionadas (uma reserva pode virar locação, mas são entidades distintas).

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 4, p. 138-177.
