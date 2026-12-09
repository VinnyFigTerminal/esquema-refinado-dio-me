"""Valida as regras do esquema em um banco SQLite em memoria."""
import sqlite3
from pathlib import Path

db = sqlite3.connect(":memory:")
db.executescript(Path(__file__).with_name("schema.sql").read_text(encoding="utf-8"))
checks = 0

def rejeita(sql, motivo):
    global checks
    try:
        db.execute(sql)
    except sqlite3.IntegrityError:
        checks += 1
    else:
        raise AssertionError("Aceitou registro invalido: " + motivo)

db.execute("INSERT INTO cliente VALUES (1,'PF','Ana','12345678901',NULL,NULL,'Rua A')")
db.execute("INSERT INTO cliente VALUES (2,'PJ',NULL,NULL,'Loja Exemplo','12345678000199','Rua B')")
rejeita("INSERT INTO cliente VALUES (3,'PF','Ana','11111111111','Empresa','11111111000111','Rua C')", "PF e PJ juntos")
rejeita("INSERT INTO cliente VALUES (3,'PF','Ana',NULL,NULL,NULL,'Rua C')", "PF sem CPF")
rejeita("INSERT INTO cliente VALUES (3,'PJ',NULL,NULL,'Empresa',NULL,'Rua C')", "PJ sem CNPJ")
rejeita("INSERT INTO cliente VALUES (3,'PF','Ana','12345678901',NULL,NULL,'Rua C')", "CPF duplicado")
rejeita("UPDATE cliente SET cnpj='11111111000111' WHERE id=1", "mistura em atualizacao")
rejeita("INSERT INTO cliente VALUES (3,'PF','Ana','abcdefghijk',NULL,NULL,'Rua C')", "CPF nao numerico")
db.execute("INSERT INTO pedido (id,cliente_id,endereco_entrega) VALUES (1,1,'Rua A')")
db.execute("INSERT INTO forma_pagamento VALUES (1,1,'CARTAO','Cartao pessoal','token-ficticio')")
db.execute("INSERT INTO forma_pagamento VALUES (2,1,'PIX','Pix',NULL)")
db.execute("INSERT INTO forma_pagamento VALUES (3,2,'BOLETO','Boleto empresa',NULL)")
db.execute("INSERT INTO pagamento (id,pedido_id,cliente_id,forma_pagamento_id,valor_centavos) VALUES (1,1,1,1,5000)")
db.execute("INSERT INTO pagamento (id,pedido_id,cliente_id,forma_pagamento_id,valor_centavos) VALUES (2,1,1,2,2000)")
rejeita("INSERT INTO pagamento (pedido_id,cliente_id,forma_pagamento_id,valor_centavos) VALUES (1,1,3,100)", "forma de outro cliente")
rejeita("INSERT INTO pagamento (pedido_id,cliente_id,forma_pagamento_id,valor_centavos) VALUES (1,2,3,100)", "cliente diferente do pedido")
rejeita("INSERT INTO pagamento (pedido_id,cliente_id,forma_pagamento_id,valor_centavos) VALUES (1,1,1,-10)", "valor negativo")
db.execute("INSERT INTO entrega (id,pedido_id) VALUES (1,1)")
rejeita("UPDATE entrega SET status='POSTADA' WHERE id=1", "postagem sem rastreio")
db.execute("UPDATE entrega SET status='POSTADA',transportadora='Exemplo',codigo_rastreio='BR123' WHERE id=1")
db.execute("UPDATE entrega SET status='ENTREGUE' WHERE id=1")
rejeita("UPDATE entrega SET status='DESCONHECIDO' WHERE id=1", "status invalido")
rejeita("INSERT INTO entrega (pedido_id) VALUES (1)", "segunda entrega")
db.execute("INSERT INTO pedido (id,cliente_id,endereco_entrega) VALUES (2,2,'Rua B')")
rejeita("INSERT INTO entrega (pedido_id,transportadora,codigo_rastreio) VALUES (2,'Exemplo','BR123')", "rastreio duplicado")
db.execute("INSERT INTO produto VALUES (1,'Livros','Livro',3500)")
db.execute("INSERT INTO item_pedido VALUES (1,1,2,3500)")
rejeita("UPDATE item_pedido SET quantidade=0", "quantidade zero")
rejeita("INSERT INTO item_pedido VALUES (2,999,1,100)", "produto inexistente")
rejeita("UPDATE produto SET valor_centavos=1.5", "centavos fracionarios")
assert db.execute("SELECT COUNT(*) FROM forma_pagamento WHERE cliente_id=1").fetchone()[0] == 2
assert db.execute("SELECT SUM(valor_centavos) FROM pagamento WHERE pedido_id=1").fetchone()[0] == 7000
assert db.execute("PRAGMA foreign_key_check").fetchall() == []
print(f"OK: {checks} rejeicoes esperadas; PF/PJ, multiplas formas, pagamentos e entrega validos.")
