-- Objetivo: manter a coluna quantidade_likes da tabela postagem sincronizada
-- com os registros da tabela postagem_like por meio de um gatilho em PostgreSQL.
-- SGBD alvo: PostgreSQL 13+ (linguagem PL/pgSQL).

SET search_path TO plataforma_videos;

CREATE OR REPLACE FUNCTION fn_atualiza_quantidade_likes()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE postagem
        SET quantidade_likes = quantidade_likes + 1
        WHERE postagem_id = NEW.postagem_id;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE postagem
        SET quantidade_likes = GREATEST(quantidade_likes - 1, 0)
        WHERE postagem_id = OLD.postagem_id;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_atualiza_quantidade_likes ON postagem_like;

CREATE TRIGGER trg_atualiza_quantidade_likes
AFTER INSERT OR DELETE ON postagem_like
FOR EACH ROW
EXECUTE FUNCTION fn_atualiza_quantidade_likes();

CREATE OR REPLACE PROCEDURE sp_recalcula_likes_postagem(IN p_postagem_id BIGINT)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE postagem p
    SET quantidade_likes = COALESCE(sub.qtd, 0)
    FROM (
        SELECT postagem_id, COUNT(*) AS qtd
        FROM postagem_like
        WHERE postagem_id = p_postagem_id
        GROUP BY postagem_id
    ) sub
    WHERE p.postagem_id = p_postagem_id;
END;
$$;

