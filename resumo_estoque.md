# Resumo — Tabelas de Estoque do SysPro2

Resumo das tabelas usadas pelo estoque na `BASE.FDB` (Firebird 2.5), com base no código do `SysPro2` e no projeto `AjusteInventario`.

## Tabelas principais

| Tabela | Função |
|---|---|
| `C000100` | **Estoque real por produto/filial.** É a fonte da verdade do estoque atual. |
| `C000032` | **Movimentação de estoque (kardex).** Cada compra, venda, baixa ou ajuste gera uma linha aqui. |
| `C000025` | Cadastro de produtos (`CODIGO`, `PRODUTO`, `CODFORNECEDOR`, `PRECOCUSTO`, `PRECOVENDA`, `UNIDADE`). |
| `C000009` | Cadastro de fornecedores (`CODIGO`, `NOME`, `FANTASIA`, `CNPJ`). |
| `C000000` | Sequências de códigos. A linha `CODIGO = '000032'` controla o próximo código de `C000032`. |
| `C000058` | Log de auditoria. Recebe registros do trigger `C000100_AUD0` quando `C000100` é alterada. |
| `INVENTARIO` | Inventário/contagem periódica (por ano/mês). É separado do estoque real do sistema. |

## `C000100` — Estoque real

Colunas principais:

- `CODPRODUTO` — código do produto (liga com `C000025.CODIGO`).
- `CODFILIAL` — filial (na base atual todos os registros estão em `000001`).
- `ESTOQUE_INICIAL` — saldo inicial.
- `ENTRADAS` — total de entradas.
- `SAIDAS` — total de saídas.
- `ESTOQUE_ATUAL` — estoque atual.
- `ULTIMA_ENTRADA`, `ULTIMA_SAIDA`, `NOTA_FISCAL` — dados informativos da última movimentação.

Regra mantida pelo sistema:

```text
ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS
```

Na base atual existe **um registro de `C000100` por produto** (31.419 produtos / 31.419 linhas).

> Importante: `C000025.ESTOQUE` é um campo legado e está dessincronizado. O estoque real fica em `C000100.ESTOQUE_ATUAL`.

## `C000032` — Movimentações e triggers

Colunas principais:

- `CODIGO` — código do movimento. Gerado a partir de `C000000` (`CODIGO = '000032'`), com 6 dígitos (ex.: `086824`).
- `CODPRODUTO` — produto movimentado.
- `DATA` — data do movimento.
- `MOVIMENTO` — tipo do movimento (`1` compra, `2` venda, `10` ajuste de estoque, etc.).
- `QTDE` — quantidade.
- `MOVIMENTO_ESTOQUE` — quantidade com sinal: **positiva = entrada**, **negativa = saída**.
- `UNITARIO`, `TOTAL`, `UNIDADE`, `CST`, `ALIQUOTA` — dados fiscais/valor.
- `CODNOTA`, `NUMERONOTA`, `SERIAL`, `CUPOM_ITEM`, `CUPOM_NUMERO`, `CUPOM_MODELO`, `ECF_SERIE`, `ECF_CAIXA`, `CODCLIENTE`, `CODVENDEDOR` — vínculo com a operação de origem.
- `SITUACAO` — quando `NULL` ou `1`, o movimento movimenta o estoque; `2` não movimenta.
- `LANCADO` — usado nos triggers de alteração/exclusão para decidir se mexe em `ESTOQUE_INICIAL` ou em `ENTRADAS`/`SAIDAS`.

### Triggers de `C000032`

- `C000032_BEF_INS` / `C000032_BEF` (antes de inserir/alterar): se `MOVIMENTO_ESTOQUE` estiver nulo, calcula a partir de `MOVIMENTO` e `QTDE`.
- `C000032_INS` (após inserir): atualiza `C000100`:
  - movimentos de entrada (`1, 3, 7, 8, 12, 13, 16, 21`): somam em `ENTRADAS`;
  - movimentos de saída (`2, 4, 5, 6, 9, 11, 14, 15, 17, 18, 19, 20`): somam em `SAIDAS`;
  - demais movimentos (incluindo `10`): se `MOVIMENTO_ESTOQUE > 0`, soma em `ENTRADAS`; se negativo, soma em `SAIDAS`;
  - em todos os casos recalcula `ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS`.
- `C000032_UPD` e `C000032_DEL`: estornam/ajustam `C000100` conforme `LANCADO` e o sinal de `MOVIMENTO_ESTOQUE`.
- `C000032_BI0`: atualiza `C000022` (controle de série) em venda de cupom modelo 65.
- `C000032_TO_TANQUE_VENDA` / `C000032_TANQUE_VENDA_DEL`: controle específico de combustível.

## Fluxo de uma movimentação

1. O sistema grava uma linha em `C000032` (venda, compra, baixa, ajuste etc.).
2. O trigger `C000032_INS` atualiza `C000100` (`ENTRADAS`/`SAIDAS` e `ESTOQUE_ATUAL`).
3. O trigger `C000100_AUD0` registra a alteração em `C000058`.
4. `C000000.SEQUENCIA` (`CODIGO = '000032'`) é incrementada para o próximo código de movimento.

## Ajuste/zeramento de estoque

### `Zerar estoque` nativo do SysPro (`SysPro2/fnts/config.pas`)

Percorre os produtos de `C000100` com `ESTOQUE_ATUAL <> 0` e insere um movimento `10` em `C000032`:

- `QTDE` e `MOVIMENTO_ESTOQUE` = `-ESTOQUE_ATUAL`;
- para estoque positivo, o movimento negativo aumenta `SAIDAS`;
- para estoque negativo, o movimento positivo aumenta `ENTRADAS`;
- o trigger `C000032_INS` zera `C000100.ESTOQUE_ATUAL` mantendo a regra `ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS`.

Assim, o ajuste fica registrado no kardex e permanece válido para movimentações futuras.

### `AjusteInventario` (projeto Delphi)

- Modo normal (sorteio): altera apenas `INVENTARIO.ESTOQUE` e `INVENTARIO.TOTAL` (e opcionalmente exclui linhas zeradas de `INVENTARIO`).
- Modo **Aplicar ao Estoque Real (C000100)**: lê `INVENTARIO`/`C000025` e executa `UPDATE C000100 SET ESTOQUE_ATUAL = ... WHERE CODPRODUTO = ...`, **sem inserir em `C000032`** e sem alterar `ENTRADAS`/`SAIDAS`.
- Consequência do update direto: a regra `ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS` deixa de valer; na próxima movimentação em `C000032`, o trigger recalcula `ESTOQUE_ATUAL` a partir dos saldos antigos e o zero forçado se perde.

### Script `zerar_estoque_fornecedores.sql`

Segue o mecanismo nativo do SysPro: para cada produto dos fornecedores listados em `empresas_filtradas.xlsx` com estoque diferente de zero, insere movimento `10` em `C000032`, atualiza `C000000.SEQUENCIA` (`000032`) e deixa o trigger `C000032_INS` zerar `C000100`. O estoque fica zero e consistente para movimentações futuras.
