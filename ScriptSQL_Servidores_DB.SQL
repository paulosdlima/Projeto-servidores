-- ==============================================
-- Script de criação do banco de dados para o sistema de servidores
-- Estrutura de tabelas, relacionamentos e dados iniciais
-- Autor: [Paulo de Souza Lima]
-- Data: [2024-04-14]
-- ==============================================

CREATE DATABASE servidores_db
WITH
    OWNER = postgres
    ENCODING = 'UTF8'
    LC_COLLATE = 'pt_BR.UTF-8'
    LC_CTYPE = 'pt_BR.UTF-8'
    TEMPLATE = template0;

-- =========================================
-- 1) TABELA DE PERFIS
-- =========================================
CREATE TABLE IF NOT EXISTS public.perfis_sistema (
    id BIGSERIAL PRIMARY KEY,
    nome VARCHAR(30) NOT NULL UNIQUE,
    descricao VARCHAR(255),
    criado_em TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Perfis iniciais
INSERT INTO public.perfis_sistema (nome, descricao)
VALUES
    ('ADMIN', 'Acesso total ao sistema'),
    ('EDITOR', 'Pode cadastrar e editar registros'),
    ('VISUALIZADOR', 'Pode apenas consultar registros')
ON CONFLICT (nome) DO NOTHING;


-- =========================================
-- 2) TABELA DE PERMISSOES
-- =========================================
CREATE TABLE IF NOT EXISTS public.permissoes_sistema (
    id BIGSERIAL PRIMARY KEY,
    codigo VARCHAR(50) NOT NULL UNIQUE,
    descricao VARCHAR(255),
    criado_em TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Permissões iniciais
INSERT INTO public.permissoes_sistema (codigo, descricao)
VALUES
    ('SERVIDOR_VISUALIZAR', 'Pode visualizar servidores'),
    ('SERVIDOR_CADASTRAR',  'Pode cadastrar servidores'),
    ('SERVIDOR_EDITAR',     'Pode editar servidores'),
    ('SERVIDOR_EXCLUIR',    'Pode excluir servidores'),
    ('USUARIO_VISUALIZAR',  'Pode visualizar usuários'),
    ('USUARIO_CADASTRAR',   'Pode cadastrar usuários'),
    ('USUARIO_EDITAR',      'Pode editar usuários'),
    ('USUARIO_EXCLUIR',     'Pode excluir usuários')
ON CONFLICT (codigo) DO NOTHING;


-- =========================================
-- 3) RELACIONAMENTO PERFIL x PERMISSAO
-- =========================================
CREATE TABLE IF NOT EXISTS public.perfil_permissao_sistema (
    id_perfil BIGINT NOT NULL REFERENCES public.perfis_sistema(id) ON DELETE CASCADE,
    id_permissao BIGINT NOT NULL REFERENCES public.permissoes_sistema(id) ON DELETE CASCADE,
    criado_em TIMESTAMP NOT NULL DEFAULT NOW(),
    PRIMARY KEY (id_perfil, id_permissao)
);

-- Permissões do ADMIN
INSERT INTO public.perfil_permissao_sistema (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
CROSS JOIN public.permissoes_sistema pm
WHERE p.nome = 'ADMIN'
ON CONFLICT DO NOTHING;

-- Permissões do EDITOR
INSERT INTO public.perfil_permissao_sistema (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
JOIN public.permissoes_sistema pm
  ON pm.codigo IN (
      'SERVIDOR_VISUALIZAR',
      'SERVIDOR_CADASTRAR',
      'SERVIDOR_EDITAR',
      'USUARIO_VISUALIZAR'
  )
WHERE p.nome = 'EDITOR'
ON CONFLICT DO NOTHING;

-- Permissões do VISUALIZADOR
INSERT INTO public.perfil_permissao_sistema (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
JOIN public.permissoes_sistema pm
  ON pm.codigo IN (
      'SERVIDOR_VISUALIZAR',
      'USUARIO_VISUALIZAR'
  )
WHERE p.nome = 'VISUALIZADOR'
ON CONFLICT DO NOTHING;


-- =========================================
-- 4) TABELA DE USUARIOS DO SISTEMA
-- =========================================
CREATE TABLE IF NOT EXISTS public.usuarios_sistema (
    id BIGSERIAL PRIMARY KEY,
    nome_completo VARCHAR(200) NOT NULL,
    login VARCHAR(100) NOT NULL UNIQUE,
    senha_hash TEXT NOT NULL,
    id_perfil BIGINT NOT NULL REFERENCES public.perfis_sistema(id),
    status VARCHAR(20) NOT NULL DEFAULT 'ATIVO',
    criado_em TIMESTAMP NOT NULL DEFAULT NOW(),
    atualizado_em TIMESTAMP NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_usuarios_status
    CHECK (status IN ('ATIVO', 'INATIVO'))
);

CREATE INDEX IF NOT EXISTS idx_usuarios_sistema_login
    ON public.usuarios_sistema(login);

CREATE INDEX IF NOT EXISTS idx_usuarios_sistema_status
    ON public.usuarios_sistema(status);

CREATE INDEX IF NOT EXISTS idx_usuarios_sistema_perfil
    ON public.usuarios_sistema(id_perfil);


-- =========================================
-- 5) TABELAS AUXILIARES
-- =========================================
CREATE TABLE IF NOT EXISTS public.nucleo_lotacao (
    id BIGSERIAL PRIMARY KEY,
    descricao VARCHAR(150) NOT NULL,
    sigla VARCHAR(50) NOT NULL UNIQUE,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,
    criado_em TIMESTAMP NOT NULL DEFAULT NOW(),
    atualizado_em TIMESTAMP NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_nucleo_lotacao_descricao UNIQUE (descricao)
);

CREATE INDEX IF NOT EXISTS idx_nucleo_lotacao_descricao
    ON public.nucleo_lotacao(descricao);

CREATE INDEX IF NOT EXISTS idx_nucleo_lotacao_sigla
    ON public.nucleo_lotacao(sigla);

CREATE TABLE IF NOT EXISTS public.cargo (
    id BIGSERIAL PRIMARY KEY,
    descricao VARCHAR(120) NOT NULL UNIQUE,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,
    criado_em TIMESTAMP NOT NULL DEFAULT NOW(),
    atualizado_em TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cargo_descricao
    ON public.cargo(descricao);


-- =========================================
-- 6) TABELA DE SERVIDORES
-- =========================================
CREATE TABLE IF NOT EXISTS public.servidores (
    id BIGSERIAL PRIMARY KEY,

    cpf VARCHAR(11) NOT NULL UNIQUE,
    nome_completo VARCHAR(200) NOT NULL,
    data_nascimento DATE NOT NULL,

    id_nucleo_lotacao BIGINT NOT NULL REFERENCES public.nucleo_lotacao(id),
    id_cargo BIGINT REFERENCES public.cargo(id),

    email VARCHAR(200) UNIQUE,
    contato VARCHAR(20),

    sexo VARCHAR(20),

    status VARCHAR(20) NOT NULL DEFAULT 'ATIVO',

    criado_por BIGINT REFERENCES public.usuarios_sistema(id),
    atualizado_por BIGINT REFERENCES public.usuarios_sistema(id),

    criado_em TIMESTAMP NOT NULL DEFAULT NOW(),
    atualizado_em TIMESTAMP NOT NULL DEFAULT NOW(),

    -- =============================
    -- VALIDAÇÕES
    -- =============================
    CONSTRAINT chk_servidores_status
    CHECK (status IN ('ATIVO', 'INATIVO', 'AFASTADO', 'LICENCA')),

    CONSTRAINT chk_servidores_sexo
    CHECK (sexo IN ('MASCULINO', 'FEMININO', 'OUTRO', 'NAO INFORMADO') OR sexo IS NULL),

    CONSTRAINT chk_servidores_cpf
    CHECK (cpf ~ '^[0-9]{11}$'),

    CONSTRAINT chk_servidores_email
    CHECK (
        email IS NULL OR
        email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
    ),

    CONSTRAINT chk_servidores_contato
    CHECK (
        contato IS NULL OR
        contato ~ '^[0-9()+\-\s]+$'
    )
);

-- =========================================
-- ÍNDICES
-- =========================================
CREATE INDEX IF NOT EXISTS idx_servidores_cpf
    ON public.servidores(cpf);

CREATE INDEX IF NOT EXISTS idx_servidores_nome
    ON public.servidores(nome_completo);

CREATE INDEX IF NOT EXISTS idx_servidores_id_nucleo
    ON public.servidores(id_nucleo_lotacao);

CREATE INDEX IF NOT EXISTS idx_servidores_id_cargo
    ON public.servidores(id_cargo);

CREATE INDEX IF NOT EXISTS idx_servidores_status
    ON public.servidores(status);

CREATE INDEX IF NOT EXISTS idx_servidores_data_nascimento
    ON public.servidores(data_nascimento);

CREATE INDEX IF NOT EXISTS idx_servidores_email
    ON public.servidores(email);


-- =========================================
-- 7) FUNCAO/TRIGGER PARA atualizado_em
-- =========================================
CREATE OR REPLACE FUNCTION public.fn_atualiza_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.atualizado_em = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_usuarios_sistema_atualizado_em ON public.usuarios_sistema;
CREATE TRIGGER trg_usuarios_sistema_atualizado_em
BEFORE UPDATE ON public.usuarios_sistema
FOR EACH ROW
EXECUTE FUNCTION public.fn_atualiza_timestamp();

DROP TRIGGER IF EXISTS trg_nucleo_lotacao_atualizado_em ON public.nucleo_lotacao;
CREATE TRIGGER trg_nucleo_lotacao_atualizado_em
BEFORE UPDATE ON public.nucleo_lotacao
FOR EACH ROW
EXECUTE FUNCTION public.fn_atualiza_timestamp();

DROP TRIGGER IF EXISTS trg_cargo_atualizado_em ON public.cargo;
CREATE TRIGGER trg_cargo_atualizado_em
BEFORE UPDATE ON public.cargo
FOR EACH ROW
EXECUTE FUNCTION public.fn_atualiza_timestamp();

DROP TRIGGER IF EXISTS trg_servidores_atualizado_em ON public.servidores;
CREATE TRIGGER trg_servidores_atualizado_em
BEFORE UPDATE ON public.servidores
FOR EACH ROW
EXECUTE FUNCTION public.fn_atualiza_timestamp();


-- =========================================
-- 8) DADOS INICIAIS
-- =========================================
INSERT INTO public.nucleo_lotacao (descricao, sigla)
VALUES
    ('Núcleo Palmas', 'PAL'),
    ('Núcleo Araguaína', 'ARA')
ON CONFLICT (sigla) DO NOTHING;

INSERT INTO public.cargo (descricao)
VALUES
    ('Perito Criminal'),
    ('Assistente Administrativo')
ON CONFLICT (descricao) DO NOTHING;

INSERT INTO public.usuarios_sistema (
    nome_completo,
    login,
    senha_hash,
    id_perfil,
    status
)
SELECT
    'Paulo de Souza Lima',
    'admin',
    '123456',
    p.id,
    'ATIVO'
FROM public.perfis_sistema p
WHERE p.nome = 'ADMIN'
ON CONFLICT (login) DO NOTHING;

--=========================================
-- 9) PERFIS
--=========================================
CREATE TABLE IF NOT EXISTS public.perfis_sistema (
    id BIGSERIAL PRIMARY KEY,
    nome VARCHAR(50) UNIQUE NOT NULL, -- ADMIN, EDITOR, VISUALIZADOR
    descricao VARCHAR(200)
);

-- PERMISSÕES (o que pode acessar)
CREATE TABLE IF NOT EXISTS public.permissoes (
    id BIGSERIAL PRIMARY KEY,
    codigo VARCHAR(100) UNIQUE NOT NULL, -- ex: CAD_SERVIDOR
    descricao VARCHAR(200)
);

-- RELAÇÃO PERFIL x PERMISSÃO
CREATE TABLE IF NOT EXISTS public.perfil_permissao (
    id BIGSERIAL PRIMARY KEY,
    id_perfil BIGINT REFERENCES public.perfis_sistema(id),
    id_permissao BIGINT REFERENCES public.permissoes(id),
    UNIQUE(id_perfil, id_permissao)
);

--=========================================
-- 10) INSERÇÃO DE PERMISSÕES E RELACIONAMENTOS
--=========================================
-- PERFIS
INSERT INTO public.perfis_sistema (nome, descricao)
VALUES
('ADMIN', 'Acesso total'),
('EDITOR', 'Pode editar dados'),
('VISUALIZADOR', 'Somente leitura')
ON CONFLICT (nome) DO NOTHING;

-- PERMISSÕES
INSERT INTO public.permissoes (codigo, descricao)
VALUES
('DASHBOARD', 'Acessar dashboard'),
('CAD_SERVIDOR', 'Cadastro de servidores'),
('CAD_CARGO', 'Cadastro de cargos'),
('CAD_NUCLEO', 'Cadastro de núcleos'),
('CAD_USUARIO', 'Cadastro do sistema')
ON CONFLICT (codigo) DO NOTHING;

--=================================
-- RELACIONAMENTO PERFIL x PERMISSÃO
--==================================
INSERT INTO public.perfil_permissao (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
CROSS JOIN public.permissoes pm
WHERE p.nome = 'ADMIN'
ON CONFLICT DO NOTHING;

--===================================
-- EDITOR
--===================================
-- EDITOR pode mexer em servidor
INSERT INTO public.perfil_permissao (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
JOIN public.permissoes pm ON pm.codigo IN ('DASHBOARD','CAD_SERVIDOR')
WHERE p.nome = 'EDITOR'
ON CONFLICT DO NOTHING;

-- VISUALIZADOR só vê dashboard
INSERT INTO public.perfil_permissao (id_perfil, id_permissao)
SELECT p.id, pm.id
FROM public.perfis_sistema p
JOIN public.permissoes pm ON pm.codigo = 'DASHBOARD'
WHERE p.nome = 'VISUALIZADOR'
ON CONFLICT DO NOTHING;


