CREATE TABLE IF NOT EXISTS users (
    re          TEXT PRIMARY KEY COLLATE NOCASE,
    nome        TEXT NOT NULL,
    senha       TEXT NOT NULL,
    permissao   TEXT NOT NULL DEFAULT 'user' CHECK (permissao IN ('user', 'admin')),
    funcao      TEXT NOT NULL,
    localidade  TEXT NOT NULL,
    -- Muda a cada troca de senha e invalida as sessões abertas.
    versao_sessao INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS postagens (
    id                    INTEGER PRIMARY KEY AUTOINCREMENT,
    data_postagem         TEXT NOT NULL,
    titulo                TEXT NOT NULL,
    arquivo_postagem      TEXT NOT NULL,
    nome_arquivo_original TEXT NOT NULL,
    tipo_dialogo          TEXT NOT NULL CHECK (tipo_dialogo IN ('DDS', 'DSQ')),
    localidade            TEXT NOT NULL,
    UNIQUE (data_postagem, tipo_dialogo, localidade)
);

CREATE TABLE IF NOT EXISTS assinaturas (
    id                   INTEGER PRIMARY KEY AUTOINCREMENT,
    postagem_id          INTEGER NOT NULL REFERENCES postagens (id),
    usuario_re           TEXT NOT NULL COLLATE NOCASE REFERENCES users (re),
    data_hora_assinatura TEXT NOT NULL,
    assinatura_imagem    BLOB NOT NULL,
    hash_assinatura      TEXT NOT NULL,
    UNIQUE (postagem_id, usuario_re)
);
