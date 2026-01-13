"""Aplicação CLI simples para consultar e atualizar o banco plataforma_videos.
Utiliza psycopg2 (sem ORM) e demonstra consultas parametrizadas e o gatilho de likes.
"""
from __future__ import annotations

import sys
from typing import Sequence

import psycopg2
from psycopg2 import OperationalError, IntegrityError
from psycopg2.extras import DictCursor

DB_NAME = "trabtabela"
DB_USER = "postgres"
DB_PASSWORD = "postgres"
DB_HOST = "localhost"
DB_PORT = 6267


def get_connection():
    """Abre uma conexão com o banco e define o search_path para plataforma_videos."""
    conn = psycopg2.connect(
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASSWORD,
        host=DB_HOST,
        port=DB_PORT,
    )
    # Garante que as tabelas sem schema qualificado serão resolvidas em plataforma_videos
    with conn.cursor() as cur:
        cur.execute("SET search_path TO plataforma_videos;")
    return conn


def prompt_int(message: str) -> int:
    while True:
        try:
            return int(input(message).strip())
        except ValueError:
            print("Valor inválido. Informe um número inteiro.")


def prompt_float(message: str) -> float:
    while True:
        try:
            return float(input(message).strip().replace(",", "."))
        except ValueError:
            print("Valor inválido. Utilize ponto ou vírgula para casas decimais.")


def print_rows(rows: Sequence[DictCursor]) -> None:
    if not rows:
        print("Nenhum registro encontrado.\n")
        return

    headers = list(rows[0].keys())
    widths = {h: len(h) for h in headers}
    for row in rows:
        for h in headers:
            value = row[h]
            widths[h] = max(widths[h], len(str(value)) if value is not None else 0)

    header_line = " | ".join(f"{h:<{widths[h]}}" for h in headers)
    separator = "-+-".join("-" * widths[h] for h in headers)
    print(header_line)
    print(separator)

    for row in rows:
        line = " | ".join(
            f"{(str(row[h]) if row[h] is not None else ''):<{widths[h]}}" for h in headers
        )
        print(line)
    print()


def comentarios_recentes_por_usuario(conn) -> None:
    """Consulta 08: 20 comentários mais recentes de um usuário."""
    usuario_id = prompt_int("ID do usuário para filtrar os 20 comentários mais recentes: ")
    sql = """
        SELECT u.usuario_id,
               u.nome AS autor,
               p.postagem_id,
               p.hora_postagem,
               cm.conteudo,
               cm.data_publicacao
        FROM comentario cm
        JOIN usuario u USING (usuario_id)
        JOIN postagem p USING (postagem_id)
        WHERE u.usuario_id = %s
        ORDER BY cm.data_publicacao DESC
        LIMIT 20;
    """
    with conn.cursor(cursor_factory=DictCursor) as cur:
        cur.execute(sql, (usuario_id,))
        rows = cur.fetchall()
    print_rows(rows)


def videos_com_legendas(conn, min_legendas: int) -> None:
    """Consulta 10 adaptada: vídeos padrão com pelo menos min_legendas idiomas de legenda."""
    sql = """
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
        HAVING COUNT(DISTINCT vl.idioma) >= %s
        ORDER BY idiomas_disponiveis DESC, v.titulo;
    """
    with conn.cursor(cursor_factory=DictCursor) as cur:
        cur.execute(sql, (min_legendas,))
        rows = cur.fetchall()
    print_rows(rows)

def playlist_categoria(conn, categoria: str) -> None:
    """Consulta Nova: Playlists que possuem vídeos de uma categoria selecionada."""
    sql = """
        SELECT
            p.playlist_id,
            p.nome AS playlist,
            c.categoria,
            COUNT(DISTINCT v.postagem_id) AS quantidade_videos
        FROM playlist p
        JOIN playlist_video pv USING (playlist_id)
        JOIN video v USING (postagem_id)
        JOIN video_categoria c USING (postagem_id)
        WHERE c.categoria = %s
        GROUP BY p.playlist_id, p.nome, c.categoria
        ORDER BY p.nome;
    """
    with conn.cursor(cursor_factory=DictCursor) as cur:
        cur.execute(sql, (categoria,))
        rows = cur.fetchall()
    print_rows(rows)


def videos_acima_da_media(conn) -> None:
    """Consulta 05: vídeos com visualizações X% acima da média do canal."""
    percentual = prompt_float(
        "Percentual acima da média desejado (ex: 30 para 30%% acima): "
    )
    fator = 1 + (percentual / 100)

    sql = """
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
        WHERE v.numero_visualizacoes >= m.media_views * %s
        ORDER BY v.numero_visualizacoes DESC;
    """
    with conn.cursor(cursor_factory=DictCursor) as cur:
        cur.execute(sql, (fator,))
        rows = cur.fetchall()
    print_rows(rows)


def inserir_like(conn) -> None:
    """Insere um like e deixa o gatilho de atualização de likes da postagem trabalhar."""
    usuario_id = prompt_int("Informe o usuario_id: ")
    postagem_id = prompt_int("Informe o postagem_id: ")
    sql = """
        INSERT INTO postagem_like (usuario_id, postagem_id, data_like)
        VALUES (%s, %s, CURRENT_TIMESTAMP);
    """
    with conn.cursor() as cur:
        try:
            cur.execute(sql, (usuario_id, postagem_id))
            conn.commit()
            print(
                "Like registrado com sucesso. "
                "Use a consulta na tabela postagem para verificar o gatilho.\n"
            )
        except IntegrityError as exc:
            conn.rollback()
            print(f"Não foi possível inserir o like: {exc.diag.message_primary}\n")
            
def recalcular_likes_postagem(conn) -> None:
    """Executa o procedimento armazenado para recalcular quantidade_likes de uma postagem."""
    postagem_id = prompt_int("Informe o postagem_id para recalcular os likes: ")

    sql = "CALL sp_recalcula_likes_postagem(%s);"
    with conn.cursor() as cur:
        cur.execute(sql, (postagem_id,))

    conn.commit()
    print("Procedimento sp_recalcula_likes_postagem executado com sucesso.\n")


def main() -> None:
    try:
        conn = get_connection()
    except OperationalError as exc:
        print(f"Erro ao conectar ao banco: {exc}")
        sys.exit(1)

    print(f"Conectado ao banco {DB_NAME}.\n")

    try:
        while True:
            print("Menu")
            print("1 - Comentários recentes por usuário (Consulta 08)")
            print("2 - Vídeos acima da média (Consulta 05)")
            print("3 - Inserir like em uma postagem (Gatilho)")
            print("4 - Vídeos com número mínimo de legendas (Consulta 10 adaptada)")
            print("5 - Playlists com vídeos de uma categoria selecionada (Nova Consulta)")
            print("6 - Recalcular quantidade_likes de uma postagem (Procedure)")
            print("0 - Sair")
            opcao = input("Escolha uma opção: ").strip()

            if opcao == "1":
                comentarios_recentes_por_usuario(conn)
            elif opcao == "2":
                videos_acima_da_media(conn)
            elif opcao == "3":
                inserir_like(conn)
            elif opcao == "4":
                min_legendas = prompt_int(
                    "Digite o número mínimo de legendas que o vídeo deve ter: "
                )
                videos_com_legendas(conn, min_legendas)
            elif opcao == "5":
                categoria = input("Qual categoria deseja buscar? ")
                playlist_categoria(conn, categoria)
            elif opcao == "6":
                recalcular_likes_postagem(conn)
            elif opcao == "0":
                print("Saindo...")
                break
            else:
                print("Opção inválida. Tente novamente.\n")
    finally:
        conn.close()
        print("Conexão encerrada.")


if __name__ == "__main__":
    main()
