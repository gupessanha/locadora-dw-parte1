# Elmasri & Navathe — Cap 10: Metodologia de Projeto de BD

**Fonte:** Elmasri, R.; Navathe, S. B. _Sistemas de Banco de Dados_. 7ª ed. Pearson, 2018. Capítulo 10.

**Relevante para o agente:** `modelador-conceitual`

**Tempo estimado de leitura:** ~30min

---

## 1. Conceitos-chave

Projeto de banco de dados é processo metodológico de transformar requisitos do mundo real em esquema implementado. Dividido em fases bem delimitadas.

### As seis fases canônicas

1. **Coleta e análise de requisitos**
   - Entrevistas com usuários, análise de documentação, observação de processos.
   - Saída: documento de requisitos (funcionais, de dados, não-funcionais).
   - Identifica: entidades candidatas, relacionamentos, regras de negócio, transações esperadas, volume previsto.

2. **Projeto conceitual**
   - Tradução dos requisitos em modelo independente de SGBD.
   - Ferramentas: ER, EER, UML, ORM.
   - Saída: diagrama conceitual + especificações textuais de transações.
   - Esta é a fase mais importante para comunicação com stakeholders.

3. **Escolha do SGBD**
   - Critérios: tipo (relacional, NoSQL, objeto-relacional), custo, suporte, integração, performance esperada, familiaridade da equipe.
   - Pode influenciar o projeto lógico (algumas modelagens são mais adequadas a certos SGBDs).

4. **Projeto lógico (mapeamento)**
   - Transformação do conceitual em esquema específico do modelo do SGBD escolhido.
   - Para SGBDs relacionais: aplicar os passos de mapeamento ER→Relacional (Cap 9).
   - Inclui: normalização até o nível desejado, definição de PKs, FKs, restrições.
   - Saída: esquema lógico (tabelas, colunas, chaves, constraints).

5. **Projeto físico**
   - Decisões de implementação: tipos de dados específicos, índices, particionamento, clusterização, storage parameters.
   - Considera padrões de acesso reais (quais consultas são frequentes, quais atualizações).
   - Saída: DDL executável.

6. **Implementação e ajuste (tuning)**
   - Carga inicial, teste com dados reais, monitoramento, ajuste de índices, reorganização.
   - Processo iterativo: tuning continua depois que o sistema está em produção.

### Estratégias de projeto conceitual

Quatro abordagens principais para construir o modelo conceitual:

- **Top-down:** começa com conceitos abstratos ("temos clientes, veículos, locações") e refina adicionando atributos e subdivisões. Bom para projetos novos onde a visão é clara.
- **Bottom-up:** começa de atributos individuais e os agrupa em entidades. Bom para engenharia reversa ou consolidação de dados existentes.
- **Inside-out:** começa com um conceito central e expande para os relacionados. Variante do top-down.
- **Mista:** divide o problema em módulos, usa top-down dentro de cada um, depois integra. Usada em projetos grandes.

### Integração de schemas

Quando múltiplos grupos modelam partes diferentes do mesmo sistema (ou quando se integra sistemas legados), surgem conflitos:

- **Conflitos de nome:** sinônimos (`Cliente` = `Locatário`) ou homônimos (`conta` = conta de banco ou conta de restaurante).
- **Conflitos de tipo:** mesmo conceito modelado como entidade em um lugar e atributo em outro.
- **Conflitos de domínio:** mesmo atributo com tipos diferentes (data como `DATE` vs. string).
- **Conflitos de restrição:** cardinalidades discordantes.
- **Conflitos estruturais:** hierarquia modelada de formas diferentes.

Processo de integração:

1. Pré-integração (alinhamento de terminologia).
2. Comparação (identificar correspondências e conflitos).
3. Conformação (resolver conflitos).
4. Mesclagem e reestruturação.

### Especificação de transações

Parte frequentemente subestimada do Cap 10: além do modelo estático de dados, especifique as **transações** principais que o sistema vai suportar. Isso:

- Valida o modelo (uma transação que não consegue ser expressa indica que faltou algo no modelo).
- Alimenta o projeto físico (frequência de acesso define índices).
- Alimenta o projeto de aplicação.

Para cada transação relevante:

- Nome
- Entrada (parâmetros)
- Saída (resultado)
- Tabelas acessadas e modo (leitura/escrita)
- Frequência esperada
- Condições de integridade que deve manter

### UML como alternativa ao ER

UML oferece diagramas de classe que podem substituir ER. Correspondências:

- **Classe** ≈ tipo de entidade
- **Atributo** ≈ atributo
- **Associação** ≈ relacionamento
- **Multiplicidade** ≈ cardinalidade
- **Generalização** ≈ especialização (sintaxe quase idêntica)
- **Classe de associação** ≈ entidade associativa
- **Agregação/composição** ≈ relacionamento com semântica de todo/parte

UML é mais expressiva (inclui métodos, interfaces) mas para modelagem puramente de dados tende a ser mais pesada. ER é tradicional em BD; UML é tradicional em engenharia de software. Ambas são aceitas academicamente.

## 2. Saídas formais de cada fase (aplicadas ao trabalho)

Para a Parte I do trabalho:

| Fase            | Artefato                                       | No repositório                    |
| --------------- | ---------------------------------------------- | --------------------------------- |
| Requisitos      | Descrição textual do sistema                   | `docs/relatorio-final.md` seção 2 |
| Conceitual      | MER/EER com justificativas                     | `conceitual/modelo-conceitual.md` |
| Escolha do SGBD | Justificativa (PostgreSQL, ANSI SQL:1999+)     | `docs/relatorio-final.md` seção 5 |
| Lógico          | Esquema relacional + mapeamento + normalização | `logico/esquema-logico.md`        |
| Físico          | DDL completo + índices + views + triggers      | `fisico/schema.sql`               |
| (Parte II)      | Modelo dimensional (estrela)                   | `docs/modelo-dimensional.md`      |

## 3. Regras de decisão

**Começar pelo conceitual ou pelo lógico?**
Sempre conceitual. Pular essa fase produz esquemas relacionais que refletem limitações do SGBD em vez da realidade do negócio.

**Quão detalhado fazer o conceitual?**
Detalhe suficiente para que um stakeholder não-técnico consiga validar a semântica. Se você mostrar o modelo para o dono da locadora e ele não conseguir entender o que está modelado, está técnico demais.

**ER ou UML para este trabalho?**
O enunciado aceita ambos ("MER, MER Estendido, ou MOO/UML"). ER/EER é a escolha tradicional de cursos de BD e tem mais ferramentas acadêmicas. UML é aceitável se seu grupo está mais familiarizado.

**Quando parar a análise de requisitos?**
Quando você identificar as entidades, relacionamentos e as principais transações. Análise de requisitos pode durar infinitamente — saiba parar quando o modelo conceitual é suficiente para cobrir os casos de uso.

**Modelo único ou modelos por subsistema?**
Para um trabalho acadêmico deste porte (cadastro, reserva, locação, pátio, cobrança), um modelo único unificado é melhor. Fragmentar em submodelos exigiria integração depois — overhead desnecessário.

**Top-down ou bottom-up para este projeto?**
Top-down. O enunciado já nomeia os 5 conceitos centrais (cliente, veículo, pátio, reserva, locação). Comece por eles e refine.

## 4. Armadilhas comuns

- **Pular a fase conceitual e ir direto para tabelas:** erro muito comum em equipes experientes com SQL mas sem disciplina de modelagem. Resultado: tabelas que refletem telas do sistema em vez do domínio.
- **Over-engineering de requisitos:** tentar modelar TUDO na primeira iteração. Melhor entregar um modelo cobrindo 80% do domínio e iterar.
- **Under-engineering:** modelar só o óbvio e deixar casos de borda para depois. "Depois" nunca vem e o modelo precisa ser refeito.
- **Não validar com usuário:** assumir que você entendeu o domínio sem confirmar. A especificação da locadora neste trabalho é detalhada, mas em projetos reais frequentemente é ambígua.
- **Escolher SGBD antes do conceitual:** decisões de SGBD vazam para o conceitual ("vamos usar MongoDB, então modelamos documentos"). Conceitual deve ser independente.
- **Ignorar transações:** só listar entidades sem pensar nas operações. Se "registrar devolução de veículo" não atravessa bem seu modelo, algo está errado.
- **Perfeccionismo na primeira passada:** não tente produzir o modelo final na primeira tentativa. Itere.
- **Modelar regras de interface em vez de domínio:** "o botão X faz Y" não é modelagem de dados. É comportamento da aplicação.

## 5. Aplicação ao projeto da locadora

### Requisitos extraídos do enunciado

**Entidades candidatas:**

- Cliente (com subtipos PF e PJ)
- Veículo (com grupo/categoria, prontuário, fotos)
- Pátio (com vagas)
- Reserva
- Locação
- Cobrança
- Condutor (quando distinto de Cliente PF)
- Grupo de Veículo
- Acessório/Característica
- Proteção Adicional

**Relacionamentos principais:**

- Cliente realiza Reserva
- Cliente realiza Locação (via Condutor se PJ)
- Veículo é alvo de Reserva
- Veículo é alugado em Locação
- Locação tem Pátio de saída e Pátio de chegada
- Veículo está em Pátio (atual)
- Locação gera Cobrança
- Locação contrata Proteções

**Regras de negócio notáveis:**

- Retirada e entrega podem ser em pátios diferentes (fundamento do projeto).
- PJ tem funcionários condutores individualizados.
- Reserva tem estado e pode virar locação, ser cancelada ou expirar.
- Locação tem dois conjuntos de datas: previstas e realizadas.
- Veículo tem histórico de locações e estado atual (pátio, disponibilidade).
- CNH do condutor deve estar válida na data da locação.
- Preço do grupo muda ao longo do tempo — locações históricas mantêm o valor cobrado.

**Transações principais:**

- `CadastrarCliente(dados)` — PF ou PJ.
- `CadastrarVeiculo(dados)` — na frota.
- `ConsultarDisponibilidade(grupo, periodo, patio_retirada)` — retorna veículos alugáveis.
- `CriarReserva(cliente, grupo/veiculo, periodo, patio_retirada, patio_devolucao)`.
- `ConfirmarReserva(id_reserva)`.
- `CancelarReserva(id_reserva, motivo)`.
- `IniciarLocacao(reserva ou walk-in, condutor, estado_veiculo_retirada)`.
- `RegistrarDevolucao(id_locacao, patio_chegada, estado_veiculo_devolucao)`.
- `GerarCobranca(id_locacao)`.
- `MovimentarVeiculo(id_veiculo, patio_destino)` — ajuste operacional.

**Volumes estimados (hipóteses para o relatório):**

- Dezenas de milhares de clientes.
- Centenas a alguns milhares de veículos por empresa.
- Milhares de locações/mês.
- Dezenas de milhares de reservas/ano.

Essas estimativas informam o projeto físico (escolha de índices, particionamento).

### Escolha do SGBD

Justificativas para PostgreSQL:

- ANSI SQL:1999+ bem suportado.
- Constraints declarativas completas (CHECK, UNIQUE, FK com ações referenciais, DOMAIN).
- Triggers em PL/pgSQL.
- Gratuito, multiplataforma, ecosistema acadêmico.
- Compatível com ferramentas de modelagem (ERWin, DBeaver, pgAdmin).

Menção: qualquer SGBD relacional sério (Oracle, SQL Server, MySQL/MariaDB) serviria. PostgreSQL é escolha pragmática.

## 6. Citação pronta

> ELMASRI, R.; NAVATHE, S. B. _Sistemas de Banco de Dados_. 7. ed. São Paulo: Pearson, 2018. Cap. 10, p. 340-372.
