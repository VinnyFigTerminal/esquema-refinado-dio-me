-- Modelo relacional de e-commerce. Executavel em SQLite 3.
PRAGMA foreign_keys = ON;

CREATE TABLE cliente (
 id INTEGER PRIMARY KEY,
 tipo TEXT NOT NULL CHECK (tipo IN ('PF', 'PJ')),
 nome TEXT,
 cpf TEXT UNIQUE,
 razao_social TEXT,
 cnpj TEXT UNIQUE,
 endereco TEXT NOT NULL,
 CONSTRAINT cliente_pf_ou_pj CHECK (
   (tipo = 'PF' AND nome IS NOT NULL AND length(trim(nome)) > 0
    AND cpf IS NOT NULL AND length(cpf) = 11 AND cpf NOT GLOB '*[^0-9]*'
    AND razao_social IS NULL AND cnpj IS NULL)
   OR
   (tipo = 'PJ' AND razao_social IS NOT NULL AND length(trim(razao_social)) > 0
    AND cnpj IS NOT NULL AND length(cnpj) = 14 AND cnpj NOT GLOB '*[^0-9]*'
    AND nome IS NULL AND cpf IS NULL)
 )
);

CREATE TABLE produto (
 id INTEGER PRIMARY KEY,
 categoria TEXT NOT NULL,
 descricao TEXT NOT NULL,
 valor_centavos INTEGER NOT NULL CHECK (typeof(valor_centavos) = 'integer' AND valor_centavos >= 0)
);
CREATE TABLE fornecedor (
 id INTEGER PRIMARY KEY,
 razao_social TEXT NOT NULL,
 cnpj TEXT NOT NULL UNIQUE CHECK (length(cnpj) = 14 AND cnpj NOT GLOB '*[^0-9]*')
);
CREATE TABLE fornecedor_produto (
 fornecedor_id INTEGER NOT NULL REFERENCES fornecedor(id),
 produto_id INTEGER NOT NULL REFERENCES produto(id),
 PRIMARY KEY (fornecedor_id, produto_id)
);
CREATE TABLE estoque (
 id INTEGER PRIMARY KEY,
 local TEXT NOT NULL
);
CREATE TABLE produto_estoque (
 produto_id INTEGER NOT NULL REFERENCES produto(id),
 estoque_id INTEGER NOT NULL REFERENCES estoque(id),
 quantidade INTEGER NOT NULL CHECK (typeof(quantidade) = 'integer' AND quantidade >= 0),
 PRIMARY KEY (produto_id, estoque_id)
);
CREATE TABLE pedido (
 id INTEGER PRIMARY KEY,
 cliente_id INTEGER NOT NULL REFERENCES cliente(id),
 criado_em TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 status TEXT NOT NULL DEFAULT 'CRIADO'
  CHECK (status IN ('CRIADO','CONFIRMADO','ENVIADO','CONCLUIDO','CANCELADO')),
 descricao TEXT,
 endereco_entrega TEXT NOT NULL,
 frete_centavos INTEGER NOT NULL DEFAULT 0 CHECK (typeof(frete_centavos) = 'integer' AND frete_centavos >= 0),
 UNIQUE (id, cliente_id)
);
CREATE TABLE item_pedido (
 pedido_id INTEGER NOT NULL REFERENCES pedido(id),
 produto_id INTEGER NOT NULL REFERENCES produto(id),
 quantidade INTEGER NOT NULL CHECK (typeof(quantidade) = 'integer' AND quantidade > 0),
 preco_unitario_centavos INTEGER NOT NULL CHECK (typeof(preco_unitario_centavos) = 'integer' AND preco_unitario_centavos >= 0),
 PRIMARY KEY (pedido_id, produto_id)
);
CREATE TABLE forma_pagamento (
 id INTEGER PRIMARY KEY,
 cliente_id INTEGER NOT NULL REFERENCES cliente(id),
 tipo TEXT NOT NULL CHECK (tipo IN ('CARTAO','PIX','BOLETO')),
 apelido TEXT NOT NULL,
 token_provedor TEXT,
 UNIQUE (id, cliente_id)
);
CREATE TABLE pagamento (
 id INTEGER PRIMARY KEY,
 pedido_id INTEGER NOT NULL,
 cliente_id INTEGER NOT NULL,
 forma_pagamento_id INTEGER NOT NULL,
 valor_centavos INTEGER NOT NULL CHECK (typeof(valor_centavos) = 'integer' AND valor_centavos > 0),
 status TEXT NOT NULL DEFAULT 'PENDENTE'
  CHECK (status IN ('PENDENTE','APROVADO','RECUSADO','ESTORNADO')),
 criado_em TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (pedido_id, cliente_id) REFERENCES pedido(id, cliente_id),
 FOREIGN KEY (forma_pagamento_id, cliente_id) REFERENCES forma_pagamento(id, cliente_id)
);
CREATE TABLE entrega (
 id INTEGER PRIMARY KEY,
 pedido_id INTEGER NOT NULL UNIQUE REFERENCES pedido(id),
 status TEXT NOT NULL DEFAULT 'PREPARANDO'
  CHECK (status IN ('PREPARANDO','POSTADA','EM_TRANSITO','ENTREGUE','DEVOLVIDA','CANCELADA')),
 transportadora TEXT,
 codigo_rastreio TEXT,
 UNIQUE (transportadora, codigo_rastreio),
 CHECK (codigo_rastreio IS NULL OR
   (length(trim(codigo_rastreio)) > 0 AND transportadora IS NOT NULL AND length(trim(transportadora)) > 0)),
 CHECK (status IN ('PREPARANDO','CANCELADA') OR codigo_rastreio IS NOT NULL)
);
