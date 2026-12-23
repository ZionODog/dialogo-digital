import base64
import binascii
import os
import secrets
import sqlite3
import uuid
from datetime import date, datetime
from functools import wraps
from pathlib import Path
from zoneinfo import ZoneInfo

import click
from dotenv import load_dotenv
from flask import Flask, g, jsonify, request, send_file, url_for
from itsdangerous import BadSignature, URLSafeTimedSerializer
from werkzeug.exceptions import HTTPException
from werkzeug.security import check_password_hash, generate_password_hash

from regras import PRAZO_DIAS, expirou, lacrar, lacre_valido

VALIDADE_TOKEN = 8 * 60 * 60
VALIDADE_LINK = 5 * 60
SENHA_MINIMA = 8
FUSO = ZoneInfo("America/Sao_Paulo")
HASH_FALSO = generate_password_hash(secrets.token_hex(16))
ASSINATURA_PNG = b"\x89PNG\r\n\x1a\n"


class ErroApi(Exception):
    def __init__(self, mensagem: str, status: int = 400):
        super().__init__(mensagem)
        self.mensagem = mensagem
        self.status = status


def agora() -> datetime:
    return datetime.now(FUSO)


def obrigatorios(dados, *nomes: str) -> list[str]:
    valores = []
    for nome in nomes:
        valor = dados.get(nome) if dados else None
        if not isinstance(valor, str) or not valor.strip():
            raise ErroApi(f"O campo '{nome}' é obrigatório.")
        valores.append(valor if "senha" in nome else valor.strip())
    return valores


def corpo_json() -> dict:
    dados = request.get_json(silent=True)
    if not isinstance(dados, dict):
        raise ErroApi("Envie um JSON válido.")
    return dados


def validar_data_e_tipo(data: str, tipo: str) -> None:
    if tipo not in PRAZO_DIAS:
        raise ErroApi("Tipo de diálogo inválido.")
    try:
        if date.fromisoformat(data).isoformat() != data:
            raise ValueError
    except ValueError:
        raise ErroApi("Data inválida. Use AAAA-MM-DD.")


def create_app(config: dict | None = None) -> Flask:
    load_dotenv()
    app = Flask(__name__)
    app.config.update(
        SECRET_KEY=os.getenv("SECRET_KEY"),
        DATABASE=os.getenv("DATABASE", "dialogos.db"),
        UPLOAD_FOLDER=os.getenv("UPLOAD_FOLDER", "uploads"),
        MAX_CONTENT_LENGTH=20 * 1024 * 1024,
    )
    app.config.update(config or {})
    if not app.config["SECRET_KEY"]:
        raise RuntimeError("Defina SECRET_KEY no .env (veja o .env.example).")
    chave = app.config["SECRET_KEY"]
    pasta = Path(app.config["UPLOAD_FOLDER"]).resolve()
    pasta.mkdir(parents=True, exist_ok=True)
    sessoes = URLSafeTimedSerializer(chave, salt="login")
    links = URLSafeTimedSerializer(chave, salt="arquivo")

    # --- Banco ---
    def db() -> sqlite3.Connection:
        if "db" not in g:
            g.db = sqlite3.connect(app.config["DATABASE"])
            g.db.row_factory = sqlite3.Row
            g.db.execute("PRAGMA foreign_keys = ON")
        return g.db

    @app.teardown_appcontext
    def _fechar(_):
        conexao = g.pop("db", None)
        if conexao is not None:
            conexao.close()

    with app.app_context():
        db().executescript((Path(__file__).parent / "schema.sql").read_text(encoding="utf-8"))

    # --- Erros: detalhes internos ficam no log, nunca na resposta ---
    @app.errorhandler(ErroApi)
    def _erro_api(erro):
        return jsonify(status="error", message=erro.mensagem), erro.status

    @app.errorhandler(HTTPException)
    def _erro_http(erro):
        return jsonify(status="error", message=erro.name), erro.code

    @app.errorhandler(Exception)
    def _erro_inesperado(_):
        app.logger.exception("Erro não tratado")
        return jsonify(status="error", message="Erro interno."), 500

    # --- Autenticação ---
    def exige_login(admin: bool = False):
        def decorador(funcao):
            @wraps(funcao)
            def interno(*args, **kwargs):
                esquema, _, token = request.headers.get("Authorization", "").partition(" ")
                if esquema != "Bearer":
                    raise ErroApi("Faça login.", 401)
                try:
                    dados = sessoes.loads(token, max_age=VALIDADE_TOKEN)
                except BadSignature:
                    raise ErroApi("Sessão inválida ou expirada.", 401)
                usuario = db().execute(
                    "SELECT * FROM users WHERE re = ? AND versao_sessao = ?",
                    (dados["re"], dados["v"]),
                ).fetchone()
                if usuario is None:
                    raise ErroApi("Sessão inválida ou expirada.", 401)
                if admin and usuario["permissao"] != "admin":
                    raise ErroApi("Apenas administradores.", 403)
                g.usuario = usuario
                return funcao(*args, **kwargs)
            return interno
        return decorador

    def gerar_hash(senha: str) -> str:
        if len(senha) < SENHA_MINIMA:
            raise ErroApi(f"A senha precisa ter ao menos {SENHA_MINIMA} caracteres.")
        return generate_password_hash(senha)

    def inserir_usuario(re, nome, senha, funcao, localidade, permissao):
        try:
            with db() as conn:
                conn.execute(
                    "INSERT INTO users (re, nome, senha, permissao, funcao, localidade) "
                    "VALUES (?, ?, ?, ?, ?, ?)",
                    (re, nome, gerar_hash(senha), permissao, funcao, localidade),
                )
        except sqlite3.IntegrityError:
            raise ErroApi("O RE informado já está cadastrado.", 409)

    @app.post("/login")
    def login():
        re, senha = obrigatorios(corpo_json(), "re", "senha")
        usuario = db().execute("SELECT * FROM users WHERE re = ?", (re,)).fetchone()
        hash_salvo = usuario["senha"] if usuario else HASH_FALSO
        if not check_password_hash(hash_salvo, senha) or usuario is None:
            raise ErroApi("Credenciais inválidas.", 401)
        publico = {c: usuario[c] for c in ("re", "nome", "permissao", "funcao", "localidade")}
        token = sessoes.dumps({"re": usuario["re"], "v": usuario["versao_sessao"]})
        return jsonify(status="success", token=token, user=publico)

    @app.post("/register")
    @exige_login(admin=True)
    def register():
        campos = obrigatorios(corpo_json(), "re", "nome", "senha", "funcao", "localidade")
        inserir_usuario(*campos, permissao="user")
        return jsonify(status="success", message="Usuário criado com sucesso!"), 201

    @app.post("/reset_password")
    @exige_login(admin=True)
    def reset_password():
        re, nova = obrigatorios(corpo_json(), "re", "nova_senha")
        with db() as conn:
            alteradas = conn.execute(
                "UPDATE users SET senha = ?, versao_sessao = versao_sessao + 1 WHERE re = ?",
                (gerar_hash(nova), re),
            ).rowcount
        if alteradas == 0:
            raise ErroApi("Usuário não encontrado.", 404)
        return jsonify(status="success", message="Senha redefinida com sucesso!")

    # --- Postagens ---
    @app.post("/add_post")
    @exige_login(admin=True)
    def add_post():
        data, titulo, tipo, localidade = obrigatorios(
            request.form, "data_postagem", "titulo", "tipo_dialogo", "localidade"
        )
        validar_data_e_tipo(data, tipo)
        arquivo = request.files.get("arquivo")
        if arquivo is None or not arquivo.filename:
            raise ErroApi("Nenhum arquivo enviado.")
        conteudo = arquivo.read()
        if not conteudo.startswith(b"%PDF-"):
            raise ErroApi("O arquivo precisa ser um PDF.")
        nome_unico = f"{uuid.uuid4().hex}.pdf"
        try:
            with db() as conn:
                conn.execute(
                    "INSERT INTO postagens (data_postagem, titulo, arquivo_postagem, "
                    "nome_arquivo_original, tipo_dialogo, localidade) VALUES (?, ?, ?, ?, ?, ?)",
                    (data, titulo, nome_unico, arquivo.filename, tipo, localidade),
                )
                # Dentro da transação: se o disco falhar, o registro é desfeito.
                (pasta / nome_unico).write_bytes(conteudo)
        except sqlite3.IntegrityError:
            raise ErroApi(f"Já existe um {tipo} para '{localidade}' nesta data.", 409)
        return jsonify(status="success", message=f"{tipo} adicionado com sucesso!"), 201

    def postagem_visivel(post_id: int) -> sqlite3.Row:
        post = db().execute("SELECT * FROM postagens WHERE id = ?", (post_id,)).fetchone()
        admin = g.usuario["permissao"] == "admin"
        # Mesmo 404 para "não existe" e "é de outra unidade".
        if post is None or not (admin or post["localidade"] == g.usuario["localidade"]):
            raise ErroApi("Postagem não encontrada.", 404)
        if not admin and expirou(post["data_postagem"], post["tipo_dialogo"], agora().date()):
            raise ErroApi("Esta postagem expirou.", 403)
        return post

    @app.get("/get_post")
    @exige_login()
    def get_post():
        data, tipo = obrigatorios(request.args, "data", "tipo")
        validar_data_e_tipo(data, tipo)
        localidade = g.usuario["localidade"]
        if g.usuario["permissao"] == "admin":
            localidade = request.args.get("localidade") or localidade
        # Um DSQ publicado na segunda continua aparecendo durante a semana.
        achado = db().execute(
            "SELECT id FROM postagens WHERE tipo_dialogo = ? AND localidade = ? "
            "AND data_postagem <= ? AND data_postagem > date(?, ?) "
            "ORDER BY data_postagem DESC LIMIT 1",
            (tipo, localidade, data, data, f"-{PRAZO_DIAS[tipo]} days"),
        ).fetchone()
        if achado is None:
            raise ErroApi("Nenhuma postagem encontrada.", 404)
        post = postagem_visivel(achado["id"])
        assinado = db().execute(
            "SELECT 1 FROM assinaturas WHERE postagem_id = ? AND usuario_re = ?",
            (post["id"], g.usuario["re"]),
        ).fetchone()
        return jsonify(status="success", post={
            "id": post["id"], "titulo": post["titulo"],
            "data_postagem": post["data_postagem"], "tipo_dialogo": tipo,
            "assinado_pelo_usuario": assinado is not None,
            "expirado": expirou(post["data_postagem"], tipo, agora().date()),
        })

    @app.get("/posts/<int:post_id>/link")
    @exige_login()
    def gerar_link(post_id):
        """Link curto e temporário, porque o PDF abre no navegador, sem o token."""
        post = postagem_visivel(post_id)
        return jsonify(url=url_for("get_post_file", token=links.dumps(post["id"]), _external=True))

    @app.get("/arquivos/<token>")
    def get_post_file(token):
        try:
            post_id = links.loads(token, max_age=VALIDADE_LINK)
        except BadSignature:
            raise ErroApi("Link inválido ou expirado.", 403)
        post = db().execute(
            "SELECT arquivo_postagem FROM postagens WHERE id = ?", (post_id,)
        ).fetchone()
        caminho = pasta / post["arquivo_postagem"] if post else None
        if caminho is None or not caminho.is_file():
            raise ErroApi("Arquivo não encontrado.", 404)
        return send_file(caminho, mimetype="application/pdf")

    # --- Assinaturas ---
    @app.post("/add_signature")
    @exige_login()
    def add_signature():
        dados = corpo_json()
        post_id = dados.get("postagem_id")
        if type(post_id) is not int:
            raise ErroApi("O campo 'postagem_id' é obrigatório.")
        (codificada,) = obrigatorios(dados, "assinatura_base64")
        try:
            imagem = base64.b64decode(codificada, validate=True)
        except binascii.Error:
            raise ErroApi("Assinatura inválida.")
        if not imagem.startswith(ASSINATURA_PNG):
            raise ErroApi("A assinatura precisa ser uma imagem PNG.")
        post = postagem_visivel(post_id)
        if expirou(post["data_postagem"], post["tipo_dialogo"], agora().date()):
            raise ErroApi("Esta postagem expirou e não pode mais ser assinada.", 403)
        # Quem assina é sempre o dono da sessão, nunca um RE enviado pelo cliente.
        re, momento = g.usuario["re"], agora().isoformat(timespec="seconds")
        lacre = lacrar(chave, post_id, re, momento, imagem)
        try:
            with db() as conn:
                conn.execute(
                    "INSERT INTO assinaturas (postagem_id, usuario_re, data_hora_assinatura, "
                    "assinatura_imagem, hash_assinatura) VALUES (?, ?, ?, ?, ?)",
                    (post_id, re, momento, imagem, lacre),
                )
        except sqlite3.IntegrityError:
            raise ErroApi("Você já assinou este diálogo.", 409)
        return jsonify(status="success", message="Assinatura registrada com sucesso!", hash=lacre), 201

    @app.get("/verify_signatures")
    @exige_login(admin=True)
    def verify_signatures():
        data, tipo, localidade = obrigatorios(request.args, "data", "tipo", "localidade")
        validar_data_e_tipo(data, tipo)
        post = db().execute(
            "SELECT id, titulo FROM postagens "
            "WHERE data_postagem = ? AND tipo_dialogo = ? AND localidade = ?",
            (data, tipo, localidade),
        ).fetchone()
        if post is None:
            raise ErroApi("Nenhuma postagem encontrada para estes filtros.", 404)
        feitas = {
            linha["usuario_re"].upper(): lacre_valido(chave, linha)
            for linha in db().execute("SELECT * FROM assinaturas WHERE postagem_id = ?", (post["id"],))
        }
        pessoas = db().execute(
            "SELECT re, nome FROM users WHERE localidade = ? AND permissao = 'user' ORDER BY nome",
            (localidade,),
        )
        return jsonify(status="success", post_info=dict(post), assinaturas=[{
            "re": p["re"], "nome": p["nome"],
            "assinado": p["re"].upper() in feitas,
            "integra": feitas.get(p["re"].upper()),
        } for p in pessoas])

    # --- Comando de terminal ---
    @app.cli.command("criar-admin")
    @click.argument("re")
    @click.argument("nome")
    @click.argument("localidade")
    @click.password_option()
    def criar_admin(re, nome, localidade, password):
        try:
            inserir_usuario(re, nome, password, "Administração", localidade, "admin")
        except ErroApi as erro:
            raise click.ClickException(erro.mensagem)
        click.echo(f"Administrador '{re}' criado.")

    return app
