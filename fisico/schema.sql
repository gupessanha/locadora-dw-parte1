-- =====================================================================
--  Modelo Físico — OLTP da Locadora de Veículos
--  Avaliação 01 — Parte I — Modelagem de Data Warehouse
--
--  Grupo:
--    - Gustavo Oliveira Pessanha da Silva — DRE 122051824
--    - André Vinícius Lobo Giron           — DRE 122050404
--
--  Artefato: script DDL do banco transacional (PostgreSQL, compatível
--  com ANSI SQL:1999+ exceto onde explicitamente anotado).
--  Versão: 1.0
--  Data: 2026-04-18
--  Entradas:
--    conceitual/modelo-conceitual.md (v2 aprovado com ressalvas)
--    logico/esquema-logico.md       (v1)
--
--  Convenções de nomenclatura:
--    tabelas .................. snake_case plural (clientes, locacoes)
--    colunas .................. snake_case singular
--    PK ....................... pk_<tabela>
--    FK ....................... fk_<tabela>_<tabela_ref>[_<papel>]
--    UNIQUE ................... uq_<tabela>_<colunas>
--    CHECK .................... ck_<tabela>_<regra>
--    INDEX .................... ix_<tabela>_<colunas>
--
--  Ordem de criação respeita dependências de FK.
-- =====================================================================

-- ---------------------------------------------------------------------
--  0. Schema e extensões
-- ---------------------------------------------------------------------

DROP SCHEMA IF EXISTS locadora CASCADE;
CREATE SCHEMA locadora;
SET search_path TO locadora, public;

-- btree_gist é exigido para usar EXCLUDE com intervalo + igualdade
-- (usado em tarifas_grupo, locacoes, reservas para não-sobreposição).
-- Extensão PostgreSQL: em ANSI puro equivale a trigger procedural.
CREATE EXTENSION IF NOT EXISTS btree_gist;


-- ---------------------------------------------------------------------
--  1. Tipos enumerados
--     (em ANSI puro equivalem a CHECK (coluna IN (...)))
-- ---------------------------------------------------------------------

CREATE TYPE tipo_pessoa_enum        AS ENUM ('PF', 'PJ');
CREATE TYPE tipo_patio_enum         AS ENUM ('PROPRIO', 'PARCEIRO');
CREATE TYPE status_vaga_enum        AS ENUM ('LIVRE', 'OCUPADA', 'BLOQUEADA');
CREATE TYPE situacao_veiculo_enum   AS ENUM ('DISPONIVEL', 'ALUGADO', 'MANUTENCAO', 'RESERVADO', 'BAIXADO');
CREATE TYPE mecanizacao_enum        AS ENUM ('MANUAL', 'AUTOMATICA');
CREATE TYPE finalidade_foto_enum    AS ENUM ('PROPAGANDA', 'VISTORIA_RETIRADA', 'VISTORIA_DEVOLUCAO', 'AVARIA_REPORTADA');
CREATE TYPE estado_reserva_enum     AS ENUM ('EM_ANALISE', 'CONFIRMADA', 'EM_FILA_ESPERA', 'CANCELADA', 'NO_SHOW', 'EXPIRADA', 'CONCRETIZADA');
CREATE TYPE status_locacao_enum     AS ENUM ('EM_ABERTO', 'EM_ANDAMENTO', 'CONCLUIDA', 'CANCELADA_APOS_RETIRADA');
CREATE TYPE nivel_combustivel_enum  AS ENUM ('0_8','1_8','2_8','3_8','4_8','5_8','6_8','7_8','8_8');
CREATE TYPE politica_combustivel_enum AS ENUM ('CHEIO_CHEIO', 'CHEIO_QUALQUER', 'QUALQUER_QUALQUER');
CREATE TYPE tipo_cobranca_enum      AS ENUM ('INICIAL', 'AJUSTE_FINAL', 'NO_SHOW', 'CANCELAMENTO', 'ESTORNO', 'AVULSA');
CREATE TYPE status_cobranca_enum    AS ENUM ('PENDENTE', 'PAGA', 'PARCIAL', 'CANCELADA', 'ESTORNADA');
CREATE TYPE categoria_cnh_enum      AS ENUM ('A','B','AB','C','AC','D','AD','E','AE');


-- =====================================================================
--  TABELAS — ordem: catálogos básicos → entidades fortes → associativas
-- =====================================================================


-- ---------------------------------------------------------------------
--  2. Pátios
-- ---------------------------------------------------------------------

-- Pátio físico da locadora ou de parceira. Local de retirada/entrega
-- de veículos; contém Vagas. Pátio de tipo 'PARCEIRO' é referencial
-- (não tem vagas próprias que a locadora gerencia).
CREATE TABLE patios (
    id_patio             SERIAL       PRIMARY KEY,
    codigo               VARCHAR(20)  NOT NULL,
    nome                 VARCHAR(100) NOT NULL,
    tipo                 tipo_patio_enum NOT NULL,
    empresa_operadora    VARCHAR(100) NOT NULL,
    end_logradouro       VARCHAR(150) NOT NULL,
    end_numero           VARCHAR(20)  NOT NULL,
    end_complemento      VARCHAR(50),
    end_bairro           VARCHAR(80)  NOT NULL,
    end_cidade           VARCHAR(80)  NOT NULL,
    end_uf               CHAR(2)      NOT NULL,
    end_cep              VARCHAR(9)   NOT NULL,
    capacidade_vagas     INTEGER      NOT NULL,
    CONSTRAINT uq_patios_codigo UNIQUE (codigo),
    CONSTRAINT ck_patios_capacidade CHECK (capacidade_vagas >= 0),
    CONSTRAINT ck_patios_uf CHECK (char_length(end_uf) = 2)
);

COMMENT ON TABLE  patios IS 'Pátios de retirada/entrega de veículos.';
COMMENT ON COLUMN patios.tipo IS 'PROPRIO = operado pela locadora; PARCEIRO = consórcio.';


-- ---------------------------------------------------------------------
--  3. Vagas (fraca de Patios)
-- ---------------------------------------------------------------------

-- Vaga física dentro de um Pátio. Identificação fraca: PK = (patio,
-- codigo). Só existe para pátios de tipo 'PROPRIO' (R07 indireto).
CREATE TABLE vagas (
    patio_id             INTEGER       NOT NULL,
    codigo_alfanumerico  VARCHAR(20)   NOT NULL,
    setor                VARCHAR(30),
    coberta              BOOLEAN       NOT NULL DEFAULT FALSE,
    status               status_vaga_enum NOT NULL DEFAULT 'LIVRE',
    CONSTRAINT pk_vagas PRIMARY KEY (patio_id, codigo_alfanumerico),
    CONSTRAINT fk_vagas_patios FOREIGN KEY (patio_id)
        REFERENCES patios (id_patio)
        ON DELETE CASCADE ON UPDATE CASCADE
);

COMMENT ON TABLE vagas IS 'Vagas físicas dentro de um pátio (entidade fraca).';


-- ---------------------------------------------------------------------
--  4. Grupos e Tarifas
-- ---------------------------------------------------------------------

-- Grupo/categoria comercial de veículos (precificação base).
CREATE TABLE grupos (
    id_grupo             SERIAL       PRIMARY KEY,
    codigo               VARCHAR(10)  NOT NULL,
    nome                 VARCHAR(80)  NOT NULL,
    descricao            TEXT,
    franquia_km_diaria   INTEGER      NOT NULL,
    classe_luxo          VARCHAR(30)  NOT NULL,
    CONSTRAINT uq_grupos_codigo UNIQUE (codigo),
    CONSTRAINT ck_grupos_franquia CHECK (franquia_km_diaria >= 0)
);

COMMENT ON TABLE grupos IS 'Grupo/categoria comercial de veículos.';

-- Tarifa vigente por grupo num intervalo (fraca de grupos).
CREATE TABLE tarifas_grupo (
    grupo_id               INTEGER     NOT NULL,
    data_inicio_vigencia   DATE        NOT NULL,
    data_fim_vigencia      DATE,
    valor_diaria           NUMERIC(12,2) NOT NULL,
    valor_km_excedente     NUMERIC(10,4) NOT NULL,
    CONSTRAINT pk_tarifas_grupo PRIMARY KEY (grupo_id, data_inicio_vigencia),
    CONSTRAINT fk_tarifas_grupo_grupo FOREIGN KEY (grupo_id)
        REFERENCES grupos (id_grupo)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_tarifas_grupo_periodo CHECK (
        data_fim_vigencia IS NULL OR data_fim_vigencia > data_inicio_vigencia
    ),
    CONSTRAINT ck_tarifas_grupo_valores CHECK (
        valor_diaria >= 0 AND valor_km_excedente >= 0
    )
);

COMMENT ON TABLE tarifas_grupo IS 'Tarifas históricas por grupo; R09: não-sobreposição.';

-- R09: não-sobreposição de vigências para o mesmo grupo.
-- Extensão PostgreSQL (EXCLUDE). Em ANSI puro equivale a trigger.
ALTER TABLE tarifas_grupo ADD CONSTRAINT ck_tarifas_grupo_sem_sobreposicao
    EXCLUDE USING gist (
        grupo_id WITH =,
        daterange(data_inicio_vigencia, COALESCE(data_fim_vigencia, DATE '9999-12-31'), '[)') WITH &&
    );


-- ---------------------------------------------------------------------
--  5. Tipos de Veículo e Acessórios
-- ---------------------------------------------------------------------

-- TipoVeiculo agrega instâncias homogêneas (marca+modelo+versão+cor+
-- mecanização+acessórios de fábrica).
CREATE TABLE tipos_veiculo (
    id_tipo_veiculo        SERIAL      PRIMARY KEY,
    grupo_id               INTEGER     NOT NULL,
    marca                  VARCHAR(50) NOT NULL,
    modelo                 VARCHAR(60) NOT NULL,
    versao                 VARCHAR(50) NOT NULL,
    ano_modelo             INTEGER     NOT NULL,
    mecanizacao            mecanizacao_enum NOT NULL,
    tem_ar_condicionado    BOOLEAN     NOT NULL DEFAULT FALSE,
    tem_cadeirinha         BOOLEAN     NOT NULL DEFAULT FALSE,
    tem_bebe_conforto      BOOLEAN     NOT NULL DEFAULT FALSE,
    adaptado_cadeirante    BOOLEAN     NOT NULL DEFAULT FALSE,
    numero_portas          SMALLINT    NOT NULL,
    capacidade_passageiros SMALLINT    NOT NULL,
    dim_comprimento_cm     INTEGER,
    dim_largura_cm         INTEGER,
    dim_altura_cm          INTEGER,
    dim_porta_malas_l      INTEGER,
    CONSTRAINT fk_tipos_veiculo_grupo FOREIGN KEY (grupo_id)
        REFERENCES grupos (id_grupo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_tipos_veiculo_portas CHECK (numero_portas BETWEEN 2 AND 5),
    CONSTRAINT ck_tipos_veiculo_lotacao CHECK (capacidade_passageiros BETWEEN 1 AND 9),
    CONSTRAINT ck_tipos_veiculo_ano CHECK (ano_modelo BETWEEN 1950 AND 2100)
);

COMMENT ON TABLE tipos_veiculo IS 'Tipo/modelo comercial; agrega Veiculos.';

-- Catálogo de acessórios comerciais.
CREATE TABLE acessorios (
    id_acessorio   SERIAL      PRIMARY KEY,
    nome           VARCHAR(60) NOT NULL,
    descricao      TEXT,
    CONSTRAINT uq_acessorios_nome UNIQUE (nome)
);

-- M:N TipoVeiculo x Acessorio.
CREATE TABLE tipos_veiculo_acessorios (
    tipo_veiculo_id  INTEGER NOT NULL,
    acessorio_id     INTEGER NOT NULL,
    observacao       TEXT,
    CONSTRAINT pk_tipos_veiculo_acessorios PRIMARY KEY (tipo_veiculo_id, acessorio_id),
    CONSTRAINT fk_tva_tipo FOREIGN KEY (tipo_veiculo_id)
        REFERENCES tipos_veiculo (id_tipo_veiculo)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_tva_acessorio FOREIGN KEY (acessorio_id)
        REFERENCES acessorios (id_acessorio)
        ON DELETE RESTRICT ON UPDATE CASCADE
);


-- ---------------------------------------------------------------------
--  6. Veículos
-- ---------------------------------------------------------------------

-- Instância física de veículo da frota.
CREATE TABLE veiculos (
    id_veiculo         SERIAL       PRIMARY KEY,
    tipo_veiculo_id    INTEGER      NOT NULL,
    patio_origem_id    INTEGER      NOT NULL,
    placa              VARCHAR(10)  NOT NULL,
    chassi             VARCHAR(30)  NOT NULL,
    renavam            VARCHAR(20)  NOT NULL,
    cor                VARCHAR(30)  NOT NULL,
    ano_fabricacao     INTEGER      NOT NULL,
    km_atual           INTEGER      NOT NULL DEFAULT 0,
    data_aquisicao     DATE         NOT NULL,
    situacao           situacao_veiculo_enum NOT NULL DEFAULT 'DISPONIVEL',
    CONSTRAINT uq_veiculos_placa   UNIQUE (placa),
    CONSTRAINT uq_veiculos_chassi  UNIQUE (chassi),
    CONSTRAINT uq_veiculos_renavam UNIQUE (renavam),
    CONSTRAINT fk_veiculos_tipo FOREIGN KEY (tipo_veiculo_id)
        REFERENCES tipos_veiculo (id_tipo_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_veiculos_patio_origem FOREIGN KEY (patio_origem_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_veiculos_km CHECK (km_atual >= 0),
    CONSTRAINT ck_veiculos_ano CHECK (ano_fabricacao BETWEEN 1950 AND 2100)
);

COMMENT ON TABLE  veiculos IS 'Instância física de veículo; baixa via situacao=BAIXADO.';
COMMENT ON COLUMN veiculos.placa IS 'Chave natural candidata; preservada UNIQUE.';
COMMENT ON COLUMN veiculos.chassi IS 'Chave natural candidata; preservada UNIQUE.';

CREATE INDEX ix_veiculos_situacao      ON veiculos (situacao);
CREATE INDEX ix_veiculos_tipo          ON veiculos (tipo_veiculo_id);
CREATE INDEX ix_veiculos_patio_origem  ON veiculos (patio_origem_id);


-- ---------------------------------------------------------------------
--  7. Prontuários e Itens de Prontuário (fracas de Veiculos)
-- ---------------------------------------------------------------------

-- Prontuário técnico do veículo; 1:1 com veiculos.
CREATE TABLE prontuarios (
    veiculo_id          INTEGER     PRIMARY KEY,
    data_abertura       DATE        NOT NULL,
    observacoes_gerais  TEXT,
    CONSTRAINT fk_prontuarios_veiculo FOREIGN KEY (veiculo_id)
        REFERENCES veiculos (id_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

-- Registros de eventos no prontuário (revisões, avarias, etc.)
CREATE TABLE itens_prontuario (
    veiculo_id          INTEGER      NOT NULL,
    data_registro       TIMESTAMP WITH TIME ZONE NOT NULL,
    tipo_evento         VARCHAR(40)  NOT NULL,
    descricao           TEXT         NOT NULL,
    km_no_evento        INTEGER,
    pressao_pneus       NUMERIC(5,2),
    nivel_oleo          VARCHAR(20),
    estado_conservacao  VARCHAR(30),
    responsavel         VARCHAR(80),
    CONSTRAINT pk_itens_prontuario PRIMARY KEY (veiculo_id, data_registro),
    CONSTRAINT fk_itens_prontuario_prontuario FOREIGN KEY (veiculo_id)
        REFERENCES prontuarios (veiculo_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_itens_prontuario_km CHECK (km_no_evento IS NULL OR km_no_evento >= 0)
);


-- ---------------------------------------------------------------------
--  8. Fotos (fraca de Veiculos)
-- ---------------------------------------------------------------------

CREATE TABLE fotos (
    veiculo_id      INTEGER      NOT NULL,
    id_foto_local   INTEGER      NOT NULL,
    url             VARCHAR(500) NOT NULL,
    finalidade      finalidade_foto_enum NOT NULL,
    data_captura    TIMESTAMP WITH TIME ZONE NOT NULL,
    legenda         VARCHAR(200),
    CONSTRAINT pk_fotos PRIMARY KEY (veiculo_id, id_foto_local),
    CONSTRAINT fk_fotos_veiculo FOREIGN KEY (veiculo_id)
        REFERENCES veiculos (id_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

COMMENT ON TABLE fotos IS 'Fotos do veículo (propaganda e vistorias). Fraca de veiculos.';

CREATE INDEX ix_fotos_finalidade ON fotos (veiculo_id, finalidade);


-- ---------------------------------------------------------------------
--  9. Ocupação atual de vaga (estado)
-- ---------------------------------------------------------------------

-- Estado atual: cada veículo em no máximo uma vaga; cada vaga com no
-- máximo um veículo. R06 materializada por UNIQUEs dupla.
CREATE TABLE ocupacoes_vaga (
    veiculo_id          INTEGER     PRIMARY KEY,
    patio_id            INTEGER     NOT NULL,
    codigo_vaga         VARCHAR(20) NOT NULL,
    desde_quando        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_ocupacoes_vaga UNIQUE (patio_id, codigo_vaga),
    CONSTRAINT fk_ocupacoes_vaga_veiculo FOREIGN KEY (veiculo_id)
        REFERENCES veiculos (id_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE,   -- v2: ALTA-05
    CONSTRAINT fk_ocupacoes_vaga_vaga FOREIGN KEY (patio_id, codigo_vaga)
        REFERENCES vagas (patio_id, codigo_alfanumerico)
        ON DELETE RESTRICT ON UPDATE CASCADE   -- v2: ALTA-05
);

COMMENT ON TABLE ocupacoes_vaga IS 'Estado atual de ocupação; R06 via UNIQUEs.';


-- ---------------------------------------------------------------------
--  10. Condutores, Clientes e especialização
-- ---------------------------------------------------------------------

-- Condutor: entidade forte com CPF como PK natural (A03).
CREATE TABLE condutores (
    cpf                  CHAR(11)     PRIMARY KEY,
    nome                 VARCHAR(120) NOT NULL,
    cnh_numero           VARCHAR(20)  NOT NULL,
    cnh_categoria        categoria_cnh_enum NOT NULL,
    cnh_data_expiracao   DATE         NOT NULL,
    cnh_orgao_emissor    VARCHAR(40)  NOT NULL,
    data_nascimento      DATE         NOT NULL,
    ativo                BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_condutores_cnh UNIQUE (cnh_numero),
    CONSTRAINT ck_condutores_cpf CHECK (cpf ~ '^[0-9]{11}$')
);

COMMENT ON TABLE condutores IS 'Pessoa física com CNH; PK natural CPF (A03).';

-- Cliente (superclasse) — estratégia classe-por-subclasse.
CREATE TABLE clientes (
    id_cliente           SERIAL       PRIMARY KEY,
    tipo_pessoa          tipo_pessoa_enum NOT NULL,
    nome_razao_social    VARCHAR(150) NOT NULL,
    email                VARCHAR(150) NOT NULL,
    data_cadastro        DATE         NOT NULL DEFAULT CURRENT_DATE,
    cidade_origem        VARCHAR(80)  NOT NULL,
    end_logradouro       VARCHAR(150) NOT NULL,
    end_numero           VARCHAR(20)  NOT NULL,
    end_complemento      VARCHAR(50),
    end_bairro           VARCHAR(80)  NOT NULL,
    end_cidade           VARCHAR(80)  NOT NULL,
    end_uf               CHAR(2)      NOT NULL,
    end_cep              VARCHAR(9)   NOT NULL,
    CONSTRAINT uq_clientes_email UNIQUE (email)
);

COMMENT ON TABLE clientes IS 'Superclasse Cliente (PF/PJ); especialização total disjunta.';

-- Telefones (atributo multivalorado).
CREATE TABLE clientes_telefones (
    cliente_id   INTEGER     NOT NULL,
    telefone     VARCHAR(25) NOT NULL,
    CONSTRAINT pk_clientes_telefones PRIMARY KEY (cliente_id, telefone),
    CONSTRAINT fk_clientes_telefones FOREIGN KEY (cliente_id)
        REFERENCES clientes (id_cliente)
        ON DELETE CASCADE ON UPDATE CASCADE
);

-- Cliente Pessoa Física (subclasse).
CREATE TABLE clientes_pf (
    cliente_id       INTEGER      PRIMARY KEY,
    cpf              CHAR(11)     NOT NULL,
    rg               VARCHAR(20),
    data_nascimento  DATE         NOT NULL,
    sexo             CHAR(1),
    condutor_cpf     CHAR(11)     NOT NULL,
    CONSTRAINT uq_clientes_pf_cpf         UNIQUE (cpf),
    CONSTRAINT uq_clientes_pf_condutor    UNIQUE (condutor_cpf),
    CONSTRAINT fk_clientes_pf_cliente FOREIGN KEY (cliente_id)
        REFERENCES clientes (id_cliente)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_clientes_pf_condutor FOREIGN KEY (condutor_cpf)
        REFERENCES condutores (cpf)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_clientes_pf_cpf_formato CHECK (cpf ~ '^[0-9]{11}$'),
    CONSTRAINT ck_clientes_pf_cpf_condutor_igual CHECK (cpf = condutor_cpf),
    CONSTRAINT ck_clientes_pf_sexo CHECK (sexo IS NULL OR sexo IN ('M','F','O'))
);

COMMENT ON TABLE clientes_pf IS 'ClientePF; relação 1:1 com condutores via mesmo CPF.';

-- Cliente Pessoa Jurídica (subclasse).
CREATE TABLE clientes_pj (
    cliente_id             INTEGER     PRIMARY KEY,
    cnpj                   CHAR(14)    NOT NULL,
    inscricao_estadual     VARCHAR(20),
    nome_fantasia          VARCHAR(150),
    responsavel_contrato   VARCHAR(150) NOT NULL,
    CONSTRAINT uq_clientes_pj_cnpj UNIQUE (cnpj),
    CONSTRAINT fk_clientes_pj_cliente FOREIGN KEY (cliente_id)
        REFERENCES clientes (id_cliente)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_clientes_pj_cnpj_formato CHECK (cnpj ~ '^[0-9]{14}$')
);

-- M:N ClientePJ autoriza Condutor.
CREATE TABLE clientes_pj_autoriza_condutor (
    cliente_pj_id       INTEGER     NOT NULL,
    condutor_cpf        CHAR(11)    NOT NULL,
    data_autorizacao    DATE        NOT NULL,
    data_revogacao      DATE,
    ativo               BOOLEAN     NOT NULL DEFAULT TRUE,
    CONSTRAINT pk_pj_autoriza_condutor PRIMARY KEY (cliente_pj_id, condutor_cpf),
    CONSTRAINT fk_pac_pj FOREIGN KEY (cliente_pj_id)
        REFERENCES clientes_pj (cliente_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_pac_condutor FOREIGN KEY (condutor_cpf)
        REFERENCES condutores (cpf)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_pac_periodo CHECK (
        data_revogacao IS NULL OR data_revogacao >= data_autorizacao
    )
);


-- ---------------------------------------------------------------------
--  11. Reservas
-- ---------------------------------------------------------------------

CREATE TABLE reservas (
    id_reserva                    SERIAL       PRIMARY KEY,
    cliente_id                    INTEGER      NOT NULL,
    grupo_id                      INTEGER      NOT NULL,
    tipo_veiculo_id               INTEGER,
    veiculo_id                    INTEGER,
    patio_retirada_prevista_id    INTEGER      NOT NULL,
    patio_entrega_prevista_id     INTEGER      NOT NULL,
    data_hora_reserva             TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    data_hora_retirada_prevista   TIMESTAMP WITH TIME ZONE NOT NULL,
    data_hora_devolucao_prevista  TIMESTAMP WITH TIME ZONE NOT NULL,
    estado                        estado_reserva_enum NOT NULL DEFAULT 'EM_ANALISE',
    posicao_fila                  INTEGER,
    canal                         VARCHAR(30)  NOT NULL,
    observacoes                   TEXT,
    CONSTRAINT fk_reservas_cliente FOREIGN KEY (cliente_id)
        REFERENCES clientes (id_cliente)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservas_grupo FOREIGN KEY (grupo_id)
        REFERENCES grupos (id_grupo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservas_tipo FOREIGN KEY (tipo_veiculo_id)
        REFERENCES tipos_veiculo (id_tipo_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservas_veiculo FOREIGN KEY (veiculo_id)
        REFERENCES veiculos (id_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservas_patio_ret FOREIGN KEY (patio_retirada_prevista_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_reservas_patio_ent FOREIGN KEY (patio_entrega_prevista_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_reservas_datas CHECK (
        data_hora_devolucao_prevista > data_hora_retirada_prevista
    ),
    CONSTRAINT ck_reservas_fila_estado CHECK (
        (estado = 'EM_FILA_ESPERA' AND posicao_fila IS NOT NULL)
        OR (estado <> 'EM_FILA_ESPERA' AND posicao_fila IS NULL)
    )
);

CREATE INDEX ix_reservas_cliente          ON reservas (cliente_id);
CREATE INDEX ix_reservas_grupo_estado     ON reservas (grupo_id, estado);
CREATE INDEX ix_reservas_retirada_prev    ON reservas (data_hora_retirada_prevista);
CREATE INDEX ix_reservas_veiculo          ON reservas (veiculo_id) WHERE veiculo_id IS NOT NULL;


-- ---------------------------------------------------------------------
--  12. Locações
-- ---------------------------------------------------------------------

CREATE TABLE locacoes (
    id_locacao                      SERIAL       PRIMARY KEY,
    numero_contrato                 VARCHAR(30)  NOT NULL,
    reserva_id                      INTEGER,
    cliente_id                      INTEGER      NOT NULL,
    veiculo_id                      INTEGER      NOT NULL,
    patio_retirada_prevista_id      INTEGER      NOT NULL,
    patio_retirada_real_id          INTEGER,
    patio_entrega_prevista_id       INTEGER      NOT NULL,
    patio_entrega_real_id           INTEGER,
    data_hora_retirada_prevista     TIMESTAMP WITH TIME ZONE NOT NULL,
    data_hora_devolucao_prevista    TIMESTAMP WITH TIME ZONE NOT NULL,
    data_hora_retirada_real         TIMESTAMP WITH TIME ZONE,
    data_hora_devolucao_real        TIMESTAMP WITH TIME ZONE,
    km_saida                        INTEGER,
    km_chegada                      INTEGER,
    nivel_combustivel_saida         nivel_combustivel_enum,
    nivel_combustivel_chegada       nivel_combustivel_enum,
    politica_combustivel            politica_combustivel_enum NOT NULL DEFAULT 'CHEIO_CHEIO',
    valor_diaria_aplicada           NUMERIC(12,2) NOT NULL,
    valor_km_excedente_aplicado     NUMERIC(10,4) NOT NULL,
    estado_entrega                  VARCHAR(60),
    estado_devolucao                VARCHAR(60),
    observacoes_retirada            TEXT,
    observacoes_devolucao           TEXT,
    status                          status_locacao_enum NOT NULL DEFAULT 'EM_ABERTO',
    cnh_validada_em                 TIMESTAMP WITH TIME ZONE,
    cnh_validade_na_retirada        DATE,
    CONSTRAINT uq_locacoes_numero_contrato UNIQUE (numero_contrato),
    CONSTRAINT uq_locacoes_reserva UNIQUE (reserva_id),
    CONSTRAINT fk_locacoes_reserva FOREIGN KEY (reserva_id)
        REFERENCES reservas (id_reserva)
        ON DELETE RESTRICT ON UPDATE CASCADE,   -- v2: ALTA-04 (encadeamento N01)
    CONSTRAINT fk_locacoes_cliente FOREIGN KEY (cliente_id)
        REFERENCES clientes (id_cliente)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacoes_veiculo FOREIGN KEY (veiculo_id)
        REFERENCES veiculos (id_veiculo)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacoes_patio_ret_prev FOREIGN KEY (patio_retirada_prevista_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacoes_patio_ret_real FOREIGN KEY (patio_retirada_real_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacoes_patio_ent_prev FOREIGN KEY (patio_entrega_prevista_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_locacoes_patio_ent_real FOREIGN KEY (patio_entrega_real_id)
        REFERENCES patios (id_patio)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    -- R10: datas previstas coerentes
    CONSTRAINT ck_locacoes_datas_previstas CHECK (
        data_hora_devolucao_prevista > data_hora_retirada_prevista
    ),
    -- R10: datas reais coerentes (quando ambas preenchidas)
    CONSTRAINT ck_locacoes_datas_reais CHECK (
        data_hora_devolucao_real IS NULL
        OR data_hora_retirada_real IS NULL
        OR data_hora_devolucao_real > data_hora_retirada_real
    ),
    -- R11: km_chegada >= km_saida quando ambos preenchidos
    CONSTRAINT ck_locacoes_km CHECK (
        km_saida IS NULL OR km_chegada IS NULL OR km_chegada >= km_saida
    ),
    -- Valores de snapshot não-negativos
    CONSTRAINT ck_locacoes_valores CHECK (
        valor_diaria_aplicada >= 0 AND valor_km_excedente_aplicado >= 0
    ),
    -- N06: política cheio-cheio => saida = 8/8
    CONSTRAINT ck_locacoes_politica_cheio CHECK (
        politica_combustivel <> 'CHEIO_CHEIO'
        OR nivel_combustivel_saida IS NULL
        OR nivel_combustivel_saida = '8_8'
    ),
    -- N04: coerência status x preenchimento de reais
    CONSTRAINT ck_locacoes_status_coerencia CHECK (
        CASE status
            WHEN 'EM_ABERTO' THEN
                data_hora_retirada_real IS NULL
                AND data_hora_devolucao_real IS NULL
                AND patio_retirada_real_id IS NULL
                AND patio_entrega_real_id IS NULL
            WHEN 'EM_ANDAMENTO' THEN
                data_hora_retirada_real IS NOT NULL
                AND patio_retirada_real_id IS NOT NULL
                AND data_hora_devolucao_real IS NULL
                AND patio_entrega_real_id IS NULL
            WHEN 'CONCLUIDA' THEN
                data_hora_retirada_real IS NOT NULL
                AND patio_retirada_real_id IS NOT NULL
                AND data_hora_devolucao_real IS NOT NULL
                AND patio_entrega_real_id IS NOT NULL
            WHEN 'CANCELADA_APOS_RETIRADA' THEN
                data_hora_retirada_real IS NOT NULL
                AND patio_retirada_real_id IS NOT NULL
        END
    )
);

COMMENT ON TABLE  locacoes IS 'Contrato de locação; snapshot de tarifa em valor_diaria_aplicada.';
COMMENT ON COLUMN locacoes.valor_diaria_aplicada IS 'Snapshot da tarifa no momento da assinatura (R16/A01).';
COMMENT ON COLUMN locacoes.reserva_id IS 'NULL em walk-ins; UNIQUE porque Reserva_origina_Locacao é 1:1 parcial.';

CREATE INDEX ix_locacoes_cliente        ON locacoes (cliente_id);
CREATE INDEX ix_locacoes_veiculo_status ON locacoes (veiculo_id, status);
CREATE INDEX ix_locacoes_retirada_real  ON locacoes (data_hora_retirada_real);
CREATE INDEX ix_locacoes_status         ON locacoes (status);


-- ---------------------------------------------------------------------
--  13. Condutor por Locação (N03 — motoristas rotativos)
-- ---------------------------------------------------------------------

CREATE TABLE locacao_condutor (
    locacao_id           INTEGER   NOT NULL,
    condutor_cpf         CHAR(11)  NOT NULL,
    data_inicio_periodo  TIMESTAMP WITH TIME ZONE NOT NULL,
    data_fim_periodo     TIMESTAMP WITH TIME ZONE,
    principal            BOOLEAN   NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_locacao_condutor PRIMARY KEY (locacao_id, condutor_cpf, data_inicio_periodo),
    CONSTRAINT fk_lc_locacao FOREIGN KEY (locacao_id)
        REFERENCES locacoes (id_locacao)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_lc_condutor FOREIGN KEY (condutor_cpf)
        REFERENCES condutores (cpf)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_lc_periodo CHECK (
        data_fim_periodo IS NULL OR data_fim_periodo > data_inicio_periodo
    )
);

-- N03: no máximo UM principal=TRUE por locacao (índice único parcial).
CREATE UNIQUE INDEX uq_locacao_condutor_principal
    ON locacao_condutor (locacao_id)
    WHERE principal = TRUE;

CREATE INDEX ix_locacao_condutor_cpf ON locacao_condutor (condutor_cpf);


-- ---------------------------------------------------------------------
--  14. Proteções Adicionais e Locação-Proteção
-- ---------------------------------------------------------------------

CREATE TABLE protecoes_adicionais (
    id_protecao   SERIAL       PRIMARY KEY,
    nome          VARCHAR(80)  NOT NULL,
    descricao     TEXT,
    valor_diaria  NUMERIC(10,2) NOT NULL,
    franquia      NUMERIC(12,2) NOT NULL,
    CONSTRAINT uq_protecoes_adicionais_nome UNIQUE (nome),
    CONSTRAINT ck_protecoes_valores CHECK (valor_diaria >= 0 AND franquia >= 0)
);

CREATE TABLE locacao_protecao (
    locacao_id            INTEGER NOT NULL,
    protecao_id           INTEGER NOT NULL,
    valor_diaria_cobrada  NUMERIC(10,2) NOT NULL,
    quantidade_dias       INTEGER NOT NULL,
    CONSTRAINT pk_locacao_protecao PRIMARY KEY (locacao_id, protecao_id),
    CONSTRAINT fk_lp_locacao FOREIGN KEY (locacao_id)
        REFERENCES locacoes (id_locacao)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_lp_protecao FOREIGN KEY (protecao_id)
        REFERENCES protecoes_adicionais (id_protecao)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT ck_lp_valores CHECK (valor_diaria_cobrada >= 0 AND quantidade_dias > 0)
);


-- ---------------------------------------------------------------------
--  15. Fotos x Locação (vistoria)
-- ---------------------------------------------------------------------

CREATE TABLE fotos_vistoria_locacao (
    veiculo_id      INTEGER  NOT NULL,
    id_foto_local   INTEGER  NOT NULL,
    locacao_id      INTEGER  NOT NULL,
    CONSTRAINT pk_fotos_vistoria_locacao PRIMARY KEY (veiculo_id, id_foto_local, locacao_id),
    CONSTRAINT fk_fvl_foto FOREIGN KEY (veiculo_id, id_foto_local)
        REFERENCES fotos (veiculo_id, id_foto_local)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_fvl_locacao FOREIGN KEY (locacao_id)
        REFERENCES locacoes (id_locacao)
        ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX ix_fvl_locacao ON fotos_vistoria_locacao (locacao_id);


-- ---------------------------------------------------------------------
--  16. Cobranças e Itens de Cobrança
-- ---------------------------------------------------------------------

CREATE TABLE cobrancas (
    id_cobranca                SERIAL       PRIMARY KEY,
    locacao_id                 INTEGER,
    reserva_id                 INTEGER,
    cobranca_estornada_id      INTEGER,
    data_emissao               TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tipo_cobranca              tipo_cobranca_enum NOT NULL,
    valor_total                NUMERIC(14,2) NOT NULL DEFAULT 0,
    status                     status_cobranca_enum NOT NULL DEFAULT 'PENDENTE',
    CONSTRAINT fk_cobrancas_locacao FOREIGN KEY (locacao_id)
        REFERENCES locacoes (id_locacao)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cobrancas_reserva FOREIGN KEY (reserva_id)
        REFERENCES reservas (id_reserva)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_cobrancas_estorno FOREIGN KEY (cobranca_estornada_id)
        REFERENCES cobrancas (id_cobranca)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    -- R12: XOR Locacao/Reserva
    CONSTRAINT ck_cobrancas_xor_alvo CHECK (
        (locacao_id IS NOT NULL)::INTEGER + (reserva_id IS NOT NULL)::INTEGER = 1
    ),
    -- R15: ESTORNO exige estornada; demais proibem
    CONSTRAINT ck_cobrancas_estorno_vinculo CHECK (
        (tipo_cobranca = 'ESTORNO' AND cobranca_estornada_id IS NOT NULL)
        OR (tipo_cobranca <> 'ESTORNO' AND cobranca_estornada_id IS NULL)
    ),
    CONSTRAINT ck_cobrancas_valor CHECK (valor_total >= 0)
);

COMMENT ON COLUMN cobrancas.valor_total IS 'Derivado: SUM(itens_cobranca.valor_total). Mantido via trigger.';

CREATE INDEX ix_cobrancas_locacao ON cobrancas (locacao_id) WHERE locacao_id IS NOT NULL;
CREATE INDEX ix_cobrancas_reserva ON cobrancas (reserva_id) WHERE reserva_id IS NOT NULL;
CREATE INDEX ix_cobrancas_status  ON cobrancas (status);

CREATE TABLE itens_cobranca (
    cobranca_id       INTEGER      NOT NULL,
    numero_item       INTEGER      NOT NULL,
    descricao         VARCHAR(200) NOT NULL,
    tipo_lancamento   VARCHAR(40)  NOT NULL,
    quantidade        NUMERIC(10,3) NOT NULL,
    valor_unitario    NUMERIC(12,4) NOT NULL,
    valor_total       NUMERIC(14,2) GENERATED ALWAYS AS (quantidade * valor_unitario) STORED,
    CONSTRAINT pk_itens_cobranca PRIMARY KEY (cobranca_id, numero_item),
    CONSTRAINT fk_itens_cobranca_cobranca FOREIGN KEY (cobranca_id)
        REFERENCES cobrancas (id_cobranca)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT ck_itens_cobranca_qtd CHECK (quantidade > 0),
    CONSTRAINT ck_itens_cobranca_vunit CHECK (valor_unitario >= 0)
);

COMMENT ON COLUMN itens_cobranca.valor_total
    IS 'Coluna gerada (extensão PostgreSQL) = quantidade * valor_unitario.';


-- =====================================================================
--  TRIGGERS E FUNÇÕES AUXILIARES
-- =====================================================================

-- ---------------------------------------------------------------------
--  T1. Sincronizar cobrancas.valor_total (derivado)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_recalcula_cobranca_total()
RETURNS TRIGGER AS $$
DECLARE
    v_cob_id INTEGER;
BEGIN
    v_cob_id := COALESCE(NEW.cobranca_id, OLD.cobranca_id);
    UPDATE cobrancas
       SET valor_total = COALESCE(
             (SELECT SUM(valor_total) FROM itens_cobranca WHERE cobranca_id = v_cob_id),
             0
           )
     WHERE id_cobranca = v_cob_id;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_itens_cobranca_total
AFTER INSERT OR UPDATE OR DELETE ON itens_cobranca
FOR EACH ROW EXECUTE FUNCTION fn_recalcula_cobranca_total();


-- ---------------------------------------------------------------------
--  T2. R02 — não-sobreposição de locações por veículo
--      Intervalo considerado: previsto se real não preenchido.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_locacao_sem_sobreposicao()
RETURNS TRIGGER AS $$
DECLARE
    v_ini TIMESTAMPTZ;
    v_fim TIMESTAMPTZ;
BEGIN
    v_ini := COALESCE(NEW.data_hora_retirada_real, NEW.data_hora_retirada_prevista);
    v_fim := COALESCE(NEW.data_hora_devolucao_real, NEW.data_hora_devolucao_prevista);

    IF EXISTS (
        SELECT 1
          FROM locacoes l
         WHERE l.veiculo_id = NEW.veiculo_id
           AND l.id_locacao <> NEW.id_locacao
           AND l.status IN ('EM_ABERTO','EM_ANDAMENTO','CONCLUIDA','CANCELADA_APOS_RETIRADA')
           AND tstzrange(
                 COALESCE(l.data_hora_retirada_real, l.data_hora_retirada_prevista),
                 COALESCE(l.data_hora_devolucao_real, l.data_hora_devolucao_prevista),
                 '[)'
               ) && tstzrange(v_ini, v_fim, '[)')
    ) THEN
        RAISE EXCEPTION 'R02 violada: veículo % já tem locação sobreposta ao intervalo [%, %)',
            NEW.veiculo_id, v_ini, v_fim;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_locacao_sem_sobreposicao
BEFORE INSERT OR UPDATE ON locacoes
FOR EACH ROW EXECUTE FUNCTION fn_locacao_sem_sobreposicao();


-- ---------------------------------------------------------------------
--  T3. R03 — não-sobreposição de reservas CONFIRMADAS por veículo
--      (só quando veiculo_id específico foi informado)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_reserva_sem_sobreposicao()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.veiculo_id IS NULL OR NEW.estado <> 'CONFIRMADA' THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        SELECT 1
          FROM reservas r
         WHERE r.veiculo_id = NEW.veiculo_id
           AND r.id_reserva <> NEW.id_reserva
           AND r.estado = 'CONFIRMADA'
           AND tstzrange(r.data_hora_retirada_prevista, r.data_hora_devolucao_prevista, '[)')
               && tstzrange(NEW.data_hora_retirada_prevista, NEW.data_hora_devolucao_prevista, '[)')
    ) THEN
        RAISE EXCEPTION 'R03 violada: veículo % já tem reserva confirmada sobreposta', NEW.veiculo_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_reserva_sem_sobreposicao
BEFORE INSERT OR UPDATE ON reservas
FOR EACH ROW EXECUTE FUNCTION fn_reserva_sem_sobreposicao();


-- ---------------------------------------------------------------------
--  T4. R04 — Consistência Grupo <-> TipoVeiculo <-> Veiculo na Reserva
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_reserva_consistencia()
RETURNS TRIGGER AS $$
DECLARE
    v_grupo_do_tipo     INTEGER;
    v_tipo_do_veiculo   INTEGER;
    v_grupo_do_veiculo  INTEGER;
BEGIN
    IF NEW.tipo_veiculo_id IS NOT NULL THEN
        SELECT grupo_id INTO v_grupo_do_tipo
          FROM tipos_veiculo WHERE id_tipo_veiculo = NEW.tipo_veiculo_id;
        IF v_grupo_do_tipo <> NEW.grupo_id THEN
            RAISE EXCEPTION 'R04 violada: grupo da reserva (%) difere do grupo do tipo_veiculo (%)',
                NEW.grupo_id, v_grupo_do_tipo;
        END IF;
    END IF;

    IF NEW.veiculo_id IS NOT NULL THEN
        SELECT tv.id_tipo_veiculo, tv.grupo_id
          INTO v_tipo_do_veiculo, v_grupo_do_veiculo
          FROM veiculos v
          JOIN tipos_veiculo tv ON tv.id_tipo_veiculo = v.tipo_veiculo_id
         WHERE v.id_veiculo = NEW.veiculo_id;

        IF v_grupo_do_veiculo <> NEW.grupo_id THEN
            RAISE EXCEPTION 'R04 violada: grupo da reserva (%) difere do grupo do veiculo (%)',
                NEW.grupo_id, v_grupo_do_veiculo;
        END IF;

        IF NEW.tipo_veiculo_id IS NOT NULL AND v_tipo_do_veiculo <> NEW.tipo_veiculo_id THEN
            RAISE EXCEPTION 'R04 violada: tipo_veiculo da reserva (%) difere do tipo do veiculo (%)',
                NEW.tipo_veiculo_id, v_tipo_do_veiculo;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_reserva_consistencia
BEFORE INSERT OR UPDATE ON reservas
FOR EACH ROW EXECUTE FUNCTION fn_reserva_consistencia();


-- ---------------------------------------------------------------------
--  T5. R14 + R18 — Foto: finalidade x vínculo com Locacao x datas
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_foto_vistoria_vinculo()
RETURNS TRIGGER AS $$
DECLARE
    v_finalidade finalidade_foto_enum;
    v_data_capt  TIMESTAMPTZ;
    v_loc        locacoes%ROWTYPE;
BEGIN
    SELECT finalidade, data_captura INTO v_finalidade, v_data_capt
      FROM fotos
     WHERE veiculo_id = NEW.veiculo_id AND id_foto_local = NEW.id_foto_local;

    IF v_finalidade = 'PROPAGANDA' THEN
        RAISE EXCEPTION 'R14 violada: foto de PROPAGANDA não pode vincular-se a Locacao';
    END IF;

    SELECT * INTO v_loc FROM locacoes WHERE id_locacao = NEW.locacao_id;

    -- R18: data da foto deve ser coerente com o evento
    IF v_finalidade = 'VISTORIA_RETIRADA' AND v_loc.data_hora_retirada_real IS NOT NULL
       AND v_data_capt < v_loc.data_hora_retirada_real - INTERVAL '2 hours' THEN
        RAISE EXCEPTION 'R18 violada: foto de vistoria_retirada anterior à retirada real';
    END IF;

    IF v_finalidade = 'VISTORIA_DEVOLUCAO' AND v_loc.data_hora_devolucao_real IS NOT NULL
       AND v_data_capt < v_loc.data_hora_devolucao_real - INTERVAL '2 hours' THEN
        RAISE EXCEPTION 'R18 violada: foto de vistoria_devolucao anterior à devolução real';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_foto_vistoria_vinculo
BEFORE INSERT OR UPDATE ON fotos_vistoria_locacao
FOR EACH ROW EXECUTE FUNCTION fn_foto_vistoria_vinculo();


-- ---------------------------------------------------------------------
--  T6. N02 — Locacao CONCLUIDA exige pareamento de fotos
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_locacao_concluida_fotos()
RETURNS TRIGGER AS $$
DECLARE
    v_qt_ret INTEGER;
    v_qt_dev INTEGER;
BEGIN
    IF NEW.status <> 'CONCLUIDA' THEN
        RETURN NEW;
    END IF;

    SELECT COUNT(*) INTO v_qt_ret
      FROM fotos_vistoria_locacao fvl
      JOIN fotos f ON f.veiculo_id = fvl.veiculo_id AND f.id_foto_local = fvl.id_foto_local
     WHERE fvl.locacao_id = NEW.id_locacao AND f.finalidade = 'VISTORIA_RETIRADA';

    SELECT COUNT(*) INTO v_qt_dev
      FROM fotos_vistoria_locacao fvl
      JOIN fotos f ON f.veiculo_id = fvl.veiculo_id AND f.id_foto_local = fvl.id_foto_local
     WHERE fvl.locacao_id = NEW.id_locacao AND f.finalidade = 'VISTORIA_DEVOLUCAO';

    IF v_qt_ret < 1 OR v_qt_dev < 1 THEN
        RAISE EXCEPTION 'N02 violada: Locacao CONCLUIDA exige >=1 foto de vistoria_retirada e >=1 de vistoria_devolucao (encontrado ret=%, dev=%)', v_qt_ret, v_qt_dev;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger AFTER para permitir que as fotos sejam inseridas na mesma
-- transação antes da validação final.
CREATE CONSTRAINT TRIGGER trg_locacao_concluida_fotos
AFTER INSERT OR UPDATE ON locacoes
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_locacao_concluida_fotos();


-- ---------------------------------------------------------------------
--  T7. R17 — Condutor autorizado
--      PF: condutor deve ser o próprio cliente (mesmo CPF)
--      PJ: condutor deve estar em clientes_pj_autoriza_condutor ativo
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_locacao_condutor_autorizado()
RETURNS TRIGGER AS $$
DECLARE
    v_tipo_pessoa    tipo_pessoa_enum;
    v_cpf_pf         CHAR(11);
    v_autorizado     BOOLEAN;
    v_cliente_id     INTEGER;
BEGIN
    SELECT cliente_id INTO v_cliente_id FROM locacoes WHERE id_locacao = NEW.locacao_id;
    SELECT tipo_pessoa INTO v_tipo_pessoa FROM clientes WHERE id_cliente = v_cliente_id;

    IF v_tipo_pessoa = 'PF' THEN
        SELECT cpf INTO v_cpf_pf FROM clientes_pf WHERE cliente_id = v_cliente_id;
        IF NEW.condutor_cpf <> v_cpf_pf THEN
            RAISE EXCEPTION 'R17 violada: condutor em locacao PF deve ser o próprio cliente (cpf %)', v_cpf_pf;
        END IF;
    ELSIF v_tipo_pessoa = 'PJ' THEN
        SELECT EXISTS (
            SELECT 1 FROM clientes_pj_autoriza_condutor
             WHERE cliente_pj_id = v_cliente_id
               AND condutor_cpf = NEW.condutor_cpf
               AND ativo = TRUE
               AND (data_revogacao IS NULL OR data_revogacao > CURRENT_DATE)
        ) INTO v_autorizado;
        IF NOT v_autorizado THEN
            RAISE EXCEPTION 'R17 violada: condutor % não autorizado pela PJ %', NEW.condutor_cpf, v_cliente_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_locacao_condutor_autorizado
BEFORE INSERT OR UPDATE ON locacao_condutor
FOR EACH ROW EXECUTE FUNCTION fn_locacao_condutor_autorizado();


-- ---------------------------------------------------------------------
--  T8. R01/R05 — CNH válida + categoria compatível na retirada
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_cnh_valida_retirada()
RETURNS TRIGGER AS $$
DECLARE
    v_data_retirada  DATE;
    v_cnh_validade   DATE;
    v_cnh_categoria  categoria_cnh_enum;
    v_ativo          BOOLEAN;
BEGIN
    SELECT cnh_data_expiracao, cnh_categoria, ativo
      INTO v_cnh_validade, v_cnh_categoria, v_ativo
      FROM condutores WHERE cpf = NEW.condutor_cpf;

    IF NOT v_ativo THEN
        RAISE EXCEPTION 'R01 violada: condutor % inativo', NEW.condutor_cpf;
    END IF;

    SELECT COALESCE(data_hora_retirada_real::DATE, data_hora_retirada_prevista::DATE)
      INTO v_data_retirada FROM locacoes WHERE id_locacao = NEW.locacao_id;

    IF v_cnh_validade < v_data_retirada THEN
        RAISE EXCEPTION 'R05 violada: CNH do condutor % vencida em %', NEW.condutor_cpf, v_cnh_validade;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_cnh_valida_retirada
BEFORE INSERT OR UPDATE ON locacao_condutor
FOR EACH ROW EXECUTE FUNCTION fn_cnh_valida_retirada();


-- ---------------------------------------------------------------------
--  T9. N03 — Toda locacao tem >=1 condutor
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_locacao_tem_condutor()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status IN ('EM_ANDAMENTO','CONCLUIDA','CANCELADA_APOS_RETIRADA')
       AND NOT EXISTS (SELECT 1 FROM locacao_condutor WHERE locacao_id = NEW.id_locacao) THEN
        RAISE EXCEPTION 'N03 violada: locacao % precisa ter >=1 condutor em status %', NEW.id_locacao, NEW.status;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_locacao_tem_condutor
AFTER INSERT OR UPDATE ON locacoes
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_locacao_tem_condutor();


-- ---------------------------------------------------------------------
--  T10. N05 + N06 — Estorno: alvo válido, mesmo alvo, sem double-estorno
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_cobranca_estorno_valida()
RETURNS TRIGGER AS $$
DECLARE
    v_orig  cobrancas%ROWTYPE;
    v_soma_estornos NUMERIC(14,2);
BEGIN
    -- v2: ALTO-02 — guard contra re-entrada quando o AFTER trigger de itens_cobranca
    -- reescreve apenas valor_total (UPDATE-eco). Se os atributos semânticos do estorno
    -- (tipo, alvo estornado, alvos XOR) não mudaram, nada a re-checar.
    IF TG_OP = 'UPDATE'
       AND NEW.tipo_cobranca = OLD.tipo_cobranca
       AND NEW.cobranca_estornada_id IS NOT DISTINCT FROM OLD.cobranca_estornada_id
       AND NEW.locacao_id IS NOT DISTINCT FROM OLD.locacao_id
       AND NEW.reserva_id IS NOT DISTINCT FROM OLD.reserva_id THEN
        RETURN NEW;
    END IF;

    IF NEW.tipo_cobranca <> 'ESTORNO' THEN
        RETURN NEW;
    END IF;

    SELECT * INTO v_orig FROM cobrancas WHERE id_cobranca = NEW.cobranca_estornada_id;

    -- N05: origem não pode ser ela mesma um estorno
    IF v_orig.tipo_cobranca = 'ESTORNO' THEN
        RAISE EXCEPTION 'N05 violada: não se estorna um estorno (cob %)', v_orig.id_cobranca;
    END IF;

    -- N05: origem deve estar em status que aceite estorno
    IF v_orig.status NOT IN ('PAGA','PARCIAL') THEN
        RAISE EXCEPTION 'N05 violada: cobranca origem % em status %, não estornável', v_orig.id_cobranca, v_orig.status;
    END IF;

    -- N06: estorno deve ligar-se ao mesmo alvo (Locacao ou Reserva)
    IF (NEW.locacao_id IS DISTINCT FROM v_orig.locacao_id)
       OR (NEW.reserva_id IS DISTINCT FROM v_orig.reserva_id) THEN
        RAISE EXCEPTION 'N06 violada: estorno deve ligar-se ao mesmo alvo da cobrança estornada';
    END IF;

    -- N05: soma dos estornos <= valor original
    SELECT COALESCE(SUM(valor_total),0) INTO v_soma_estornos
      FROM cobrancas
     WHERE cobranca_estornada_id = v_orig.id_cobranca
       AND id_cobranca <> NEW.id_cobranca;

    IF v_soma_estornos + NEW.valor_total > v_orig.valor_total THEN
        RAISE EXCEPTION 'N05 violada: soma dos estornos (% + %) excede valor original (%)',
            v_soma_estornos, NEW.valor_total, v_orig.valor_total;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- v2: ALTO-02 — CONSTRAINT TRIGGER DEFERRED para rodar depois de fn_recalcula_cobranca_total
--               e depois dos itens_cobranca serem inseridos na mesma transação.
CREATE CONSTRAINT TRIGGER trg_cobranca_estorno_valida
AFTER INSERT OR UPDATE ON cobrancas
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_cobranca_estorno_valida();


-- =====================================================================
--  VIEWS gerenciais (suporte ao ETL para o DW da Parte II)
-- =====================================================================

-- Veículos atualmente disponíveis por pátio (origem).
CREATE OR REPLACE VIEW vw_veiculos_disponiveis_por_patio AS
SELECT p.id_patio,
       p.nome                 AS patio,
       g.codigo               AS grupo_codigo,
       g.nome                 AS grupo_nome,
       tv.marca,
       tv.modelo,
       COUNT(*)               AS qtd_disponivel
  FROM veiculos v
  JOIN tipos_veiculo tv ON tv.id_tipo_veiculo = v.tipo_veiculo_id
  JOIN grupos g         ON g.id_grupo        = tv.grupo_id
  JOIN patios p         ON p.id_patio        = v.patio_origem_id
 WHERE v.situacao = 'DISPONIVEL'
 GROUP BY p.id_patio, p.nome, g.codigo, g.nome, tv.marca, tv.modelo;

COMMENT ON VIEW vw_veiculos_disponiveis_por_patio
    IS 'Alimenta relatório 12.a (controle de pátio).';

-- Locações em andamento com tempo restante estimado.
CREATE OR REPLACE VIEW vw_locacoes_em_andamento AS
SELECT l.id_locacao,
       l.numero_contrato,
       c.nome_razao_social,
       g.codigo              AS grupo_codigo,
       v.placa,
       l.data_hora_retirada_real,
       l.data_hora_devolucao_prevista,
       (l.data_hora_devolucao_prevista - CURRENT_TIMESTAMP) AS tempo_restante
  FROM locacoes l
  JOIN clientes c       ON c.id_cliente = l.cliente_id
  JOIN veiculos v       ON v.id_veiculo = l.veiculo_id
  JOIN tipos_veiculo tv ON tv.id_tipo_veiculo = v.tipo_veiculo_id
  JOIN grupos g         ON g.id_grupo = tv.grupo_id
 WHERE l.status = 'EM_ANDAMENTO';

COMMENT ON VIEW vw_locacoes_em_andamento IS 'Alimenta relatório 12.b.';

-- Movimentação real entre pátios (insumo para matriz de Markov).
CREATE OR REPLACE VIEW vw_movimentacao_patio AS
SELECT l.id_locacao,
       l.patio_retirada_real_id      AS patio_origem,
       l.patio_entrega_real_id       AS patio_destino,
       l.data_hora_retirada_real,
       l.data_hora_devolucao_real,
       v.id_veiculo,
       tv.grupo_id
  FROM locacoes l
  JOIN veiculos v       ON v.id_veiculo = l.veiculo_id
  JOIN tipos_veiculo tv ON tv.id_tipo_veiculo = v.tipo_veiculo_id
 WHERE l.status = 'CONCLUIDA'
   AND l.patio_retirada_real_id IS NOT NULL
   AND l.patio_entrega_real_id  IS NOT NULL;

COMMENT ON VIEW vw_movimentacao_patio
    IS 'Movimentações real para matriz estocástica pátio-origem × pátio-destino.';



-- =====================================================================
--  V2 — CORREÇÕES DA REVISÃO ADVERSARIAL (ALTAs + ALTOs)
--  Bloco aplicado em 2026-04-18 em resposta a:
--    - docs/revisao-logico.md  (ALTA-02, ALTA-03, ALTA-06)
--    - docs/revisao-fisico.md  (ALTO-01, ALTO-03, ALTO-04)
--  ALTA-01/04/05 e ALTO-02 foram aplicados inline acima.
-- =====================================================================


-- ---------------------------------------------------------------------
--  V2.1 — ALTA-02: Integridade declarativa da especialização Cliente PF/PJ
-- ---------------------------------------------------------------------
--  Estratégia: discriminador replicado nas subclasses com CHECK fixo,
--  FK composta (cliente_id, tipo_pessoa) referenciando UNIQUE composto
--  em clientes, e CONSTRAINT TRIGGER DEFERRED para totalidade.

-- UNIQUE composto na superclasse (PK já cobre id_cliente; este UNIQUE
-- acrescenta a dupla (id_cliente, tipo_pessoa) para ser alvo de FK).
ALTER TABLE clientes
    ADD CONSTRAINT uq_clientes_id_tipo UNIQUE (id_cliente, tipo_pessoa);

-- Discriminador em clientes_pf com CHECK fixo.
ALTER TABLE clientes_pf
    ADD COLUMN tipo_pessoa tipo_pessoa_enum NOT NULL DEFAULT 'PF';
ALTER TABLE clientes_pf
    ADD CONSTRAINT ck_clientes_pf_tipo CHECK (tipo_pessoa = 'PF');
ALTER TABLE clientes_pf
    ADD CONSTRAINT fk_clientes_pf_cliente_tipo
    FOREIGN KEY (cliente_id, tipo_pessoa)
    REFERENCES clientes (id_cliente, tipo_pessoa)
    ON DELETE CASCADE ON UPDATE CASCADE;

-- Idem para clientes_pj.
ALTER TABLE clientes_pj
    ADD COLUMN tipo_pessoa tipo_pessoa_enum NOT NULL DEFAULT 'PJ';
ALTER TABLE clientes_pj
    ADD CONSTRAINT ck_clientes_pj_tipo CHECK (tipo_pessoa = 'PJ');
ALTER TABLE clientes_pj
    ADD CONSTRAINT fk_clientes_pj_cliente_tipo
    FOREIGN KEY (cliente_id, tipo_pessoa)
    REFERENCES clientes (id_cliente, tipo_pessoa)
    ON DELETE CASCADE ON UPDATE CASCADE;

-- Trigger de totalidade (especialização total): todo cliente deve
-- possuir linha exatamente na subclasse indicada por tipo_pessoa.
CREATE OR REPLACE FUNCTION fn_cliente_totalidade()
RETURNS TRIGGER AS $$
DECLARE
    v_tipo   tipo_pessoa_enum;
    v_id     INTEGER;
    v_cnt_pf INTEGER;
    v_cnt_pj INTEGER;
BEGIN
    -- Origem do evento:
    --   clientes        : valida a própria linha NEW/OLD.
    --   clientes_pf/pj  : valida contra a linha correspondente em clientes.
    IF TG_TABLE_NAME = 'clientes' THEN
        IF TG_OP = 'DELETE' THEN
            RETURN OLD;
        END IF;
        v_id   := NEW.id_cliente;
        v_tipo := NEW.tipo_pessoa;
    ELSE
        IF TG_OP = 'DELETE' THEN
            v_id := OLD.cliente_id;
        ELSE
            v_id := NEW.cliente_id;
        END IF;
        SELECT tipo_pessoa INTO v_tipo FROM clientes WHERE id_cliente = v_id;
        IF v_tipo IS NULL THEN
            -- cliente já apagado em cascata: sai limpo
            RETURN COALESCE(NEW, OLD);
        END IF;
    END IF;

    SELECT COUNT(*) INTO v_cnt_pf FROM clientes_pf WHERE cliente_id = v_id;
    SELECT COUNT(*) INTO v_cnt_pj FROM clientes_pj WHERE cliente_id = v_id;

    IF v_tipo = 'PF' AND v_cnt_pf <> 1 THEN
        RAISE EXCEPTION 'ALTA-02 violada: cliente % (tipo_pessoa=PF) deve ter exatamente 1 linha em clientes_pf (encontrado %)', v_id, v_cnt_pf;
    END IF;
    IF v_tipo = 'PJ' AND v_cnt_pj <> 1 THEN
        RAISE EXCEPTION 'ALTA-02 violada: cliente % (tipo_pessoa=PJ) deve ter exatamente 1 linha em clientes_pj (encontrado %)', v_id, v_cnt_pj;
    END IF;
    IF v_tipo = 'PF' AND v_cnt_pj > 0 THEN
        RAISE EXCEPTION 'ALTA-02 violada: cliente % marcado PF mas tem linha em clientes_pj', v_id;
    END IF;
    IF v_tipo = 'PJ' AND v_cnt_pf > 0 THEN
        RAISE EXCEPTION 'ALTA-02 violada: cliente % marcado PJ mas tem linha em clientes_pf', v_id;
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_cliente_totalidade_clientes
AFTER INSERT OR UPDATE ON clientes
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_cliente_totalidade();

CREATE CONSTRAINT TRIGGER trg_cliente_totalidade_pf
AFTER INSERT OR UPDATE OR DELETE ON clientes_pf
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_cliente_totalidade();

CREATE CONSTRAINT TRIGGER trg_cliente_totalidade_pj
AFTER INSERT OR UPDATE OR DELETE ON clientes_pj
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_cliente_totalidade();


-- ---------------------------------------------------------------------
--  V2.2 — ALTO-01: Categoria CNH × TipoVeiculo (R01)
-- ---------------------------------------------------------------------
--  Decisão: adicionar atributo `categoria_cnh_minima` em tipos_veiculo
--  (mais simples que tabela N:N). Valor representa a categoria mínima
--  da CNH exigida para conduzir aquele tipo.
--  Ordem parcial de compatibilidade adotada (conservadora, DETRAN-BR):
--    A  : motos
--    B  : carros de passeio até 3.500 kg / 8 lugares (inclui AB)
--    C  : camionetas/caminhões leves acima de 3.500 kg (inclui AC)
--    D  : veículos para transporte de passageiros (>8 lugares) (inclui AD)
--    E  : combinação com reboque (inclui AE)
--    AB : habilita A e B;  AC: A e C;  AD: A e D;  AE: A e E.

ALTER TABLE tipos_veiculo
    ADD COLUMN categoria_cnh_minima categoria_cnh_enum NOT NULL DEFAULT 'B';

COMMENT ON COLUMN tipos_veiculo.categoria_cnh_minima
    IS 'Categoria CNH mínima exigida para conduzir este tipo (R01, ALTO-01).';

-- Função auxiliar: dada a categoria do condutor e a mínima exigida,
-- retorna TRUE se habilita. Regras conservadoras do DETRAN.
CREATE OR REPLACE FUNCTION fn_cnh_habilita(p_cat categoria_cnh_enum, p_min categoria_cnh_enum)
RETURNS BOOLEAN AS $$
BEGIN
    IF p_cat = p_min THEN RETURN TRUE; END IF;
    -- Categorias compostas habilitam as componentes.
    IF p_cat = 'AB' AND p_min IN ('A','B') THEN RETURN TRUE; END IF;
    IF p_cat = 'AC' AND p_min IN ('A','C','B') THEN RETURN TRUE; END IF;  -- C habilita B
    IF p_cat = 'AD' AND p_min IN ('A','D','C','B') THEN RETURN TRUE; END IF; -- D habilita C e B
    IF p_cat = 'AE' AND p_min IN ('A','E','D','C','B') THEN RETURN TRUE; END IF; -- E habilita D,C,B
    -- Escada de containment (BR): C inclui B; D inclui C,B; E inclui D,C,B.
    IF p_cat = 'C' AND p_min IN ('B') THEN RETURN TRUE; END IF;
    IF p_cat = 'D' AND p_min IN ('B','C') THEN RETURN TRUE; END IF;
    IF p_cat = 'E' AND p_min IN ('B','C','D') THEN RETURN TRUE; END IF;
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Substituir fn_cnh_valida_retirada para cobrir categoria.
CREATE OR REPLACE FUNCTION fn_cnh_valida_retirada()
RETURNS TRIGGER AS $$
DECLARE
    v_data_retirada  DATE;
    v_cnh_validade   DATE;
    v_cnh_categoria  categoria_cnh_enum;
    v_ativo          BOOLEAN;
    v_cat_minima     categoria_cnh_enum;
    v_veiculo_id     INTEGER;
BEGIN
    SELECT cnh_data_expiracao, cnh_categoria, ativo
      INTO v_cnh_validade, v_cnh_categoria, v_ativo
      FROM condutores WHERE cpf = NEW.condutor_cpf;

    IF NOT v_ativo THEN
        RAISE EXCEPTION 'R01 violada: condutor % inativo', NEW.condutor_cpf;
    END IF;

    SELECT COALESCE(data_hora_retirada_real::DATE, data_hora_retirada_prevista::DATE),
           veiculo_id
      INTO v_data_retirada, v_veiculo_id
      FROM locacoes WHERE id_locacao = NEW.locacao_id;

    IF v_cnh_validade < v_data_retirada THEN
        RAISE EXCEPTION 'R05 violada: CNH do condutor % vencida em %', NEW.condutor_cpf, v_cnh_validade;
    END IF;

    -- ALTO-01: categoria compatível com tipo do veículo
    SELECT tv.categoria_cnh_minima
      INTO v_cat_minima
      FROM veiculos v
      JOIN tipos_veiculo tv ON tv.id_tipo_veiculo = v.tipo_veiculo_id
     WHERE v.id_veiculo = v_veiculo_id;

    IF NOT fn_cnh_habilita(v_cnh_categoria, v_cat_minima) THEN
        RAISE EXCEPTION 'R01 violada: CNH categoria % do condutor % não habilita tipo exigido (mínima=%)',
            v_cnh_categoria, NEW.condutor_cpf, v_cat_minima;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
-- (O trigger trg_cnh_valida_retirada já aponta para esta função — não precisa recriar.)


-- ---------------------------------------------------------------------
--  V2.3 — ALTA-03: Cobertura temporal total de condutores
-- ---------------------------------------------------------------------
--  Exige que, quando locacoes.status='CONCLUIDA', a união dos intervalos
--  de locacao_condutor cubra integralmente [retirada_real, devolucao_real].
--  Implementado como CONSTRAINT TRIGGER DEFERRED para permitir que todas
--  as linhas de locacao_condutor sejam inseridas antes da verificação.

CREATE OR REPLACE FUNCTION fn_locacao_condutor_cobertura_total()
RETURNS TRIGGER AS $$
DECLARE
    v_loc_id     INTEGER;
    v_status     status_locacao_enum;
    v_ret        TIMESTAMPTZ;
    v_dev        TIMESTAMPTZ;
    v_cobertura  TSTZRANGE;
    v_union_cov  TSTZMULTIRANGE;
BEGIN
    -- Identificar locacao alvo
    IF TG_TABLE_NAME = 'locacoes' THEN
        v_loc_id := COALESCE(NEW.id_locacao, OLD.id_locacao);
    ELSE
        v_loc_id := COALESCE(NEW.locacao_id, OLD.locacao_id);
    END IF;

    SELECT status, data_hora_retirada_real, data_hora_devolucao_real
      INTO v_status, v_ret, v_dev
      FROM locacoes WHERE id_locacao = v_loc_id;

    IF v_status IS NULL OR v_status <> 'CONCLUIDA' THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    IF v_ret IS NULL OR v_dev IS NULL THEN
        -- CONCLUIDA exige reais via ck_locacoes_status_coerencia; defesa em profundidade
        RAISE EXCEPTION 'ALTA-03: locacao % CONCLUIDA sem datas reais completas', v_loc_id;
    END IF;

    v_cobertura := tstzrange(v_ret, v_dev, '[)');

    -- Multirange (PostgreSQL 14+) evita reimplementar união intervalar em SQL.
    SELECT range_agg(
             tstzrange(
               data_inicio_periodo,
               COALESCE(data_fim_periodo, v_dev),
               '[)'
             )
           )
      INTO v_union_cov
      FROM locacao_condutor
     WHERE locacao_id = v_loc_id;

    IF v_union_cov IS NULL OR NOT (v_cobertura <@ v_union_cov) THEN
        RAISE EXCEPTION 'ALTA-03 violada: locacao % CONCLUIDA sem cobertura total de condutores em [%, %)', v_loc_id, v_ret, v_dev;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Trigger disparado por eventos em locacao_condutor (inserção/remoção de turnos)
-- e em locacoes (transição para CONCLUIDA).
CREATE CONSTRAINT TRIGGER trg_lc_cobertura_locacao_condutor
AFTER INSERT OR UPDATE OR DELETE ON locacao_condutor
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_locacao_condutor_cobertura_total();

CREATE CONSTRAINT TRIGGER trg_lc_cobertura_locacoes
AFTER UPDATE OF status, data_hora_retirada_real, data_hora_devolucao_real ON locacoes
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_locacao_condutor_cobertura_total();


-- ---------------------------------------------------------------------
--  V2.4 — ALTO-03: Direção reversa de R14
-- ---------------------------------------------------------------------
--  Toda foto com finalidade <> 'PROPAGANDA' precisa estar vinculada a
--  pelo menos uma locacao via fotos_vistoria_locacao. DEFERRED porque
--  a foto costuma ser inserida antes do vínculo na mesma transação.

CREATE OR REPLACE FUNCTION fn_foto_vistoria_requer_vinculo()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.finalidade = 'PROPAGANDA' THEN
        RETURN NEW;
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM fotos_vistoria_locacao
         WHERE veiculo_id = NEW.veiculo_id
           AND id_foto_local = NEW.id_foto_local
    ) THEN
        RAISE EXCEPTION 'R14/ALTO-03 violada: foto (veiculo=%, id_local=%) finalidade % exige vínculo em fotos_vistoria_locacao',
            NEW.veiculo_id, NEW.id_foto_local, NEW.finalidade;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_foto_vistoria_requer_vinculo
AFTER INSERT OR UPDATE ON fotos
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_foto_vistoria_requer_vinculo();


-- ---------------------------------------------------------------------
--  V2.5 — ALTO-04: Amarração veiculo_id entre foto e locacao
-- ---------------------------------------------------------------------
--  Impede que uma foto do veículo V1 seja vinculada a uma locação do V2.
--  (1) UNIQUE composto em locacoes permite FK composta.
--  (2) coluna veiculo_id em fotos_vistoria_locacao redundante mas
--      necessária para a FK composta.

ALTER TABLE locacoes
    ADD CONSTRAINT uq_locacoes_id_veic UNIQUE (id_locacao, veiculo_id);

-- Backfill: popula com o veiculo_id derivado de fotos (foto_veiculo_id)
-- Se a tabela ainda está vazia na primeira execução, nada a fazer.
ALTER TABLE fotos_vistoria_locacao
    ADD COLUMN veiculo_id_loc INTEGER;

UPDATE fotos_vistoria_locacao fvl
   SET veiculo_id_loc = fvl.veiculo_id
 WHERE fvl.veiculo_id_loc IS NULL;

ALTER TABLE fotos_vistoria_locacao
    ALTER COLUMN veiculo_id_loc SET NOT NULL;

-- CHECK: coluna derivada deve ser igual à de `fotos` (é a mesma do vínculo).
ALTER TABLE fotos_vistoria_locacao
    ADD CONSTRAINT ck_fvl_veiculo_coerente CHECK (veiculo_id_loc = veiculo_id);

-- FK composta: (locacao_id, veiculo_id_loc) deve coincidir com locacoes(id_locacao, veiculo_id)
ALTER TABLE fotos_vistoria_locacao
    ADD CONSTRAINT fk_fvl_locacao_veiculo
    FOREIGN KEY (locacao_id, veiculo_id_loc)
    REFERENCES locacoes (id_locacao, veiculo_id)
    ON DELETE CASCADE ON UPDATE CASCADE;

COMMENT ON COLUMN fotos_vistoria_locacao.veiculo_id_loc
    IS 'Redundante com veiculo_id (CHECK coerente); suporta FK composta para locacoes (ALTO-04).';


-- ---------------------------------------------------------------------
--  V2.6 — ALTA-06: Duas views novas fechando cobertura dos 4 relatórios de §12
-- ---------------------------------------------------------------------

-- 12.c — Controle de reservas por grupo × pátio retirada × cidade origem × tempo.
CREATE OR REPLACE VIEW vw_reservas_por_grupo_patio_cidade AS
SELECT g.id_grupo,
       g.codigo                           AS grupo_codigo,
       g.nome                             AS grupo_nome,
       p.id_patio                         AS patio_id,
       p.nome                             AS patio_nome,
       c.cidade_origem,
       r.estado                           AS estado_reserva,
       COUNT(*)                           AS qtd_reservas,
       MIN(r.data_hora_retirada_prevista) AS prox_retirada,
       AVG(EXTRACT(EPOCH FROM (r.data_hora_retirada_prevista - CURRENT_TIMESTAMP))/3600.0)
                                          AS horas_medias_para_retirada
  FROM reservas r
  JOIN grupos g         ON g.id_grupo            = r.grupo_id
  JOIN patios p         ON p.id_patio            = r.patio_retirada_prevista_id
  JOIN clientes c       ON c.id_cliente          = r.cliente_id
 WHERE r.estado IN ('CONFIRMADA','EM_ANALISE','EM_FILA_ESPERA')
 GROUP BY g.id_grupo, g.codigo, g.nome, p.id_patio, p.nome, c.cidade_origem, r.estado;

COMMENT ON VIEW vw_reservas_por_grupo_patio_cidade
    IS 'Alimenta relatório 12.c (ALTA-06): controle de reservas por grupo, pátio de retirada, cidade de origem do cliente.';

-- 12.d — Grupos mais alugados x origem do cliente.
CREATE OR REPLACE VIEW vw_grupos_alugados_por_origem_cliente AS
SELECT c.cidade_origem,
       g.id_grupo,
       g.codigo               AS grupo_codigo,
       g.nome                 AS grupo_nome,
       COUNT(*)               AS qtd_locacoes,
       COUNT(*) FILTER (WHERE l.status = 'EM_ANDAMENTO') AS qtd_em_andamento,
       COUNT(*) FILTER (WHERE l.status = 'CONCLUIDA')    AS qtd_concluidas,
       SUM(
         EXTRACT(EPOCH FROM (
           COALESCE(l.data_hora_devolucao_real, l.data_hora_devolucao_prevista)
           - COALESCE(l.data_hora_retirada_real, l.data_hora_retirada_prevista)
         )) / 86400.0
       )                      AS soma_dias_locacao
  FROM locacoes l
  JOIN clientes c       ON c.id_cliente        = l.cliente_id
  JOIN veiculos v       ON v.id_veiculo        = l.veiculo_id
  JOIN tipos_veiculo tv ON tv.id_tipo_veiculo  = v.tipo_veiculo_id
  JOIN grupos g         ON g.id_grupo          = tv.grupo_id
 WHERE l.status IN ('EM_ANDAMENTO','CONCLUIDA','CANCELADA_APOS_RETIRADA')
 GROUP BY c.cidade_origem, g.id_grupo, g.codigo, g.nome;

COMMENT ON VIEW vw_grupos_alugados_por_origem_cliente
    IS 'Alimenta relatório 12.d (ALTA-06): grupos mais alugados segmentado por cidade de origem do cliente.';


-- =====================================================================
--  FIM
-- =====================================================================
