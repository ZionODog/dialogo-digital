# Diálogo Digital

Publicação e assinatura digital de diálogos de segurança (DDS, diário) e de qualidade (DSQ, semanal), no lugar das listas de presença em papel. App em Flutter e API em Flask.

> Versão pública, revista e sem marca, de um projeto que desenvolvi. Nomes, unidades e dados são fictícios.

## Como funciona

1. O administrador publica o PDF do dia para uma unidade.
2. Cada pessoa vê apenas o diálogo da própria unidade, lê e assina na tela.
3. O administrador acompanha quem assinou e se o registro continua íntegro.

## Decisões técnicas

- **Lacre com HMAC.** Cada assinatura guarda um HMAC-SHA256 da imagem, da pessoa, da postagem e do horário. Um hash simples poderia ser recalculado por quem alterasse o banco; sem a chave do servidor, a adulteração aparece na conferência.
- **Quem assina é o dono da sessão.** A API ignora qualquer RE enviado no corpo.
- **PDF por link temporário.** O arquivo abre fora do app, sem o token de login, então a API gera um link assinado que vale 5 minutos.
- **Trocar a senha encerra as sessões.** Só administradores redefinem senhas.
- **Duplicidade no banco.** Restrições `UNIQUE` impedem dois diálogos iguais ou duas assinaturas, mesmo com chamadas simultâneas.

## Como rodar

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate        # Linux e macOS: source .venv/bin/activate
pip install -r requirements-dev.txt
copy .env.example .env        # Linux e macOS: cp
```

Preencha `SECRET_KEY` no `.env` (o próprio arquivo mostra como gerar) e crie o administrador:

```bash
flask criar-admin 1001 "Seu Nome" "Unidade A"
flask run
```

App, com o emulador Android aberto:

```bash
cd app
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:5000
```

Testes: `pytest`, dentro de `backend`.

## Limitações

- O lacre mostra que o registro não mudou no banco. Não equivale a uma assinatura com certificado digital.
- Não há limite de tentativas de login nem HTTPS. Em produção, isso fica no proxy, com um servidor WSGI no lugar do `flask run`.
- As unidades são uma lista fixa em `app/lib/core/config.dart`.
- As telas do app não têm testes automatizados.
