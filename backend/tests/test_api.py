import base64
import io
import sqlite3
from datetime import date, datetime, timedelta

import pytest

import app as modulo
from app import create_app
from regras import expirou

SENHA = "senha-de-teste"
HOJE = date(2026, 3, 10)
PNG = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"traco").decode()


@pytest.fixture()
def client(tmp_path, monkeypatch):
    monkeypatch.setattr(modulo, "agora", lambda: datetime(2026, 3, 10, 9, tzinfo=modulo.FUSO))
    app = create_app({
        "SECRET_KEY": "teste", "DATABASE": str(tmp_path / "t.db"),
        "UPLOAD_FOLDER": str(tmp_path / "up"),
    })
    r = app.test_cli_runner().invoke(
        args=["criar-admin", "ADM", "Admin", "Unidade A", "--password", SENHA])
    assert r.exit_code == 0, r.output
    client = app.test_client()
    client.banco = tmp_path / "t.db"
    admin = entrar(client, "ADM")
    for re, unidade in [("u1", "Unidade A"), ("u2", "Unidade B")]:
        dados = {"re": re, "nome": re, "senha": SENHA, "funcao": "Auxiliar", "localidade": unidade}
        assert client.post("/register", json=dados, headers=admin).status_code == 201
    return client


def entrar(client, re, senha=SENHA):
    r = client.post("/login", json={"re": re, "senha": senha})
    assert r.status_code == 200
    assert "senha" not in r.json["user"]
    return {"Authorization": f"Bearer {r.json['token']}"}


def postar(client, tipo="DDS", data=HOJE, conteudo=b"%PDF-1.4 teste", unidade="Unidade A", quem="ADM"):
    return client.post("/add_post", headers=entrar(client, quem), data={
        "data_postagem": data.isoformat(), "titulo": "Uso de EPI", "tipo_dialogo": tipo,
        "localidade": unidade, "arquivo": (io.BytesIO(conteudo), "aula.pdf"),
    })


def buscar(client, cabecalho, tipo="DDS", **extra):
    return client.get("/get_post", headers=cabecalho,
                      query_string={"data": HOJE.isoformat(), "tipo": tipo, **extra})


def assinar(client, cabecalho, post_id=1, **extra):
    return client.post("/add_signature", headers=cabecalho,
                       json={"postagem_id": post_id, "assinatura_base64": PNG, **extra})


@pytest.mark.parametrize("metodo,rota", [
    ("post", "/register"), ("post", "/reset_password"), ("post", "/add_post"),
    ("get", "/get_post"), ("get", "/posts/1/link"), ("post", "/add_signature"),
    ("get", "/verify_signatures"),
])
def test_rotas_exigem_login(client, metodo, rota):
    assert getattr(client, metodo)(rota).status_code == 401


def test_usuario_comum_nao_troca_senha_de_ninguem(client):
    dados = {"re": "ADM", "nova_senha": "outra-senha-123"}
    assert client.post("/reset_password", json=dados).status_code == 401
    assert client.post("/reset_password", json=dados, headers=entrar(client, "u1")).status_code == 403
    entrar(client, "ADM")  # a senha original continua valendo


def test_reset_encerra_sessoes_antigas(client):
    antiga = entrar(client, "u1")
    dados = {"re": "u1", "nova_senha": "outra-senha-123"}
    assert client.post("/reset_password", json=dados, headers=entrar(client, "ADM")).status_code == 200
    assert buscar(client, antiga).status_code == 401
    entrar(client, "u1", "outra-senha-123")


def test_postagem_so_admin_pdf_e_sem_duplicar(client):
    assert postar(client, quem="u1").status_code == 403
    assert postar(client, conteudo=b"MZ executavel").status_code == 400
    assert postar(client, tipo="../../etc").status_code == 400
    assert postar(client).status_code == 201
    assert postar(client).status_code == 409


def test_cada_unidade_ve_apenas_a_sua(client):
    postar(client)
    outra = entrar(client, "u2")
    assert buscar(client, entrar(client, "u1")).status_code == 200
    assert buscar(client, outra, localidade="Unidade A").status_code == 404
    assert client.get("/posts/1/link", headers=outra).status_code == 404
    assert assinar(client, outra).status_code == 404


def test_link_do_arquivo_e_temporario(client, monkeypatch):
    postar(client)
    url = client.get("/posts/1/link", headers=entrar(client, "u1")).json["url"]
    r = client.get(url)
    assert r.status_code == 200 and r.data.startswith(b"%PDF-")
    monkeypatch.setattr(modulo, "VALIDADE_LINK", -1)
    assert client.get(url).status_code == 403


def test_assinatura_usa_a_sessao_e_e_unica(client):
    postar(client)
    u1 = entrar(client, "u1")
    assert assinar(client, u1, usuario_re="u2").status_code == 201
    assert assinar(client, u1).status_code == 409
    assert buscar(client, u1).json["post"]["assinado_pelo_usuario"] is True
    lista = verificar(client)
    assert lista == [{"re": "u1", "nome": "u1", "assinado": True, "integra": True}]


def verificar(client):
    return client.get("/verify_signatures", headers=entrar(client, "ADM"), query_string={
        "data": HOJE.isoformat(), "tipo": "DDS", "localidade": "Unidade A"}).json["assinaturas"]


def test_adulteracao_no_banco_e_detectada(client):
    postar(client)
    assinar(client, entrar(client, "u1"))
    with sqlite3.connect(client.banco) as conn:
        conn.execute("UPDATE assinaturas SET data_hora_assinatura = '2026-03-10T07:00:00-03:00'")
    assert verificar(client)[0]["integra"] is False


def test_prazos(client):
    dia = HOJE.isoformat()
    assert not expirou(dia, "DDS", HOJE) and expirou(dia, "DDS", HOJE + timedelta(1))
    assert not expirou(dia, "DSQ", HOJE + timedelta(6)) and expirou(dia, "DSQ", HOJE + timedelta(7))
    postar(client, tipo="DSQ", data=HOJE - timedelta(3))
    assert buscar(client, entrar(client, "u1"), tipo="DSQ").status_code == 200
    postar(client, data=HOJE - timedelta(1))
    assert assinar(client, entrar(client, "ADM"), post_id=2).status_code == 403


def test_assinatura_invalida(client):
    postar(client)
    u1 = entrar(client, "u1")
    for ruim in ["###", base64.b64encode(b"texto").decode()]:
        assert assinar(client, u1, assinatura_base64=ruim).status_code == 400
