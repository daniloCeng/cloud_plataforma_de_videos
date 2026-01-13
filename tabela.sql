-- O script utiliza apenas construções presentes no padrão SQL e
-- pode ser executado (com pequenas adaptações sintáticas, se necessário)
-- em motores compatíveis como PostgreSQL ou MySQL.

-- Bloco para recompilar facilmente no PostgreSQL: remove o schema (se existir)
-- e recria antes de rodar todas as definições.
DROP SCHEMA IF EXISTS plataforma_videos CASCADE;
CREATE SCHEMA plataforma_videos;
SET search_path TO plataforma_videos;


CREATE TABLE usuario (
    usuario_id        BIGINT NOT NULL PRIMARY KEY,
    email             VARCHAR(255) NOT NULL UNIQUE,
    nome              VARCHAR(150) NOT NULL
);

CREATE TABLE canal (
    canal_id          BIGINT NOT NULL PRIMARY KEY,
    nome              VARCHAR(150) NOT NULL,
    email             VARCHAR(255) NOT NULL UNIQUE,
    descricao         TEXT,
    nacionalidade     VARCHAR(80),
    data_criacao      DATE NOT NULL
);

CREATE TABLE inscricao (
    usuario_id    BIGINT NOT NULL,
    canal_id      BIGINT NOT NULL,
    tipo          VARCHAR(30) NOT NULL,
    valor         NUMERIC(10,2),
    data_inscricao DATE NOT NULL DEFAULT CURRENT_DATE,
    PRIMARY KEY (usuario_id, canal_id),
    CONSTRAINT fk_inscricao_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (usuario_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_inscricao_canal FOREIGN KEY (canal_id)
        REFERENCES canal (canal_id)
        ON DELETE CASCADE
);

CREATE TABLE playlist (
    playlist_id    BIGINT NOT NULL PRIMARY KEY,
    canal_id       BIGINT NOT NULL,
    nome           VARCHAR(150) NOT NULL,
    descricao      TEXT,
    tipo           VARCHAR(40) NOT NULL,
    CONSTRAINT fk_playlist_canal FOREIGN KEY (canal_id)
        REFERENCES canal (canal_id)
        ON DELETE CASCADE
);

CREATE TABLE postagem (
    postagem_id        BIGINT NOT NULL PRIMARY KEY,
    canal_id           BIGINT NOT NULL,
    hora_postagem      TIME NOT NULL,
    quantidade_likes   INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT fk_postagem_canal FOREIGN KEY (canal_id)
        REFERENCES canal (canal_id)
        ON DELETE CASCADE
);

CREATE TABLE post (
    postagem_id  BIGINT PRIMARY KEY,
    conteudo     TEXT NOT NULL,
    CONSTRAINT fk_post_postagem FOREIGN KEY (postagem_id)
        REFERENCES postagem (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video (
    postagem_id          BIGINT PRIMARY KEY,
    titulo               VARCHAR(200) NOT NULL,
    duracao_segundos     INTEGER NOT NULL CHECK (duracao_segundos > 0),
    numero_visualizacoes BIGINT NOT NULL DEFAULT 0,
    tipo_video           VARCHAR(15) NOT NULL
        CHECK (tipo_video IN ('PADRAO','AO_VIVO','SHORTS','ANUNCIO')),
    CONSTRAINT fk_video_postagem FOREIGN KEY (postagem_id)
        REFERENCES postagem (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video_categoria (
    postagem_id  BIGINT NOT NULL,
    categoria    VARCHAR(80) NOT NULL,
    PRIMARY KEY (postagem_id, categoria),
    CONSTRAINT fk_vcat_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video_padrao (
    postagem_id BIGINT PRIMARY KEY,
    CONSTRAINT fk_vpadrao_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video_legenda (
    legenda_id   BIGINT NOT NULL PRIMARY KEY,
    postagem_id  BIGINT NOT NULL,
    idioma       VARCHAR(40) NOT NULL,
    CONSTRAINT fk_legenda_padrao FOREIGN KEY (postagem_id)
        REFERENCES video_padrao (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video_ao_vivo (
    postagem_id       BIGINT PRIMARY KEY,
    data_ocorrencia   DATE NOT NULL,
    horario_inicio    TIME NOT NULL,
    CONSTRAINT fk_vaovivo_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE chat (
    chat_id        BIGINT NOT NULL PRIMARY KEY,
    postagem_id    BIGINT NOT NULL,
    usuario_id     BIGINT NOT NULL,
    conteudo       TEXT NOT NULL,
    superchat      BOOLEAN NOT NULL DEFAULT FALSE,
    valor_superchat NUMERIC(10,2),
    CONSTRAINT fk_chat_aovivo FOREIGN KEY (postagem_id)
        REFERENCES video_ao_vivo (postagem_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_chat_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (usuario_id)
        ON DELETE CASCADE
);

CREATE TABLE video_shorts (
    postagem_id BIGINT PRIMARY KEY,
    CONSTRAINT fk_vshorts_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE video_anuncio (
    postagem_id   BIGINT PRIMARY KEY,
    empresa       VARCHAR(150) NOT NULL,
    link_externo  VARCHAR(255) NOT NULL,
    CONSTRAINT fk_vanuncio_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE comentario (
    comentario_id     BIGINT NOT NULL PRIMARY KEY,
    postagem_id       BIGINT NOT NULL,
    usuario_id        BIGINT NOT NULL,
    conteudo          TEXT NOT NULL,
    data_publicacao   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    numero_likes      INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT fk_comentario_postagem FOREIGN KEY (postagem_id)
        REFERENCES postagem (postagem_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_comentario_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (usuario_id)
        ON DELETE CASCADE
);

CREATE TABLE postagem_like (
    usuario_id   BIGINT NOT NULL,
    postagem_id  BIGINT NOT NULL,
    data_like    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (usuario_id, postagem_id),
    CONSTRAINT fk_like_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (usuario_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_like_postagem FOREIGN KEY (postagem_id)
        REFERENCES postagem (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE visualizacao (
    usuario_id        BIGINT NOT NULL,
    postagem_id       BIGINT NOT NULL,
    data_visualizacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (usuario_id, postagem_id, data_visualizacao),
    CONSTRAINT fk_visualizacao_usuario FOREIGN KEY (usuario_id)
        REFERENCES usuario (usuario_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_visualizacao_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

CREATE TABLE playlist_video (
    playlist_id    BIGINT NOT NULL,
    postagem_id    BIGINT NOT NULL,
    data_inclusao  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    oculto         BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (playlist_id, postagem_id),
    CONSTRAINT fk_pv_playlist FOREIGN KEY (playlist_id)
        REFERENCES playlist (playlist_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_pv_video FOREIGN KEY (postagem_id)
        REFERENCES video (postagem_id)
        ON DELETE CASCADE
);

-- Assertions (parte opcional do padrão SQL) para reforçar especializações.
-- Motores populares podem não implementar ASSERTION; mantenha-as comentadas
-- ou adapte para gatilhos caso o SGBD não ofereça suporte.
--
-- CREATE ASSERTION postagem_tipo_post CHECK (
--     NOT EXISTS (
--         SELECT 1 FROM post p
--         JOIN postagem pst ON p.postagem_id = pst.postagem_id
--         WHERE pst.tipo_postagem <> 'POST'
--     )
-- );
--
-- CREATE ASSERTION video_tipo_post CHECK (
--     NOT EXISTS (
--         SELECT 1 FROM video v
--         JOIN postagem pst ON v.postagem_id = pst.postagem_id
--         WHERE pst.tipo_postagem <> 'VIDEO'
--     )
-- );