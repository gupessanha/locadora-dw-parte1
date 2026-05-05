# Histórico de Prompts — locadora-dw-parte1

**Grupo:** Gustavo Oliveira Pessanha da Silva (DRE 122051824); André Vinícius Lobo Giron (DRE 122050404).

**Gerado em:** 2026-04-20

Esse arquivo junta tudo que eu mandei pro Claude Code ao longo das sessões de trabalho na Parte I do trabalho de Modelagem de DW. A ideia é deixar registrado como foram as decisões (que vieram de mim) e o Claude Code só executou.

---

## Sessão 1 — Pipeline completo da Parte I

**Data:** 18/abr/2026
**Escopo:** rodar o pipeline todo (conceitual → lógico → físico → revisões → documentação).

1. Lê o enunciado em `docs/enunciado.md` e usa o modelador-conceitual pra fase conceitual. Quero EER com herança em Cliente (PF/PJ), as R01–R18 bem listadinhas e as pendências registradas no final.
2. Agora passa o revisor-adversarial em cima desse conceitual. Bate forte: cardinalidade, totalidade de especialização, atributo que devia ser entidade, regra de negócio que o modelo não garante.
3. Entre as duas formas de iterar, vai na **1** (um achado por vez, já atualizando o conceitual). A 2 agrupa demais e a gente perde a rastreabilidade.
4. Itera os 7 erros. Pra cada um: achado, decisão (aceita / rejeita / parcial) e a alteração que entrou no conceitual.
5. Roda o revisor-adversarial de novo em cima do conceitual já mexido. Quero ver se a correção não criou bagunça nova.
6. Dos caminhos, vai no **b**: aceita com ressalvas e empurra o resto pra camada lógica/física com CHECK/trigger. Única exceção: N03 (condutores rotativos) não dá pra empurrar, vira entidade associativa `LocacaoCondutor` com `dataInicioPeriodo`, `dataFimPeriodo` e `principal` boolean. Isso é modelagem, resolve no conceitual mesmo.
7. Beleza, segue. Depois chama o projetista-relacional e manda gerar lógico + físico + dicionário no mesmo turno, os três dependem um do outro, não faz sentido separar.
8. Itera os erros das revisões adversariais do lógico e do físico, mas **só os ALTOS**. Médio e baixo deixa anotado como pendência, o escopo do trabalho não pede pra zerar tudo.
9. Aplica os patches incrementalmente, não reescreve arquivo do zero. E retoca o conceitual só no ALTA-01 (cor sai de `TipoVeiculo` e vai pra `Veiculo`).
10. Puxa o resumo dos patches pro relatório final, mas separa das pendências médias/baixas, vai cada um na sua seção.
11. Faz o commit, mas tira da linha do tempo qualquer menção ao `referencias-bd.zip`. Aquilo era material de apoio do enunciado, não é entregável nosso.
12. Me entrega num formato que suba no Google Docs sem quebrar. Markdown puro com heading bem marcado resolve.

---

## Sessão 2 — Testar o schema e fazer o tutorial

**Data:** 19/abr/2026
**Escopo:** compartilhar contexto, rodar o DDL no PostgreSQL e fazer o tutorial.

1. Como é que eu compartilho a janela de contexto desse projeto? Preciso passar pro meu colega de grupo sem ter que re-explicar cada decisão.
2. Me ajuda a rodar o `schema.sql` pra testar. Quero confirmar duas coisas: (a) os trigger DEFERRABLE INITIALLY DEFERRED estão disparando só no COMMIT mesmo, e (b) as FK compostas `(cliente_id, tipo_pessoa)` tão barrando inserção cruzada entre PF e PJ.
3. Das opções, vai na **A**, sobe PostgreSQL local em container. É o mais parecido com o ambiente da disciplina e evita sujar a máquina.
4. Faz um tutorial em markdown, passo a passo: sobe o container, cria o schema, roda INSERTs que exercitem R01 (CNH × tipo de veículo), R02/R03 (não-sobreposição), N02 (foto de retirada E devolução pra concluir) e N05 (estorno contra `valor_total`). Em cada caso: o SQL que tem que passar e o que tem que falhar com a mensagem do trigger.

---

## Sessão 3 — Recuperar o histórico

**Data:** 20/abr/2026
**Escopo:** recuperar e consolidar os prompts anteriores.

1. Consegue me recuperar os prompts dessa conversa? Preciso montar o anexo de rastreabilidade que a disciplina pede.
2. Pode consolidar as três sessões num arquivo só, com ID, data e escopo de cada uma.
3. No `@.claude/agents/projetista-relacional.md` recupera também as mensagens que geraram as respostas, quero que fique explícito na documentação que as instruções pro subagente saíram de decisão minha, não foram inferência do orquestrador.

---

## Anexo A — Prompts que fui eu que mandei pro subagente `projetista-relacional`

Vieram das chamadas `Agent(subagent_type="projetista-relacional")` na Sessão 1. Fui eu que escrevi essas instruções; o Claude Code só repassou. As decisões de modelagem, normalização, política de FK, estratégia de trigger, tudo isso é meu. O subagente só executou o que eu pedi.

### A.1 — Primeira execução ("Fase lógica e física")

> Produz o modelo lógico (relacional normalizado) e o físico (DDL PostgreSQL/ANSI SQL:1999+) em cima do conceitual aprovado. E o dicionário de dados junto.

**Contexto**

Trabalho acadêmico — Parte I da Avaliação 01 de Modelagem de DW. Repo em `/home/gupessanha/Documentos/REPOS/BigData/Trabalho_1/LLM/locadora-dw-parte1`.

**Entrada (lê isso antes):**

- Enunciado: `docs/enunciado.md`
- Conceitual v2 aprovado: `conceitual/modelo-conceitual.md`
- Revisão adversarial v1: `docs/revisao-conceitual.md`
- Revisão adversarial v2: `docs/revisao-conceitual-v2.md` , tem 2 PARCIAIS (A02, A05) e 9 NOVOS (N01–N09). **Aprovei COM RESSALVAS** e escolhi empurrar tudo pro lógico/físico via CHECK/trigger, **menos** o N03, que você já incorpora aqui:
  - **N03:** `Condutor_dirige_Locacao` vira (1,N) no lado do Condutor, com tabela associativa `LocacaoCondutor` , colunas `dataInicioPeriodo`, `dataFimPeriodo`, `principal` (boolean). Considera que já tá no conceitual.
- Grupo: `docs/grupo.md`.

**O que quero de volta**

**1) `logico/esquema-logico.md`**

- Tabelas derivadas do EER, com PK, FK, atributo, domínio, nullability.
- Mapeamento entidade/relacionamento do conceitual → tabela(s). Na hora da herança de Cliente (PF/PJ), justifica a escolha entre classe-por-hierarquia, classe-por-tabela concreta e classe-por-subclasse, citando E&N cap. 9. **Minha preferência é classe-por-subclasse** (`clientes` abstrata + `clientes_pf` + `clientes_pj`), mas quero a justificativa contra as outras duas pra gente ter fôlego na defesa.
- Normalização até 3FN/BCNF. Pra cada tabela: DFs e justificativa da forma normal.
- Integridade referencial (ON DELETE / ON UPDATE) e as CHECK que materializam R01–R18 do conceitual §7.1 + as regras novas (N01–N09, A02 e A05 parciais).
- Diagrama do esquema (ASCII ou Mermaid) com tabelas e FKs.

**2) `fisico/schema.sql`**

- PostgreSQL, compatível com ANSI SQL:1999+.
- Cabeçalho com o grupo (ver `docs/grupo.md`). Obrigatório.
- `CREATE SCHEMA` se couber.
- `CREATE TABLE` com PK, FK, UNIQUE, NOT NULL, CHECK, DEFAULT.
- Tipos nativos (SERIAL/IDENTITY, VARCHAR, NUMERIC, TIMESTAMP, BOOLEAN, ENUM via `CREATE TYPE` onde fizer sentido).
- Índice em FK e em atributo de busca frequente.
- Trigger onde CHECK não resolve: R01 (condutor só obrigatório pra PJ), R02/R03 (não-sobreposição de locação e reserva), R04 (consistência Grupo/Tipo/Veiculo), R06 (vaga com ≤1 veículo), N02 (locação CONCLUIDA exige foto de retirada E devolução), coerência status × pátio real (N04).
- Comentário SQL curto em tabela e coluna não-óbvia.
- Ordem de criação respeitando dependência.

**3) `dicionario/dicionario-dados.md`**

- Cabeçalho do grupo.
- Pra cada tabela: nome, descrição, coluna (nome, tipo, tamanho, nullability, default, descrição, regra), PK, FK, UNIQUE, CHECK, trigger.
- Tabela-resumo no final com constraint nomeada no padrão `pk_`, `fk_`, `uq_`, `ck_`, `ix_`.

**Padrão que é inegociável pra mim**

- Tabela em `snake_case` plural (`clientes`, `locacoes`). Coluna em `snake_case` singular.
- PK em SERIAL/IDENTITY, mas mantém UNIQUE no identificador natural (CPF, CNPJ, placa, chassi, numero_contrato).
- Timestamp com timezone quando fizer sentido.
- Nada de tipo proprietário não-portável.
- Enum: prefere `CREATE TYPE ... AS ENUM` do Postgres, com nota no dicionário dizendo que equivale a CHECK em ANSI puro.
- Todo arquivo com cabeçalho identificando o grupo.

**O que NÃO faz**

- Não reabre decisão conceitual já aprovada (só incorpora o N03 como eu descrevi).
- Não pula normalização, mesmo atributo composto que "parece simples" tem que ser normalizado ou a denormalização justificada.
- Não inventa regra que não tá no conceitual.

**Pendências — decisões já tomadas, só executa**

- **A02 parcial** (pareamento foto retirada/devolução): trigger que valida na hora de concluir a Locacao.
- **A05 parcial** (cascata de estorno cross-tipo): CHECK em `cobrancas.cobranca_estornada_id`, só aponta pra cobrança do mesmo vínculo (mesma Locacao ou mesma Reserva), e só estorna cobrança que não seja estorno, pra não cascatear.
- **N01** (snapshot de tarifa + extensão): tabela de histórico `locacao_tarifa_aplicada` (1:N) com período (`dataInicio`, `dataFim`, `valorDiaria`, `valorKmExcedente`) no lugar dos dois atributos diretos da Locacao, OU mantém os atributos diretos e abre `locacao_extensao` (1:N) com nova tarifa. Escolhe a mais simples e justifica. **Eu prefiro a primeira**, porque fecha extensão e correção retroativa no mesmo mecanismo.
- **N03** (motorista rotativo): `locacao_condutor` obrigatória (mín. 1 condutor por locacao), `principal` BOOLEAN, `data_inicio_periodo`, `data_fim_periodo`.
- **N04–N09:** CHECK/trigger conforme couber; documenta cada um.

Me devolve no final um resumo de até 400 palavras: tabela gerada, decisão da herança de Cliente, como cada regra R01–R18 + N01–N09 foi materializada, e qualquer desvio do conceitual que tenha sido inevitável.

---

### A.2 — Segunda execução ("Iteração lógico+físico ALTOS")

> Corrige lógico e físico pra resolver **todos os 10 ALTOS** das revisões adversariais.

**Contexto**

Projeto em `/home/gupessanha/Documentos/REPOS/BigData/Trabalho_1/LLM/locadora-dw-parte1`.

Entrada:

- Enunciado: `docs/enunciado.md`
- Conceitual v2 aprovado: `conceitual/modelo-conceitual.md`
- Lógico atual: `logico/esquema-logico.md`
- Físico atual: `fisico/schema.sql`
- Dicionário atual: `dicionario/dicionario-dados.md`
- Revisão do lógico: `docs/revisao-logico.md`
- Revisão do físico: `docs/revisao-fisico.md`
- Grupo: `docs/grupo.md`

**Aprovei iterar nos 10 ALTOS.** Médio e baixo fica pra depois, como pendência documentada. Já deixo abaixo o _como_ resolver cada um, não reinterpreta os achados, só aplica.

**LÓGICO (6 ALTOS — `docs/revisao-logico.md`)**

- **ALTA-01 — Cor diferente entre lógico e conceitual.**
  Mantém `cor` em `veiculos` (como já tá no lógico) e corrige o conceitual. Põe uma nota em §6 "Decisões aplicadas nesta iteração" do `conceitual/modelo-conceitual.md` dizendo que M03 foi resolvido (cor agora é do Veiculo, saiu da lista de pendência). Move `cor` de `TipoVeiculo` (§2 entidade 7) pra `Veiculo` (§2 entidade 9). Tira M03 da §7.2.

- **ALTA-02 — PF/PJ sem totalidade e coerência declarativa.**
  Adiciona `tipo_pessoa` em `clientes_pf` e `clientes_pj` com CHECK fixo (`tipo_pessoa='PF'` e `tipo_pessoa='PJ'`, respectivamente). UNIQUE composto `(id_cliente, tipo_pessoa)` em `clientes`. FK composta `(cliente_id, tipo_pessoa) REFERENCES clientes(id_cliente, tipo_pessoa)` em cada subclasse. Trigger de totalidade `trg_cliente_totalidade` **DEFERRABLE INITIALLY DEFERRED** que exige: se `clientes.tipo_pessoa='PF'`, tem que ter linha em `clientes_pf` (idem PJ). Documenta em §6.3 do lógico e no físico.

- **ALTA-03 — Cobertura temporal de condutor tá opcional.**
  Torna **obrigatória** a cobertura de `[data_hora_retirada_real, data_hora_devolucao_real]` pela união dos períodos de `locacao_condutor` quando `locacoes.status='CONCLUIDA'`. Trigger `trg_locacao_condutor_cobertura_total` CONSTRAINT DEFERRABLE INITIALLY DEFERRED, dispara em INSERT/UPDATE/DELETE de `locacao_condutor` e em UPDATE de `locacoes.status`. Enquanto status='EM_ANDAMENTO', cobertura parcial pode. Remove aquela nota "(opcional, pendência N03 aceitável)" em §5.12.

- **ALTA-04 — `locacoes.reserva_id` com ON DELETE SET NULL.**
  Troca pra **ON DELETE RESTRICT**. Documenta em §6.1 do lógico e no DDL. Pra reserva cancelada, a ideia é soft-delete (coluna `cancelada_em` em `reservas`), se essa coluna não existir hoje, NÃO cria agora, só muda a política de FK. Soft-delete fica como pendência.

- **ALTA-05 — ON DELETE de `ocupacoes_vaga` tá inconsistente.**
  Troca as FKs de `ocupacoes_vaga` pra ON DELETE RESTRICT (`veiculo_id` e `vaga`). Documenta em §6.1.

- **ALTA-06 — Faltou mapear os 4 relatórios do §12 do enunciado.**
  Cria a "§8 Mapeamento para relatórios §12 do enunciado" no `logico/esquema-logico.md` com uma tabela (relatório → tabela/coluna fonte → esboço de SQL) cobrindo:
  - 12.a Controle de pátio (veículo por pátio/grupo/origem)
  - 12.b Controle das locações (locação ativa por grupo, tempo restante)
  - 12.c Controle de reservas (reserva por grupo/pátio/cidade origem/tempo pra retirada)
  - 12.d Grupos mais alugados × origem do cliente

  No físico, adiciona 2 views pra fechar as 4 (já tem 3 — confere quais cobrem quais relatórios e completa pra ter pelo menos 1 view por relatório). Registra no dicionário.

**FÍSICO (4 ALTOS — `docs/revisao-fisico.md`)**

- **ALTO-01 — R01 não checa categoria da CNH × tipo do veículo.**
  Dois caminhos: cria `categorias_cnh_por_tipo(tipo_veiculo_id, categoria_cnh, PRIMARY KEY (...))` OU adiciona `categoria_cnh_minima` em `tipos_veiculo`. Escolhe a mais simples e justifica. **Eu prefiro a tabela auxiliar** porque um tipo pode aceitar mais de uma categoria (AB, por exemplo), mas se você argumentar forte pela coluna única, aceito. Depois modifica `fn_cnh_valida_retirada` pra usar `v_cnh_categoria` e checar se a categoria do condutor principal bate com o tipo do veículo. Atualiza o dicionário.

- **ALTO-02 — N05 estornando contra `valor_total=0`.**
  Converte `trg_cobranca_estorno_valida` em CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED (dispara no COMMIT, quando o `valor_total` já foi recalculado pelo AFTER trigger). Guard contra reentrada: se for UPDATE e `NEW.tipo_cobranca=OLD.tipo_cobranca AND NEW.cobranca_estornada_id=OLD.cobranca_estornada_id`, sai sem checar. Documenta no dicionário e no lógico §6.3.

- **ALTO-03 — R14 não tem direção reversa (foto `VISTORIA_*` órfã).**
  Trigger novo `fn_foto_vistoria_requer_vinculo` AFTER INSERT OR UPDATE ON `fotos` DEFERRABLE INITIALLY DEFERRED: se `NEW.finalidade <> 'PROPAGANDA'`, exige EXISTS em `fotos_vistoria_locacao(foto_id=NEW.id_foto)`. Documenta.

- **ALTO-04 — `fotos_vistoria_locacao` sem amarração de `veiculo_id` coerente.**
  UNIQUE composto `uq_locacoes_id_veic UNIQUE(id_locacao, veiculo_id)` em `locacoes`. FK composta em `fotos_vistoria_locacao(locacao_id, veiculo_id) REFERENCES locacoes(id_locacao, veiculo_id)`. Se hoje `fotos_vistoria_locacao` não tem `veiculo_id`, adiciona (obrigatório, deriva de `fotos.veiculo_id`). Documenta.

**Entregáveis**

Atualiza `logico/esquema-logico.md` com:

- Correção estrutural (ALTA-01 a ALTA-05) nas seções relevantes.
- §8 nova com o mapeamento dos 4 relatórios (ALTA-06).
- Seção "Alterações desta iteração (v2 do lógico)" listando cada ALTA que foi tratada.

Atualiza `conceitual/modelo-conceitual.md` pontualmente (só ALTA-01: move `cor`, atualiza §6, tira M03 de pendência).

Atualiza `fisico/schema.sql` com:

- Patch pra ALTO-01 a ALTO-04 + mudança estrutural que vem de ALTA-02/03/04/05 (FK nova, UNIQUE novo, trigger novo).
- 2 views completando os 4 relatórios do §12.
- Cabeçalho do grupo não mexe.

Atualiza `dicionario/dicionario-dados.md` refletindo tabela/coluna/constraint/trigger/view nova.

**Não avança pro documentador.** Não reescreve arquivo do zero, edição incremental.

Me devolve no final um resumo de até 400 palavras mapeando cada ALTA/ALTO → mudança concreta e em qual arquivo/linha/objeto. Se resolver alguma pendência MÉDIA/BAIXA de bônus, lista também.
