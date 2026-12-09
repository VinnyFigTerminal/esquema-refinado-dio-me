# E-commerce — refinamento do modelo de banco de dados

Projeto do desafio de modelagem de banco de dados da DIO. O objetivo é refinar o modelo de e-commerce fornecido, contemplando clientes pessoa física e jurídica, múltiplas formas de pagamento e acompanhamento de entrega.

## Contexto e projeto conceitual

O e-commerce cadastra clientes que realizam pedidos de produtos. Fornecedores disponibilizam produtos e cada produto pode ser armazenado em diferentes estoques. Um pedido pertence a um único cliente e seus itens registram a quantidade e o preço praticado na compra, preservando o histórico mesmo quando o preço do catálogo muda.

A imagem fornecida mostra Cliente, Pedido, Produto, Fornecedor, Estoque e as associações entre fornecedor/produto e produto/estoque. Como a imagem está parcialmente recortada, os relacionamentos de pedido e as entidades de pagamento e entrega foram definidos neste refinamento. Não se pressupõem entidades não visíveis, como vendedores terceiros.

### Cliente PF ou PJ

Conceitualmente, Cliente possui uma especialização **total e disjunta**: toda conta é PF ou PJ, nunca ambos. No modelo relacional, essa regra é representada por uma única tabela com discriminador `tipo` e uma restrição `CHECK`:

- PF: nome e CPF obrigatórios; razão social e CNPJ devem ser nulos.
- PJ: razão social e CNPJ obrigatórios; nome e CPF devem ser nulos.
- CPF e CNPJ são únicos e armazenados como texto sem pontuação. O banco verifica tamanho e caracteres numéricos; validação de dígitos verificadores fica na aplicação.

A tabela única permite garantir a exclusividade diretamente no banco, inclusive em atualizações, sem depender da sincronização de duas tabelas de subtipo.

### Formas de pagamento

Um cliente pode cadastrar zero ou várias formas de pagamento, inclusive várias do mesmo tipo. `forma_pagamento` representa o cadastro; `pagamento` representa a transação de um pedido. Um pedido pode ter vários pagamentos, permitindo divisão entre formas e registro de tentativas recusadas.

As chaves estrangeiras compostas garantem que a forma de pagamento pertença ao mesmo cliente do pedido. O identificador do cliente em Pagamento existe para tornar essa regra verificável no banco. Dados completos de cartão e CVV não são armazenados; o campo opcional `token_provedor` representa uma referência fornecida pelo serviço de pagamento.

### Entrega

Um pedido pode ter zero ou uma entrega, criada quando começa sua preparação. A entrega possui status, transportadora e código de rastreio. O rastreio pode ficar nulo durante a preparação ou cancelamento anterior à postagem; passa a ser obrigatório nos estados POSTADA, EM_TRANSITO, ENTREGUE e DEVOLVIDA.

A combinação transportadora/código de rastreio é única. Este escopo considera um único volume por pedido; múltiplos volumes exigiriam remover a unicidade de `pedido_id` e vincular os itens às entregas.

## Diagrama de entidades e relacionamentos

O GitHub renderiza o diagrama Mermaid abaixo. Ele representa as entidades, chaves principais e cardinalidades; o arquivo SQL contém todos os atributos e restrições.

```mermaid
erDiagram
    CLIENTE ||--o{ PEDIDO : realiza
    CLIENTE ||--o{ FORMA_PAGAMENTO : cadastra
    PEDIDO ||--o{ ITEM_PEDIDO : contem
    PRODUTO ||--o{ ITEM_PEDIDO : compoe
    FORNECEDOR ||--o{ FORNECEDOR_PRODUTO : disponibiliza
    PRODUTO ||--o{ FORNECEDOR_PRODUTO : fornecido
    PRODUTO ||--o{ PRODUTO_ESTOQUE : armazenado
    ESTOQUE ||--o{ PRODUTO_ESTOQUE : possui
    PEDIDO ||--o{ PAGAMENTO : recebe
    FORMA_PAGAMENTO ||--o{ PAGAMENTO : utilizada
    PEDIDO ||--o| ENTREGA : gera

    CLIENTE {
        integer id PK
        text tipo "PF ou PJ: exclusividade total"
        text nome "Somente PF"
        text cpf UK "Somente PF"
        text razao_social "Somente PJ"
        text cnpj UK "Somente PJ"
        text endereco
    }
    PEDIDO {
        integer id PK
        integer cliente_id FK
        text status
        text endereco_entrega
        integer frete_centavos
    }
    PRODUTO {
        integer id PK
        text descricao
        text categoria
        integer valor_centavos
    }
    ITEM_PEDIDO {
        integer pedido_id PK,FK
        integer produto_id PK,FK
        integer quantidade
        integer preco_unitario_centavos
    }
    FORNECEDOR {
        integer id PK
        text razao_social
        text cnpj UK
    }
    FORNECEDOR_PRODUTO {
        integer fornecedor_id PK,FK
        integer produto_id PK,FK
    }
    ESTOQUE {
        integer id PK
        text local
    }
    PRODUTO_ESTOQUE {
        integer produto_id PK,FK
        integer estoque_id PK,FK
        integer quantidade
    }
    FORMA_PAGAMENTO {
        integer id PK
        integer cliente_id FK
        text tipo
        text apelido
        text token_provedor
    }
    PAGAMENTO {
        integer id PK
        integer pedido_id FK
        integer cliente_id FK
        integer forma_pagamento_id FK
        integer valor_centavos
        text status
    }
    ENTREGA {
        integer id PK
        integer pedido_id FK,UK
        text status
        text transportadora
        text codigo_rastreio
    }
```

## Decisões e limites

- Fornecedor–Produto e Produto–Estoque são relações N:N resolvidas por entidades associativas.
- Cliente–Pedido, Cliente–FormaPagamento e Pedido–Pagamento são relações 1:N; a participação mínima do lado dependente é zero.
- Pedido–Produto é N:N, resolvida por ItemPedido. Um pedido em criação pode não ter itens; a aplicação deve exigir pelo menos um item antes da confirmação.
- Valores monetários são inteiros em centavos, evitando imprecisão de ponto flutuante.
- O total do pedido é a soma de quantidade × preço dos itens, acrescida do frete.
- A aplicação deve conferir o total aprovado antes de confirmar o pedido, controlar transições de status, conciliar estornos e atualizar/reservar estoque em transações. O esquema restringe os valores de status, mas não implementa esses fluxos.
- O endereço da entrega é copiado para o pedido, preservando o destino histórico quando o cadastro do cliente muda.
- Chaves estrangeiras impedem exclusões de registros referenciados; não há exclusão em cascata do histórico.

## Arquivos e execução

- [schema.sql](schema.sql): implementação física em **SQLite 3**, escolhida para execução local sem servidor.
- [validar.py](validar.py): validações automatizadas das regras centrais usando apenas a biblioteca padrão do Python.

O modelo conceitual é independente de SGBD. O SQL usa recursos específicos do SQLite (`PRAGMA`, `GLOB` e `typeof`) e não é um script MySQL/Workbench.

Com Python 3 instalado, execute na pasta do projeto:

```bash
python validar.py
```

O teste cria o banco em memória. Para criar um arquivo persistente pelo terminal SQLite:

```bash
sqlite3 ecommerce.db ".read schema.sql"
```

Ative `PRAGMA foreign_keys = ON;` em **cada conexão** que acessar o banco.
