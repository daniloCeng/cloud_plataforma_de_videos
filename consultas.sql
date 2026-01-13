-- Script de consultas (visões + SELECTs) para a Etapa II
-- Pré-requisito: executar previamente tabela.sql para criar o schema plataforma_videos.

SET search_path TO plataforma_videos;

-- Visão utilitária que agrega vídeo, postagem e canal para reaproveitar
-- postagem_id, títulos, views, tipo e nome do canal em múltiplas consultas.
DROP VIEW IF EXISTS vw_video_canal_base;
CREATE VIEW vw_video_canal_base AS
SELECT v.postagem_id,
       v.titulo,
       v.numero_visualizacoes,
       v.tipo_video,
       c.canal_id,
       c.nome AS nome_canal
FROM video v
JOIN postagem p ON p.postagem_id = v.postagem_id
JOIN canal c ON c.canal_id = p.canal_id;

-- Consulta 01: Usuários que visualizaram, curtiram e comentaram o mesmo vídeo.
-- Retorna usuario_id, nome, postagem_id e título comprovando engajamento completo.
-- Garante o mesmo usuário/postagem aparecendo nas três tabelas por meio de junções explícitas.
SELECT DISTINCT u.usuario_id,
       u.nome,
       v.postagem_id,
       v.titulo
FROM usuario u
JOIN visualizacao vz
    ON vz.usuario_id = u.usuario_id
JOIN postagem_like pl
    ON pl.usuario_id = u.usuario_id
   AND pl.postagem_id = vz.postagem_id
JOIN comentario cm
    ON cm.usuario_id = u.usuario_id
   AND cm.postagem_id = vz.postagem_id
JOIN video v
    ON v.postagem_id = vz.postagem_id
ORDER BY u.usuario_id, v.postagem_id;

-- Consulta 02: Mede o alcance das playlists somando visualizações dos vídeos presentes.
-- Retorna playlist_id, nome da playlist, canal dono, contagem de vídeos distintos e total de views.
-- Agrupa apenas pelo identificador da playlist e resume os atributos textuais via MAX para simplificar.
SELECT pl.playlist_id,
       MAX(pl.nome) AS playlist,
       MAX(c.nome)  AS canal_dono,
       COUNT(DISTINCT pv.postagem_id) AS qtd_videos,
       SUM(v.numero_visualizacoes)    AS total_visualizacoes
FROM playlist pl
JOIN canal c           ON c.canal_id = pl.canal_id
JOIN playlist_video pv ON pv.playlist_id = pl.playlist_id
JOIN vw_video_canal_base v ON v.postagem_id = pv.postagem_id
GROUP BY pl.playlist_id
ORDER BY total_visualizacoes DESC;

-- Consulta 03: Calcula quantos vídeos publicados cada canal possui e a média de likes.
-- Retorna canal_id, nome, total de vídeos e média de likes.
-- Usa postagem e video para garantir apenas vídeos existentes por canal e agrupa por canal.
SELECT c.canal_id,
       c.nome,
       COUNT(v.postagem_id) AS total_videos,
       AVG(p.quantidade_likes) AS media_likes
FROM canal c
JOIN postagem p ON p.canal_id = c.canal_id
JOIN video v    ON v.postagem_id = p.postagem_id
GROUP BY c.canal_id, c.nome
ORDER BY media_likes DESC;

-- Consulta 04: Lista canais cujo volume de inscritos supera ou iguala a média global.
-- Retorna canal_id, nome e total_inscritos baseado nas instâncias fornecidas.
-- Considera canais sem inscritos via LEFT JOIN para não descartá-los do cálculo.
-- Observação: nas instâncias fornecidas todos empatam, então usar >= evita retorno vazio.
WITH inscritos_por_canal AS (
    SELECT c.canal_id,
           c.nome,
           COUNT(i.usuario_id) AS total_inscritos
    FROM canal c
    LEFT JOIN inscricao i USING (canal_id)
    GROUP BY c.canal_id, c.nome
),
media_global AS (
    SELECT AVG(total_inscritos) AS media_inscritos
    FROM inscritos_por_canal
)
SELECT ipc.canal_id,
       ipc.nome,
       ipc.total_inscritos
FROM inscritos_por_canal ipc
CROSS JOIN media_global mg
WHERE ipc.total_inscritos >= mg.media_inscritos
  AND ipc.total_inscritos > 0
ORDER BY ipc.total_inscritos DESC, ipc.nome;

-- Consulta 05: Lista vídeos com desempenho ao menos 30% acima da média de views do canal.
-- Retorna postagem_id, título, nome do canal e total de visualizações.
-- Usa CTE para calcular a média por canal antes do filtro.
WITH media_por_canal AS (
    SELECT p.canal_id,
           AVG(v.numero_visualizacoes) AS media_views
    FROM video v
    JOIN postagem p USING (postagem_id)
    GROUP BY p.canal_id
)
SELECT v.postagem_id,
       v.titulo,
       c.nome AS canal,
       v.numero_visualizacoes
FROM video v
JOIN postagem p USING (postagem_id)
JOIN canal c USING (canal_id)
JOIN media_por_canal m ON m.canal_id = c.canal_id
WHERE v.numero_visualizacoes >= m.media_views * 1.3
ORDER BY v.numero_visualizacoes DESC;

-- Consulta 06: Detecta playlists que já incorporam todos os vídeos do canal proprietário.
-- Retorna playlist_id, nome e canal para conjuntos completos de vídeos.
-- Usa duas cláusulas NOT EXISTS para implementar lógica do "todos".
SELECT pl.playlist_id,
       pl.nome AS playlist,
       c.nome  AS canal
FROM playlist pl
JOIN canal c USING (canal_id)
WHERE NOT EXISTS (
        SELECT 1
        FROM postagem p
        JOIN video v USING (postagem_id)
        WHERE p.canal_id = c.canal_id
            AND NOT EXISTS (
                        SELECT 1
                        FROM playlist_video pv2
                        WHERE pv2.playlist_id = pl.playlist_id
                            AND pv2.postagem_id = v.postagem_id
            )
);

-- Consulta 07: Resume engajamento financeiro das lives.
-- Retorna postagem_id, canal, total de mensagens e valor dos superchats.
-- Considera apenas vídeos ao vivo e consolida mensagens do chat.
SELECT vav.postagem_id,
       c.nome AS canal,
       COUNT(ch.chat_id) AS total_mensagens,
       SUM(CASE WHEN ch.superchat THEN COALESCE(ch.valor_superchat,0) ELSE 0 END) AS total_superchat
FROM video_ao_vivo vav
JOIN postagem p USING (postagem_id)
JOIN canal c USING (canal_id)
JOIN chat ch USING (postagem_id)
GROUP BY vav.postagem_id, c.nome
ORDER BY total_superchat DESC, total_mensagens DESC;

-- Consulta 08: Lista os 20 comentários mais recentes com dados do autor e da postagem.
-- Retorna usuario_id, autor, postagem, horário e conteúdo.
-- Ordena pela data mais nova e limita a 20 registros.
SELECT u.usuario_id,
       u.nome AS autor_comentario,
       p.postagem_id,
       p.hora_postagem,
       cm.conteudo,
       cm.data_publicacao
FROM comentario cm
JOIN usuario u USING (usuario_id)
JOIN postagem p USING (postagem_id)
ORDER BY cm.data_publicacao DESC
LIMIT 20;

-- Consulta 09: Destaca canais com mais de um vídeo associado à categoria de futebol.
-- Retorna apenas o nome do canal e exige duas ou mais postagens categorizadas como futebol.
-- Normaliza a categoria para evitar problemas de capitalização nos dados.
SELECT c.nome
FROM canal c
JOIN postagem p USING (canal_id)
JOIN video v USING (postagem_id)
JOIN video_categoria vc USING (postagem_id)
WHERE LOWER(vc.categoria) = 'futebol'
GROUP BY c.nome
HAVING COUNT(*) > 1
ORDER BY c.nome;

-- Consulta 10: Destaca vídeos padrão com três ou mais idiomas de legenda.
-- Retorna canal, postagem, título e quantidade de idiomas.
-- Usa junções com video_legenda para contar idiomas distintos.
SELECT c.nome AS canal,
       v.postagem_id,
       v.titulo,
       COUNT(DISTINCT vl.idioma) AS idiomas_disponiveis
FROM video_padrao vp
JOIN video v USING (postagem_id)
JOIN postagem p USING (postagem_id)
JOIN canal c USING (canal_id)
JOIN video_legenda vl USING (postagem_id)
GROUP BY c.nome, v.postagem_id, v.titulo
HAVING COUNT(DISTINCT vl.idioma) >= 3
ORDER BY idiomas_disponiveis DESC, v.titulo;