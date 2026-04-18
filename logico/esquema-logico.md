# Esquema Lógico — OLTP da Locadora de Veículos

**Trabalho:** Avaliação 01 — Parte I — Modelagem de Data Warehouse
**Grupo (ver `docs/grupo.md`):**
- Gustavo Oliveira Pessanha da Silva — DRE 122051824
- André Vinícius Lobo Giron — DRE 122050404

**Artefato:** modelo lógico relacional derivado do conceitual v2 aprovado com ressalvas.
**Entrada:** `conceitual/modelo-conceitual.md` + ajuste N03 (condutor rotativo) incorporado.
**Método:** mapeamento ER→Relacional pelos 7 passos de Elmasri & Navathe, 7ª ed., cap. 9; normalização pelo cap. 14.

---

## 1. Resumo do mapeamento

| Conceitual (entidade/relacionamento) | Tabela(s) no lógico |
|---|---|
| Cliente (superclasse) | `clientes` (classe-por-tabela de superclasse) |
| ClientePF | `clientes_pf` (tabela dedicada de subclasse, FK→`clientes`) |
| ClientePJ | `clientes_pj` (tabela dedicada de subclasse, FK→`clientes`) |
| Condutor (forte, CPF natural) | `condutores` |
| ClientePF_eh_Condutor (1:1) | FK `clientes_pf.condutor_cpf` UNIQUE |
| ClientePJ_autoriza_Condutor (M:N) | `clientes_pj_autoriza_condutor` |
| Grupo | `grupos` |
| TarifaGrupo (fraca de Grupo) | `tarifas_grupo` |
| TipoVeiculo | `tipos_veiculo` |
| Acessorio | `acessorios` |
| TipoVeiculo_possui_Acessorio (M:N) | `tipos_veiculo_acessorios` |
| Veiculo | `veiculos` |
| Prontuario (fraca 1:1 de Veiculo) | `prontuarios` (PK = FK para veiculo) |
| ItemProntuario (fraca de Prontuario) | `itens_prontuario` |
| Foto (fraca de Veiculo) | `fotos` |
| Foto_vistoria_Locacao (M:N) | `fotos_vistoria_locacao` |
| Patio | `patios` |
| Vaga (fraca de Patio) | `vagas` |
| Veiculo_ocupa_Vaga (0,1)/(0,1) estado atual | `ocupacoes_vaga` (com UNIQUE veiculo e UNIQUE vaga) |
| Reserva | `reservas` |
| Reserva_realiza_Cliente + mira Grupo/Tipo/Veiculo + pátios | FKs em `reservas` |
| Locacao | `locacoes` |
| Locacao_firma_Cliente / envolve_Veiculo / pátios (4) | FKs em `locacoes` |
| Reserva_origina_Locacao (1:1 opcional) | FK UNIQUE `locacoes.reserva_id` |
| Condutor_dirige_Locacao (1:N via N03) | `locacao_condutor` (associativa) |
| ProtecaoAdicional | `protecoes_adicionais` |
| Locacao_contrata_ProtecaoAdicional (M:N) | `locacao_protecao` |
| Cobranca | `cobrancas` |
| Cobranca_cobra_Locacao XOR _Reserva | 2 FKs opcionais com CHECK XOR |
| Cobranca_estorna_Cobranca (auto) | FK `cobrancas.cobranca_estornada_id` |
| ItemCobranca (fraca de Cobranca) | `itens_cobranca` |

---

## 2. Passos de mapeamento aplicados (E&N cap. 9)

### Passo 1 — Entidades fortes

Viram tabelas com PK artificial SERIAL/IDENTITY (salvo `condutores`, onde CPF é PK natural):
`clientes`, `condutores`, `grupos`, `tipos_veiculo`, `acessorios`, `veiculos`, `patios`, `reservas`, `locacoes`, `protecoes_adicionais`, `cobrancas`.

Identificadores naturais (CPF, CNPJ, placa, chassi, renavam, numero_contrato, codigo de grupo, codigo de patio) preservados como UNIQUE, não como PK — exceto `condutores.cpf` que é PK natural porque é a chave semântica da entidade (§6.2.13 do conceitual). Demais usam SERIAL para isolar a integridade referencial de mudanças de chave natural (renavam pode ser corrigido, CPF de condutor não).

### Passo 2 — Entidades fracas

- `tarifas_grupo` — identificada por `grupos`. PK composta `(grupo_id, data_inicio_vigencia)`.
- `prontuarios` — 1:1 com `veiculos`. PK = FK `veiculo_id`.
- `itens_prontuario` — identificada por `prontuarios`. PK composta `(veiculo_id, data_registro)`.
- `fotos` — identificada por `veiculos`. PK `(veiculo_id, id_foto_local)`. *Observação:* o conceitual indica Foto fraca; mantido assim. N08 (pendência) mitigado via `ON DELETE RESTRICT` em `veiculos` e baixa lógica (`situacao='baixado'`) em vez de exclusão física.
- `vagas` — identificada por `patios`. PK composta `(patio_id, codigo_alfanumerico)`.
- `itens_cobranca` — identificada por `cobrancas`. PK composta `(cobranca_id, numero_item)`.

### Passo 3 — Relacionamentos binários 1:1

- **ClientePF_eh_Condutor**: materializado como FK UNIQUE `clientes_pf.condutor_cpf` referenciando `condutores.cpf`. A subclasse ClientePF é quem recebe a FK porque a participação é total do lado de ClientePF (todo PF é condutor) mas parcial do lado de Condutor (condutor pode ser só funcionário PJ).
- **Veiculo_possui_Prontuario**: FK = PK em `prontuarios`. Veiculo é o referenciado; Prontuario herda a PK do Veiculo (E&N cap. 9 passo 2 combinado com passo 3).
- **Reserva_origina_Locacao**: FK UNIQUE `locacoes.reserva_id` referenciando `reservas.id_reserva`. Lado Locacao recebe a FK porque tem participação total em muitos cenários (a Locacao canônica vem de uma Reserva), enquanto Reserva pode não gerar Locacao.

### Passo 4 — Relacionamentos binários 1:N

FK do lado N, referenciando o lado 1:

- `clientes_pf.cliente_id` → `clientes.id_cliente` (participação total PF→Cliente)
- `clientes_pj.cliente_id` → `clientes.id_cliente`
- `veiculos.tipo_veiculo_id` → `tipos_veiculo.id_tipo_veiculo`
- `tipos_veiculo.grupo_id` → `grupos.id_grupo`
- `veiculos.patio_origem_id` → `patios.id_patio`
- `reservas.cliente_id` → `clientes.id_cliente`
- `reservas.grupo_id` → `grupos.id_grupo`
- `reservas.tipo_veiculo_id` → `tipos_veiculo.id_tipo_veiculo` (nullable)
- `reservas.veiculo_id` → `veiculos.id_veiculo` (nullable)
- `reservas.patio_retirada_prevista_id` → `patios.id_patio`
- `reservas.patio_entrega_prevista_id` → `patios.id_patio`
- `locacoes.cliente_id` → `clientes.id_cliente`
- `locacoes.veiculo_id` → `veiculos.id_veiculo`
- `locacoes.patio_retirada_prevista_id` → `patios.id_patio`
- `locacoes.patio_retirada_real_id` → `patios.id_patio` (nullable)
- `locacoes.patio_entrega_prevista_id` → `patios.id_patio`
- `locacoes.patio_entrega_real_id` → `patios.id_patio` (nullable)
- `cobrancas.locacao_id` → `locacoes.id_locacao` (nullable, XOR com reserva_id)
- `cobrancas.reserva_id` → `reservas.id_reserva` (nullable, XOR com locacao_id)
- `cobrancas.cobranca_estornada_id` → `cobrancas.id_cobranca` (auto, nullable)

### Passo 5 — Relacionamentos binários M:N

Cada M:N vira tabela associativa com PK composta pelas duas FKs (salvo quando atributos próprios sugerem PK surrogada):

- `clientes_pj_autoriza_condutor` — PK `(cliente_pj_id, condutor_cpf)`; atributos `data_autorizacao`, `data_revogacao`, `ativo`.
- `tipos_veiculo_acessorios` — PK `(tipo_veiculo_id, acessorio_id)`; atributo `observacao`.
- `locacao_protecao` — PK `(locacao_id, protecao_id)`; atributos `valor_diaria_cobrada`, `quantidade_dias`.
- `fotos_vistoria_locacao` — PK `(veiculo_id, id_foto_local, locacao_id)`.
- **`locacao_condutor`** (N03) — PK composta `(locacao_id, condutor_cpf, data_inicio_periodo)`; atributos `data_fim_periodo`, `principal`.

### Passo 6 — Atributos multivalorados

- `Cliente.telefone` **{MV}** → tabela `clientes_telefones` (PK `(cliente_id, telefone)`).
- `endereco` **{C}** → *não* virou tabela: tratado como conjunto de colunas atômicas em `clientes` (`end_logradouro`, `end_numero`, `end_complemento`, `end_bairro`, `end_cidade`, `end_uf`, `end_cep`) e idem em `patios`. Justificativa: o conceitual declarou endereço como atributo composto simples (1FN por decomposição); promover a entidade só se justifica se houver múltiplos endereços — cenário não previsto em §7.3 do conceitual.

### Passo 7 — Relacionamentos n-ários

Não há relacionamentos estritamente n-ários no conceitual. O caso mais "n-ário-like" é **Reserva mira (Grupo, TipoVeiculo, Veiculo)**, mas o conceitual modela isso como três relacionamentos binários distintos, o que no lógico vira três FKs em `reservas`. A consistência triádica é materializada via CHECK/trigger (R04).

### Passo 8 — Especialização/Generalização (Cliente → {PF, PJ})

**Estratégia escolhida: classe-por-subclasse (3 tabelas, opção 8B de E&N cap. 9).**

- `clientes` — superclasse com atributos comuns e discriminador `tipo_pessoa`.
- `clientes_pf` — subclasse PF, FK→clientes com UNIQUE (1:1), atributos específicos PF.
- `clientes_pj` — subclasse PJ, idem.

**Por que não 8A (tabela única com todos os atributos + discriminador):** geraria ~6 colunas com NOT NULL condicional ao discriminador (CPF obrigatório se PF, CNPJ obrigatório se PJ) — CHECKs complexos e muitos NULLs estruturais. A especialização é total e disjunta, mas os atributos divergem o bastante para compensar duas tabelas.

**Por que não 8C (tabela por subclasse concreta, sem superclasse):** perderíamos o identificador único `id_cliente` que é referenciado por `reservas`, `locacoes`, `cobrancas` — precisaria de dois conjuntos de FKs ou união de chaves. Totalmente impraticável.

**Por que não 8D (abordagem de múltiplas heranças):** inaplicável (especialização disjunta simples).

Referência: E&N cap. 9, seção 9.2 "Mapeando especialização e generalização" (opções 8A–8D).

---

## 3. Esquema relacional (notação textual)

Legenda: **negrito** = PK; → = FK; (U) = UNIQUE; (N) = nullable.

```
clientes(id_cliente, tipo_pessoa {PF, PJ}, nome_razao_social, email(U), data_cadastro,
         cidade_origem, end_logradouro, end_numero, end_complemento(N), end_bairro,
         end_cidade, end_uf, end_cep)
         [UNIQUE composto (id_cliente, tipo_pessoa) — referenciado por subclasses; ALTA-02]

clientes_telefones(cliente_id→clientes, telefone)  [PK composta]

clientes_pf(cliente_id→clientes (U), tipo_pessoa={'PF'},
            cpf(U), rg(N), data_nascimento, sexo(N),
            condutor_cpf→condutores (U))
            [FK composta (cliente_id, tipo_pessoa)→clientes(id_cliente, tipo_pessoa) — ALTA-02]

clientes_pj(cliente_id→clientes (U), tipo_pessoa={'PJ'},
            cnpj(U), inscricao_estadual(N), nome_fantasia(N), responsavel_contrato)
            [FK composta (cliente_id, tipo_pessoa)→clientes(id_cliente, tipo_pessoa) — ALTA-02]

condutores(cpf, nome, cnh_numero(U), cnh_categoria, cnh_data_expiracao,
           cnh_orgao_emissor, data_nascimento, ativo)

clientes_pj_autoriza_condutor(cliente_pj_id→clientes_pj, condutor_cpf→condutores,
                              data_autorizacao, data_revogacao(N), ativo)
                              [PK composta]

grupos(id_grupo, codigo(U), nome, descricao, franquia_km_diaria, classe_luxo)

tarifas_grupo(grupo_id→grupos, data_inicio_vigencia, data_fim_vigencia(N),
              valor_diaria, valor_km_excedente)
             [PK composta (grupo_id, data_inicio_vigencia)]

tipos_veiculo(id_tipo_veiculo, grupo_id→grupos, marca, modelo, versao, ano_modelo,
              mecanizacao {MANUAL, AUTOMATICA}, tem_ar_condicionado, tem_cadeirinha,
              tem_bebe_conforto, adaptado_cadeirante, numero_portas,
              capacidade_passageiros, dim_comprimento, dim_largura, dim_altura,
              dim_porta_malas)

acessorios(id_acessorio, nome(U), descricao(N))

tipos_veiculo_acessorios(tipo_veiculo_id→tipos_veiculo, acessorio_id→acessorios,
                         observacao(N))  [PK composta]

veiculos(id_veiculo, tipo_veiculo_id→tipos_veiculo, patio_origem_id→patios,
         placa(U), chassi(U), renavam(U), cor, ano_fabricacao, km_atual,
         data_aquisicao, situacao {DISPONIVEL, ALUGADO, MANUTENCAO, RESERVADO, BAIXADO})

prontuarios(veiculo_id→veiculos,  -- PK = FK
            data_abertura, observacoes_gerais(N))

itens_prontuario(veiculo_id→prontuarios, data_registro,
                 tipo_evento, descricao, km_no_evento(N), pressao_pneus(N),
                 nivel_oleo(N), estado_conservacao(N), responsavel(N))
                [PK composta (veiculo_id, data_registro)]

fotos(veiculo_id→veiculos, id_foto_local, url, finalidade
      {PROPAGANDA, VISTORIA_RETIRADA, VISTORIA_DEVOLUCAO, AVARIA_REPORTADA},
      data_captura, legenda(N))
     [PK composta]

patios(id_patio, codigo(U), nome, tipo {PROPRIO, PARCEIRO}, empresa_operadora,
       end_logradouro, end_numero, end_complemento(N), end_bairro, end_cidade,
       end_uf, end_cep, capacidade_vagas)

vagas(patio_id→patios, codigo_alfanumerico, setor(N), coberta,
      status {LIVRE, OCUPADA, BLOQUEADA})
     [PK composta]

ocupacoes_vaga(veiculo_id→veiculos (U),
               patio_id, codigo_vaga,  -- FK composta → vagas
               desde_quando)
              [PK = veiculo_id; UNIQUE (patio_id, codigo_vaga) — garante R06]

reservas(id_reserva, cliente_id→clientes, grupo_id→grupos,
         tipo_veiculo_id→tipos_veiculo (N), veiculo_id→veiculos (N),
         patio_retirada_prevista_id→patios, patio_entrega_prevista_id→patios,
         data_hora_reserva, data_hora_retirada_prevista, data_hora_devolucao_prevista,
         estado {EM_ANALISE, CONFIRMADA, EM_FILA_ESPERA, CANCELADA, NO_SHOW,
                 EXPIRADA, CONCRETIZADA},
         posicao_fila(N), canal, observacoes(N))

locacoes(id_locacao, numero_contrato(U), reserva_id→reservas (U, N),
         cliente_id→clientes, veiculo_id→veiculos,
         patio_retirada_prevista_id→patios,
         patio_retirada_real_id→patios (N),
         patio_entrega_prevista_id→patios,
         patio_entrega_real_id→patios (N),
         data_hora_retirada_prevista, data_hora_devolucao_prevista,
         data_hora_retirada_real(N), data_hora_devolucao_real(N),
         km_saida(N), km_chegada(N),
         nivel_combustivel_saida(N) {0_8..8_8},
         nivel_combustivel_chegada(N) {0_8..8_8},
         politica_combustivel {CHEIO_CHEIO, CHEIO_QUALQUER, QUALQUER_QUALQUER},
         valor_diaria_aplicada, valor_km_excedente_aplicado,
         estado_entrega(N), estado_devolucao(N),
         observacoes_retirada(N), observacoes_devolucao(N),
         status {EM_ABERTO, EM_ANDAMENTO, CONCLUIDA, CANCELADA_APOS_RETIRADA},
         cnh_validada_em(N), cnh_validade_na_retirada(N))

locacao_condutor(locacao_id→locacoes, condutor_cpf→condutores,
                 data_inicio_periodo, data_fim_periodo(N), principal)
                [PK composta (locacao_id, condutor_cpf, data_inicio_periodo)]

protecoes_adicionais(id_protecao, nome(U), descricao, valor_diaria, franquia)

locacao_protecao(locacao_id→locacoes, protecao_id→protecoes_adicionais,
                 valor_diaria_cobrada, quantidade_dias)
                [PK composta]

fotos_vistoria_locacao(veiculo_id, id_foto_local, locacao_id→locacoes)
                      [FK composta (veiculo_id, id_foto_local) → fotos;
                       FK composta (locacao_id, veiculo_id) → locacoes(id_locacao, veiculo_id) — ALTO-04;
                       PK composta todos os três]

cobrancas(id_cobranca, locacao_id→locacoes (N), reserva_id→reservas (N),
          cobranca_estornada_id→cobrancas (N),
          data_emissao, tipo_cobranca {INICIAL, AJUSTE_FINAL, NO_SHOW,
                                       CANCELAMENTO, ESTORNO, AVULSA},
          valor_total, status {PENDENTE, PAGA, PARCIAL, CANCELADA, ESTORNADA})

itens_cobranca(cobranca_id→cobrancas, numero_item,
               descricao, tipo_lancamento, quantidade, valor_unitario, valor_total)
              [PK composta]
```

---

## 4. Diagrama Mermaid do esquema lógico

> Nota: este diagrama é ilustrativo; a fonte normativa é a seção 3 acima e o DDL em `fisico/schema.sql`.

```mermaid
erDiagram
    clientes ||--o| clientes_pf : especializa
    clientes ||--o| clientes_pj : especializa
    clientes ||--o{ clientes_telefones : possui
    clientes_pf }o--|| condutores : "eh (1:1)"
    clientes_pj ||--o{ clientes_pj_autoriza_condutor : autoriza
    condutores ||--o{ clientes_pj_autoriza_condutor : autorizado_por
    clientes ||--o{ reservas : realiza
    clientes ||--o{ locacoes : firma
    condutores ||--o{ locacao_condutor : dirige
    locacoes ||--|{ locacao_condutor : tem_condutor
    grupos ||--|{ tarifas_grupo : vigencias
    grupos ||--o{ tipos_veiculo : classifica
    tipos_veiculo ||--o{ tipos_veiculo_acessorios : possui
    acessorios ||--o{ tipos_veiculo_acessorios : aparece_em
    tipos_veiculo ||--o{ veiculos : tipo_de
    patios ||--o{ veiculos : origem_de
    veiculos ||--|| prontuarios : possui
    prontuarios ||--o{ itens_prontuario : registra
    veiculos ||--o{ fotos : possui
    fotos ||--o{ fotos_vistoria_locacao : vistoria_em
    locacoes ||--o{ fotos_vistoria_locacao : vistoriada_por
    patios ||--|{ vagas : contem
    veiculos ||--o| ocupacoes_vaga : ocupa
    vagas ||--o| ocupacoes_vaga : ocupada_por
    grupos ||--o{ reservas : alvo
    tipos_veiculo ||--o{ reservas : alvo_opcional
    veiculos ||--o{ reservas : alvo_opcional
    patios ||--o{ reservas : retirada_prev
    patios ||--o{ reservas : entrega_prev
    reservas |o--o| locacoes : origina
    veiculos ||--o{ locacoes : alugado_em
    patios ||--o{ locacoes : "retirada/entrega prev/real"
    locacoes ||--o{ locacao_protecao : contrata
    protecoes_adicionais ||--o{ locacao_protecao : oferta
    locacoes ||--o{ cobrancas : gera
    reservas ||--o{ cobrancas : gera
    cobrancas ||--o{ cobrancas : estorna
    cobrancas ||--|{ itens_cobranca : contem
```

---

## 5. Análise de normalização

Para cada tabela não-trivialmente 3FN, listo dependências funcionais (DFs) e a forma normal atingida. Tabelas associativas triviais (duas FKs) estão em BCNF por construção e foram omitidas da discussão detalhada.

### 5.1 `clientes`

- DFs: `id_cliente → {tipo_pessoa, nome_razao_social, email, data_cadastro, cidade_origem, end_*}`
- `email → id_cliente` (UNIQUE)
- 1FN: sim (atributos atômicos após decompor endereço).
- 2FN/3FN/BCNF: PK simples; todo atributo não-chave depende funcionalmente da PK apenas. **BCNF.**

### 5.1.1 Integridade da especialização (ALTA-02)

A especialização PF/PJ é total e disjunta. Para impô-la declarativamente, aplicamos três mecanismos complementares:

1. **Discriminador replicado nas subclasses com CHECK fixo:** `clientes_pf.tipo_pessoa` com `CHECK (tipo_pessoa='PF')`, idem para PJ com `'PJ'`.
2. **FK composta com UNIQUE composto na superclasse:** `clientes(id_cliente, tipo_pessoa)` tem UNIQUE composto `uq_clientes_id_tipo`. As subclasses referenciam `(cliente_id, tipo_pessoa) → clientes(id_cliente, tipo_pessoa)` — assim, um cliente com `tipo_pessoa='PF'` não consegue ser referenciado por `clientes_pj`.
3. **Trigger de totalidade** `trg_cliente_totalidade` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED) dispara no commit: se `clientes.tipo_pessoa='PF'`, exige EXISTS em `clientes_pf` com mesmo `cliente_id`; idem para PJ.

Esse triplo reforça que (i) todo cliente esteja em exatamente uma subclasse (totalidade) e (ii) o discriminador reflita fielmente a subclasse (coerência). Ref.: E&N cap. 9.2, cláusula de totalidade em mapeamento 8B.

---

### 5.2 `clientes_pf`

- DFs: `cliente_id → {cpf, rg, data_nascimento, sexo, condutor_cpf}`
- `cpf → cliente_id` (UNIQUE)
- `condutor_cpf → cliente_id` (UNIQUE)
- 1FN–3FN: sim. **BCNF** — todas as DFs têm LHS que é superchave.

### 5.3 `condutores`

- DFs: `cpf → {nome, cnh_numero, cnh_categoria, cnh_data_expiracao, cnh_orgao_emissor, data_nascimento, ativo}`
- `cnh_numero → cpf` (UNIQUE)
- **BCNF.**
- Observação: os 4 atributos de CNH poderiam ser extraídos em uma tabela `cnhs` se um condutor pudesse ter mais de uma CNH no tempo (histórico). Hoje o conceitual trata CNH como atributo composto simples da pessoa; manter em `condutores` é normal (um-para-um). Evolução futura opcional.

### 5.4 `tipos_veiculo`

- DFs: `id_tipo_veiculo → {grupo_id, marca, modelo, versao, ano_modelo, mecanizacao, ...}`
- DF candidata: `{marca, modelo, versao, ano_modelo, mecanizacao, numero_portas, capacidade_passageiros}` pode ser chave alternativa — discutível, mas dada a heterogeneidade de versões e trims de montadoras, preferimos não declarar UNIQUE composta. Nota em §6.
- **3FN** (BCNF também, se considerarmos apenas a DF principal).

### 5.5 `veiculos`

- DFs: `id_veiculo → {tipo_veiculo_id, patio_origem_id, placa, chassi, renavam, cor, ...}`
- `placa → id_veiculo`, `chassi → id_veiculo`, `renavam → id_veiculo` (UNIQUE)
- **BCNF.**
- **Decisão de desnormalização (nenhuma aqui):** `grupo_id` NÃO é replicado em `veiculos` — ele é derivável via `tipos_veiculo.grupo_id`. A regra R04 (consistência Grupo↔Tipo↔Veiculo na Reserva) é materializada por trigger, não por FK composta, para não propagar denormalização.

### 5.6 `reservas`

- DFs: `id_reserva → {cliente_id, grupo_id, tipo_veiculo_id, veiculo_id, patio_*, data_hora_*, estado, posicao_fila, canal, observacoes}`
- **Atenção à DF transitiva:** `veiculo_id → tipo_veiculo_id → grupo_id`. Em teoria, armazenar `grupo_id` em `reservas` viola 3FN se `veiculo_id` é informado (transitividade via `tipos_veiculo`). **Decisão deliberada de manter:** o conceitual (§6.2.17, A07) é explícito que os três apontamentos refletem a intenção declarada do cliente — manter Grupo mesmo sabendo Veiculo exige que a intenção seja preservada. Isso é **denormalização intencional com justificativa de negócio**, análoga a "histórico de preço". R04 materializa a regra de consistência.
- Se estivéssemos em 3FN estrita, `grupo_id` seria derivado de `tipo_veiculo_id` quando presente. Mas Reserva pode ter apenas Grupo (sem TipoVeiculo nem Veiculo) — então `grupo_id` é obrigatório, e a denormalização vira necessidade estrutural.
- **Forma normal atingida: 2FN** (BCNF falha pela DF transitiva `veiculo_id → grupo_id` quando ambos preenchidos).

### 5.7 `locacoes`

- DFs: `id_locacao → {todos os demais atributos}`
- `numero_contrato → id_locacao` (UNIQUE).
- `reserva_id → id_locacao` (UNIQUE, quando não-nulo).
- **Decisão de desnormalização crítica:** `valor_diaria_aplicada` e `valor_km_excedente_aplicado` são **snapshots da tarifa vigente no momento da assinatura** (A01 do conceitual, R16). Em 3FN estrita, esses valores deveriam ser recuperados via join em `tarifas_grupo` usando `veiculo_id → tipo_veiculo_id → grupo_id` + `data_hora_retirada_prevista ∈ [data_inicio_vigencia, data_fim_vigencia]`. Mas o conceitual decidiu **congelar** a tarifa para imunizar contra edições retroativas. **Denormalização justificada — preserva histórico de preço.**
- Outra potencial transitividade: `veiculo_id → tipo_veiculo_id → grupo_id`. `grupo_id` não é armazenado em `locacoes`, é derivável — seguimos 3FN nesse ponto.
- `patio_retirada_*`, `patio_entrega_*`: quatro FKs desdobradas (A04). Não há transitividade; cada uma denota papel distinto. BCNF sob a visão "pátio é pátio, papéis são relacionamentos".
- **Forma normal atingida: 3FN** (BCNF quase, exceto pela denormalização de tarifa aplicada, que é proposital).

### 5.8 `cobrancas`

- DFs: `id_cobranca → {locacao_id, reserva_id, cobranca_estornada_id, data_emissao, tipo_cobranca, valor_total, status}`.
- `valor_total` é derivado (soma de `itens_cobranca.valor_total`). **Atributo derivado mantido** por performance e auditoria — vira trigger que recalcula em INSERT/UPDATE/DELETE de `itens_cobranca`. Denormalização documentada.
- **3FN**.

### 5.9 `itens_cobranca`

- DFs: `(cobranca_id, numero_item) → {descricao, tipo_lancamento, quantidade, valor_unitario, valor_total}`.
- `valor_total = quantidade * valor_unitario` — atributo derivado. Mantido por praticidade de consulta; podemos materializá-lo como `GENERATED ALWAYS AS ... STORED` em PostgreSQL, o que resolve a pureza 3FN trazendo a derivação para o nível DDL.
- **3FN / BCNF** sob interpretação com coluna gerada.

### 5.10 `tarifas_grupo`

- DFs: `(grupo_id, data_inicio_vigencia) → {data_fim_vigencia, valor_diaria, valor_km_excedente}`.
- **BCNF**.
- Restrição R09 (não-sobreposição de vigências) é semântica e vai para trigger/EXCLUDE constraint.

### 5.11 `ocupacoes_vaga`

- DFs: `veiculo_id → (patio_id, codigo_vaga, desde_quando)`
- `(patio_id, codigo_vaga) → veiculo_id` (UNIQUE — R06).
- Duas superchaves. **BCNF**.

### 5.12 `locacao_condutor` (N03)

- DFs: `(locacao_id, condutor_cpf, data_inicio_periodo) → (data_fim_periodo, principal)`.
- **BCNF**.
- Regras adicionais (trigger): no máximo um `principal=TRUE` por locacao; `data_fim_periodo > data_inicio_periodo`; períodos não se sobrepõem para o MESMO condutor na MESMA locacao; **união dos períodos cobre `[data_hora_retirada_real, data_hora_devolucao_real]` obrigatoriamente quando `status='CONCLUIDA'`** (trigger `trg_locacao_condutor_cobertura_total`, CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED). Enquanto `status='EM_ANDAMENTO'`, cobertura parcial é aceita.

### 5.13 Visão geral

Todas as tabelas estão em **3FN ou superior**. Desnormalizações deliberadas e documentadas:
1. `reservas.grupo_id` replicado mesmo quando derivável de `veiculo_id` → **preserva intenção declarada** (A07/R04).
2. `locacoes.valor_diaria_aplicada` / `valor_km_excedente_aplicado` → **histórico de preço** (A01/R16).
3. `cobrancas.valor_total` → **atributo derivado** com trigger.
4. `itens_cobranca.valor_total` → **coluna gerada** (DDL).

---

## 6. Restrições de integridade e ações referenciais

### 6.1 Ações referenciais (ON DELETE / ON UPDATE)

Política conservadora — `RESTRICT` por padrão, `CASCADE` só em dependências de fraca-forte, `SET NULL` apenas em FKs opcionais histórico-não-destrutivas.

| FK | ON DELETE | ON UPDATE | Justificativa |
|---|---|---|---|
| `clientes_pf.cliente_id → clientes` | CASCADE | CASCADE | Identificador de subclasse: soft-delete em `clientes` propaga. |
| `clientes_pj.cliente_id → clientes` | CASCADE | CASCADE | idem. |
| `clientes_pf.condutor_cpf → condutores` | RESTRICT | CASCADE | Preserva vínculo PF↔Condutor; não apagar condutor sem tratar PF. |
| `reservas.cliente_id → clientes` | RESTRICT | CASCADE | Histórico comercial. |
| `locacoes.cliente_id → clientes` | RESTRICT | CASCADE | Contrato legal imutável. |
| `locacoes.veiculo_id → veiculos` | RESTRICT | CASCADE | Preservar histórico; baixa = `situacao='BAIXADO'`. |
| `locacoes.reserva_id → reservas` | RESTRICT | CASCADE | Encadeamento N01 preservado (extensões referenciam reserva original); cancelamento via soft-delete (pendência). |
| `veiculos.tipo_veiculo_id → tipos_veiculo` | RESTRICT | CASCADE | Tipo é catálogo — não deletável se usado. |
| `veiculos.patio_origem_id → patios` | RESTRICT | CASCADE | Pátio de origem é atributo histórico. |
| `fotos.veiculo_id → veiculos` | RESTRICT | CASCADE | N08: proteção de evidência. |
| `prontuarios.veiculo_id → veiculos` | RESTRICT | CASCADE | idem. |
| `itens_prontuario.veiculo_id → prontuarios` | CASCADE | CASCADE | Fraca-forte. |
| `itens_cobranca.cobranca_id → cobrancas` | CASCADE | CASCADE | Fraca-forte. |
| `tarifas_grupo.grupo_id → grupos` | CASCADE | CASCADE | Fraca-forte. |
| `vagas.patio_id → patios` | CASCADE | CASCADE | Fraca-forte. |
| `locacao_condutor.*` | CASCADE em locacao_id; RESTRICT em condutor_cpf | CASCADE | Condutor referenciado não pode sumir. |
| `cobrancas.locacao_id → locacoes` | RESTRICT | CASCADE | Financeiro. |
| `cobrancas.reserva_id → reservas` | RESTRICT | CASCADE | Financeiro. |
| `cobrancas.cobranca_estornada_id → cobrancas` | RESTRICT | CASCADE | Auto-referência; não destruir origem. |
| `ocupacoes_vaga.*` | RESTRICT | CASCADE | Alinhado ao RESTRICT em `veiculos`; baixa lógica via `situacao='BAIXADO'` + liberação explícita da vaga. |
| `locacao_protecao.*` | CASCADE em locacao; RESTRICT em protecao | CASCADE | Preservar catálogo. |
| `fotos_vistoria_locacao.*` | CASCADE em locacao; RESTRICT em foto | CASCADE | N08: foto fica, vínculo some. |

### 6.2 CHECKs declarativas (regras R01–R18 + N01–N09 onde aplicáveis)

| ID | Regra | Mecanismo |
|---|---|---|
| R07 | `patios.tipo ∈ {PROPRIO, PARCEIRO}` | CHECK ou ENUM. |
| R08 | Todas as enumerações declaradas em §2 do conceitual | ENUM (PostgreSQL) ou CHECK IN. |
| R10 | `devolucao_prevista > retirada_prevista`; `devolucao_real > retirada_real` (quando ambos preenchidos) | CHECK em `reservas` e `locacoes`. |
| R11 | `km_chegada >= km_saida` em `locacoes` (quando ambos preenchidos) | CHECK. |
| R12 | `cobrancas`: `(locacao_id IS NOT NULL) <> (reserva_id IS NOT NULL)` | CHECK XOR. |
| R13 | `locacoes.numero_contrato` UNIQUE | UNIQUE constraint. |
| R15 | `tipo_cobranca = ESTORNO` ⇒ `cobranca_estornada_id IS NOT NULL`; demais tipos ⇒ `IS NULL` | CHECK condicional. |
| N06 | `politica_combustivel = CHEIO_CHEIO` ⇒ `nivel_combustivel_saida = '8_8'` | CHECK condicional. |
| — | `valor_total >= 0` em `cobrancas` e `itens_cobranca` | CHECK. |
| — | `quantidade > 0` em `itens_cobranca` | CHECK. |

### 6.3 Regras via trigger (CHECK declarativa não basta)

| ID | Regra | Trigger |
|---|---|---|
| R01 | Condutor da Locacao com CNH válida em `data_hora_retirada_real` e categoria compatível com TipoVeiculo do veiculo | `trg_valida_condutor_locacao` (BEFORE INSERT/UPDATE em `locacao_condutor` e em `locacoes` quando muda o veiculo) |
| R02 | Não-sobreposição de locações por veículo — intervalos `[retirada_real, devolucao_real]` | `trg_locacao_sem_sobreposicao` (BEFORE INS/UPD em `locacoes`) |
| R03 | Não-sobreposição de reservas CONFIRMADA por veículo específico | `trg_reserva_sem_sobreposicao` |
| R04 | Consistência Grupo ↔ TipoVeiculo ↔ Veiculo na Reserva | `trg_reserva_consistencia_grupo_tipo_veiculo` |
| R06 | Vaga com ≤1 veículo | UNIQUE em `ocupacoes_vaga` (declarativo, sem trigger). |
| R09 | Não-sobreposição de vigências de `tarifas_grupo` | `trg_tarifa_sem_sobreposicao` (ou `EXCLUDE` constraint PostgreSQL). |
| R14 | Foto com finalidade de vistoria/avaria DEVE participar de `fotos_vistoria_locacao`; finalidade=propaganda NÃO PODE | `trg_foto_finalidade_vinculo` |
| R17 | Condutor de Locacao quando Cliente PF = próprio; quando PJ = condutor autorizado ativo | `trg_locacao_condutor_autorizado` |
| R18 | `foto.data_captura >= locacao.data_hora_retirada_real` para vistoria_retirada; idem devolução | `trg_foto_data_coerente` |
| N02 | Locacao com `status=CONCLUIDA` deve ter >=1 foto de `VISTORIA_RETIRADA` E >=1 de `VISTORIA_DEVOLUCAO` vinculada | `trg_locacao_concluida_exige_fotos` |
| N03 | `locacao_condutor`: no máximo UM `principal=TRUE` por locacao; >=1 registro por locacao | `trg_locacao_tem_condutor` + `trg_locacao_condutor_unico_principal` |
| N04 | Coerência `status × pátios reais × timestamps reais` (tabela em §N04 do revisor v2) | `trg_locacao_coerencia_status` |
| N05 | Estorno: alvo com status em {PAGA, PARCIAL}; soma dos estornos <= valor original; não re-estornar | `trg_cobranca_estorno_valido` |
| N06 | Estorno no mesmo alvo (Locacao XOR Reserva) que a cobrança estornada | `trg_cobranca_estorno_mesmo_alvo` |
| — | `cobrancas.valor_total = SUM(itens_cobranca.valor_total)` | `trg_cobranca_total` (trigger em `itens_cobranca`) |

| ALTA-02 | Totalidade da especialização Cliente → {PF, PJ} (todo cliente PF tem linha em `clientes_pf`; idem PJ) | `trg_cliente_totalidade` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED) |
| ALTA-03 | Cobertura temporal total de condutores quando `locacoes.status='CONCLUIDA'`: união dos períodos de `locacao_condutor` cobre `[data_hora_retirada_real, data_hora_devolucao_real]` | `trg_locacao_condutor_cobertura_total` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED) |
| ALTO-01 | Categoria CNH do condutor principal compatível com `tipos_veiculo.categoria_cnh_minima` do veículo da locação | Extensão de `fn_cnh_valida_retirada` + nova coluna `categoria_cnh_minima` em `tipos_veiculo` |
| ALTO-02 | Estorno avaliado contra `valor_total` já recalculado (resolve corrida com AFTER de `itens_cobranca`); sem re-entrada em UPDATE-eco | `trg_cobranca_estorno_valida` convertido para CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED + guard de re-entrada |
| ALTO-03 | Foto com `finalidade<>'PROPAGANDA'` precisa ter vínculo em `fotos_vistoria_locacao` (direção reversa de R14) | `trg_foto_vistoria_requer_vinculo` (CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED em `fotos`) |
| ALTO-04 | Foto de vistoria e Locacao referem-se ao MESMO veículo | FK composta `fotos_vistoria_locacao(locacao_id, veiculo_id) → locacoes(id_locacao, veiculo_id)` + UNIQUE composto em `locacoes` |

### 6.4 UNIQUE / Chaves candidatas

- `clientes.email`
- `clientes_pf.cpf`, `clientes_pf.cliente_id`, `clientes_pf.condutor_cpf`
- `clientes_pj.cnpj`, `clientes_pj.cliente_id`
- `condutores.cnh_numero`
- `grupos.codigo`
- `patios.codigo`
- `veiculos.placa`, `veiculos.chassi`, `veiculos.renavam`
- `locacoes.numero_contrato` (R13), `locacoes.reserva_id`
- `acessorios.nome`
- `protecoes_adicionais.nome`
- `ocupacoes_vaga.veiculo_id`, `ocupacoes_vaga (patio_id, codigo_vaga)`
- `clientes (id_cliente, tipo_pessoa)` — UNIQUE composto para FK da especialização (ALTA-02)
- `locacoes (id_locacao, veiculo_id)` — UNIQUE composto para FK de `fotos_vistoria_locacao` (ALTO-04)

### 6.5 Índices (além dos implícitos de PK/UNIQUE)

Em FKs com alta frequência de filtro/join e em colunas de busca recorrente:
- `reservas(cliente_id)`, `reservas(grupo_id, estado)`, `reservas(data_hora_retirada_prevista)`
- `locacoes(veiculo_id, status)`, `locacoes(cliente_id)`, `locacoes(data_hora_retirada_real)`
- `cobrancas(locacao_id)`, `cobrancas(reserva_id)`, `cobrancas(status)`
- `veiculos(situacao)`, `veiculos(patio_origem_id)`
- `fotos(veiculo_id, finalidade)`
- `locacao_condutor(condutor_cpf)`
- `tarifas_grupo(grupo_id, data_inicio_vigencia DESC)`

---

## 7. Restrições de integridade globais (entre tabelas)

1. **Um veículo não pode estar em duas locações com `status ∈ {EM_ANDAMENTO, EM_ABERTO}` simultaneamente** — R02.
2. **Um veículo só pode estar em uma vaga por vez, e vaga só tem um veículo por vez** — R06 (UNIQUE dupla em `ocupacoes_vaga`).
3. **Vigências de TarifaGrupo do mesmo Grupo não podem se sobrepor** — R09 (EXCLUDE ou trigger).
4. **Uma Cobranca pertence a Locacao XOR Reserva** — R12 (CHECK declarativo).
5. **Estorno fecha dentro do mesmo alvo** — N06 (trigger).
6. **Fotos de vistoria não podem existir sem estar amarradas a uma Locacao; fotos de propaganda não podem estar amarradas a Locacao** — R14 (trigger de consistência bidirecional).
7. **Locacao com `status=CONCLUIDA` precisa ter pareamento de fotos retirada+devolução** — N02 (trigger).
8. **Condutor de Locacao PF = próprio Cliente; Condutor de Locacao PJ = Condutor autorizado ativo em `clientes_pj_autoriza_condutor`** — R17 (trigger).

---

## 8. Mapeamento para relatórios §12 do enunciado (ALTA-06)

O enunciado §12 descreve quatro relatórios gerenciais que o OLTP deve viabilizar. A tabela abaixo mapeia cada relatório para as tabelas/colunas fonte e um esboço de consulta SQL; as views gerenciais em `fisico/schema.sql` materializam os casos mais frequentes.

| Relatório | Tabelas/colunas fonte | Esboço SQL | View de apoio |
|---|---|---|---|
| **12.a Controle de pátio** — veículos por pátio, agrupados por grupo e pátio de origem | `veiculos` (situacao, patio_origem_id, tipo_veiculo_id), `tipos_veiculo` (grupo_id), `grupos` (codigo, nome), `patios` (id_patio, nome), `ocupacoes_vaga` (pátio atual) | `SELECT p.nome, g.codigo, COUNT(*) FROM veiculos v JOIN tipos_veiculo tv ON tv.id_tipo_veiculo=v.tipo_veiculo_id JOIN grupos g ON g.id_grupo=tv.grupo_id JOIN patios p ON p.id_patio=v.patio_origem_id WHERE v.situacao='DISPONIVEL' GROUP BY p.nome, g.codigo;` | `vw_veiculos_disponiveis_por_patio` |
| **12.b Controle das locações** — locações ativas por grupo, tempo restante | `locacoes` (status, veiculo_id, data_hora_devolucao_prevista), `clientes` (nome_razao_social), `tipos_veiculo.grupo_id`, `grupos.codigo` | `SELECT g.codigo, COUNT(*) FILTER (WHERE l.status='EM_ANDAMENTO'), AVG(l.data_hora_devolucao_prevista - CURRENT_TIMESTAMP) FROM locacoes l JOIN veiculos v ON v.id_veiculo=l.veiculo_id JOIN tipos_veiculo tv ON tv.id_tipo_veiculo=v.tipo_veiculo_id JOIN grupos g ON g.id_grupo=tv.grupo_id WHERE l.status='EM_ANDAMENTO' GROUP BY g.codigo;` | `vw_locacoes_em_andamento` |
| **12.c Controle de reservas** — reservas por grupo, pátio previsto, cidade de origem do cliente, tempo para retirada | `reservas` (estado, grupo_id, patio_retirada_prevista_id, data_hora_retirada_prevista), `clientes` (cidade_origem), `patios` (nome), `grupos` (codigo) | `SELECT g.codigo, p.nome, c.cidade_origem, COUNT(*), AVG(r.data_hora_retirada_prevista - CURRENT_TIMESTAMP) FROM reservas r JOIN grupos g ON g.id_grupo=r.grupo_id JOIN patios p ON p.id_patio=r.patio_retirada_prevista_id JOIN clientes c ON c.id_cliente=r.cliente_id WHERE r.estado IN ('CONFIRMADA','EM_ANALISE','EM_FILA_ESPERA') GROUP BY g.codigo, p.nome, c.cidade_origem;` | `vw_reservas_por_grupo_patio_cidade` (nova na v2) |
| **12.d Grupos mais alugados × origem do cliente** | `locacoes` (cliente_id, veiculo_id, status), `veiculos.tipo_veiculo_id`, `tipos_veiculo.grupo_id`, `grupos`, `clientes.cidade_origem` | `SELECT c.cidade_origem, g.codigo, COUNT(*) AS n_locacoes FROM locacoes l JOIN clientes c ON c.id_cliente=l.cliente_id JOIN veiculos v ON v.id_veiculo=l.veiculo_id JOIN tipos_veiculo tv ON tv.id_tipo_veiculo=v.tipo_veiculo_id JOIN grupos g ON g.id_grupo=tv.grupo_id WHERE l.status IN ('EM_ANDAMENTO','CONCLUIDA') GROUP BY c.cidade_origem, g.codigo ORDER BY n_locacoes DESC;` | `vw_grupos_alugados_por_origem_cliente` (nova na v2) |

**Observações:**

- A view `vw_movimentacao_patio` (já existente no físico v1) é **insumo para o item 13 do enunciado** (matriz de Markov pátio-origem × pátio-destino), não substitui nenhum dos 4 relatórios de §12.
- Os relatórios 12.a e 12.b usam views que já existiam na v1 do físico; 12.c e 12.d ganham views novas na v2 do físico.
- Granularidade de tempo: todas as agregações assumem `CURRENT_TIMESTAMP` no momento da consulta. Para o DW da Parte II, essas consultas virarão agregados materializados com carga incremental (CDC).

---

## 9. Pendências herdadas do conceitual (mapeadas para artefato físico)

As pendências N01 (extensão cruzando vigência), N07 (parâmetros de multa de combustível), N08 (Foto↔baixa de Veiculo), N09 (documental PF↔Condutor de PJ) são declaradas como regras de negócio textuais fora de CHECK/trigger — não há modelagem adicional. Documentadas aqui e no dicionário de dados.

A pendência N01 está materializada de forma **conservadora**: mantemos o snapshot único (`valor_diaria_aplicada`, `valor_km_excedente_aplicado`) e declaramos em dicionário que extensões que cruzam virada de tarifa devem ser tratadas pelo operador como **nova Locacao encadeada via `reserva_id` ou observação** (opção 'b' do revisor v2). Não promovemos `TarifaAplicadaLocacao` a tabela agora porque isso exigiria revisitar o conceitual — está explicitamente fora de escopo desta iteração lógica.

---

**Próximo artefato:** `fisico/schema.sql` (DDL PostgreSQL) e `dicionario/dicionario-dados.md`.

---

## 10. Alterações desta iteração (v2 do lógico)

Em resposta aos 6 achados ALTA de `docs/revisao-logico.md` (e em reflexo aos 4 achados ALTO de `docs/revisao-fisico.md` que alteram estrutura lógica), foram aplicadas as seguintes mudanças:

| ID | Mudança | Local neste arquivo | Reflexo no físico |
|---|---|---|---|
| **ALTA-01** | `cor` é atributo de `Veiculo` (não de `TipoVeiculo`); M03 resolvido, retirado de §7.2 do conceitual; nota em §6.2 do conceitual (item 18) | §3 (já estava); retroalimentação no conceitual | sem mudança (físico já tinha `veiculos.cor`) |
| **ALTA-02** | Discriminador `tipo_pessoa` replicado nas subclasses com CHECK fixo; UNIQUE composto `(id_cliente, tipo_pessoa)` em `clientes`; FK composta nas subclasses; trigger `trg_cliente_totalidade` | §3 (blocos `clientes*`); §5.1.1 novo; §6.3 (linha ALTA-02); §6.4 (UNIQUE novo) | ALTER TABLE + CONSTRAINT TRIGGER |
| **ALTA-03** | Cobertura total de condutores obrigatória quando `status='CONCLUIDA'`; trigger `trg_locacao_condutor_cobertura_total` | §5.12; §6.3 (linha ALTA-03) | novo trigger |
| **ALTA-04** | `locacoes.reserva_id` agora `ON DELETE RESTRICT` (era SET NULL) | §6.1 | ALTER TABLE |
| **ALTA-05** | FKs de `ocupacoes_vaga` agora `ON DELETE RESTRICT` (era CASCADE) | §6.1 | ALTER TABLE |
| **ALTA-06** | Nova §8 mapeando os 4 relatórios de §12 do enunciado para tabelas/colunas/esboços SQL/views | §8 (nova) | duas views novas: `vw_reservas_por_grupo_patio_cidade`, `vw_grupos_alugados_por_origem_cliente` |
| **ALTO-01** | Nova coluna `tipos_veiculo.categoria_cnh_minima` (ENUM) + extensão de `fn_cnh_valida_retirada` para comparar `condutores.cnh_categoria` com ela | §6.3 (linha ALTO-01) | ALTER TABLE + trigger estendido |
| **ALTO-02** | `trg_cobranca_estorno_valida` convertido em CONSTRAINT TRIGGER DEFERRABLE INITIALLY DEFERRED + guard contra re-entrada | §6.3 | DROP+CREATE CONSTRAINT TRIGGER |
| **ALTO-03** | Novo trigger `trg_foto_vistoria_requer_vinculo` em `fotos` (direção reversa de R14) | §6.3 (linha ALTO-03) | novo trigger |
| **ALTO-04** | UNIQUE composto `(id_locacao, veiculo_id)` em `locacoes`; coluna `veiculo_id` adicionada em `fotos_vistoria_locacao`; FK composta | §3 (bloco `fotos_vistoria_locacao`); §6.4 | ALTER TABLE |

Os achados MÉDIOS e BAIXOS permanecem como pendências documentadas; serão tratados (se aprovados pelo humano) em iteração futura antes da consolidação final.


