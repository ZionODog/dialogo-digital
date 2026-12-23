"""Regras de negócio puras: prazo da postagem e lacre da assinatura."""
import hashlib
import hmac
from datetime import date, timedelta

PRAZO_DIAS = {"DDS": 1, "DSQ": 7}  # diário de segurança, semanal de qualidade


def expirou(data_postagem: str, tipo: str, hoje: date) -> bool:
    """O DDS vale no próprio dia; o DSQ, por sete dias contando o da postagem."""
    return hoje >= date.fromisoformat(data_postagem) + timedelta(days=PRAZO_DIAS[tipo])


def lacrar(chave: str, postagem_id: int, re: str, data_hora: str, imagem: bytes) -> str:
    """HMAC da assinatura. Sem a chave, quem altera o banco não refaz o lacre."""
    mensagem = f"{postagem_id}|{re.upper()}|{data_hora}|".encode() + hashlib.sha256(imagem).digest()
    return hmac.new(chave.encode(), mensagem, hashlib.sha256).hexdigest()


def lacre_valido(chave: str, linha) -> bool:
    esperado = lacrar(
        chave, linha["postagem_id"], linha["usuario_re"],
        linha["data_hora_assinatura"], linha["assinatura_imagem"],
    )
    return hmac.compare_digest(esperado, linha["hash_assinatura"])
