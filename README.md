# Simulador de Cupons Fiscais - Hortifruti (Delphi 12 / Firebird 2.5)

Aplicativo desktop nativo em **Delphi 12 (VCL, Win32)** que gera cupons fiscais simulados de um hortifruti fictício usando os **produtos e o estoque real do banco Firebird 2.5** (`C:\Athenas\server\bd\BASE.FDB`) e executa os cupons automaticamente em um PDV via macro de teclado.

É a evolução do simulador Python existente: mantém o fluxo de geração de cupons e a macro de teclado (sem PyAutoGUI, agora com teclas nativas do Windows), adiciona leitura do estoque real, priorização de produtos com maior estoque/excesso e permite ajustar todos os tempos da macro em **milissegundos (ms)**, inclusive no perfil **Rápido**.

---

## Estrutura dos arquivos

| Arquivo | Descrição |
|---|---|
| `SimuladorCuponsHortifruti.dpr` | Arquivo de projeto Delphi. |
| `SimuladorCuponsHortifruti.dproj` | Projeto Delphi 12 (plataforma Win32). |
| `SimuladorCuponsHortifruti.res` / `.rc` | Recursos de versão do executável. |
| `uModelos.pas` | Classes de produto, item, cupom, resumo, configurações e funções de formatação/parse. |
| `uConfig.pas` | Leitura/gravação do INI de configuração e presets de velocidade da macro. |
| `uBancoDados.pas` | Conexão FireDAC/Firebird e consulta de produtos + estoque (somente leitura). |
| `uSimulador.pas` | Motor de simulação estoque-aware, geração/ajuste de cupons, texto do cupom, resumo e JSON. |
| `uMacro.pas` | Execução da macro de teclado em thread separada (`keybd_event`/Win32). |
| `uFormPrincipal.pas` / `.dfm` | Interface gráfica VCL (abas Simulação, Produtos e Estoque, Macro e Banco de Dados). |

---

## Como o estoque é calculado

O aplicativo **apenas consulta** o banco (nenhum `INSERT`/`UPDATE`/`DELETE` é executado). As tabelas usadas são:

- **`C000025`** — cadastro de produtos (`CODIGO`, `PRODUTO`, `UNIDADE`, `CODFORNECEDOR`, `PRECOCUSTO`, `PRECOVENDA`).
- **`C000100`** — estoque real por produto/filial. O estoque total do produto é a **soma de `ESTOQUE_ATUAL` de todas as filiais** (`GROUP BY CODPRODUTO`), seguindo a regra mantida pelos triggers:
  `ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS`.
- **`C000032`** — movimentações/kardex. O app também agrega `SUM(MOVIMENTO_ESTOQUE)` considerando `SITUACAO IS NULL OR SITUACAO = 1` e a data do último movimento, exibindo o valor na coluna **Kardex (C000032)** apenas para conferência/auditoria. A simulação usa sempre `C000100.ESTOQUE_ATUAL` como fonte da verdade, conforme `resumo_estoque.md`.
- **`C000009`** — fornecedores (nome/fantasia exibido na grid).
- O campo legado `C000025.ESTOQUE` **não** é usado (está dessincronizado).

Regras adicionais:

- Preço efetivo de venda = `PRECOVENDA`; se `PRECOVENDA` for zero, usa `PRECOCUSTO` como fallback (ex.: CEBOLA na base atual). Se ambos forem zero, o produto não participa da simulação.
- Produtos com **estoque ≤ 0** (negativo ou zerado) aparecem na grid, mas não podem ser incluídos na simulação.
- A unidade é normalizada para maiúsculas (`KG`, `UN`, `DZ`, `FD`, etc.). `KG` usa quantidades fracionadas com 3 casas; as demais unidades usam inteiros.

---

## Simulação de vendas para reduzir estoque

### Parâmetros

- **Valor total Crédito (R$)**, **Valor total Débito (R$)** e **Valor total Pix (R$)** — saldos planejados para cada forma de pagamento (padrão `500.00`, `300.00`, `200.00`; aceita vírgula ou ponto).
- **Quantidade de cupons** — inteiro de 1 a 500.
- **Estratégia de estoque** — define o peso de sorteio dos produtos:
  - `Excesso (prioriza maior estoque)`: peso proporcional a `(valor do estoque em venda)^1,6` — concentra as vendas nos produtos com maior estoque.
  - `Equilibrado (proporcional)`: peso proporcional ao valor em estoque (expoente 1,0).
  - `Concentrado (foco extremo)`: expoente 2,4 — foca ainda mais nos maiores estoques.
  - `Aleatório`: todos os produtos elegíveis com o mesmo peso.

O valor de estoque usado no peso é `Estoque_Atual * Preço_Efetivo`. Produtos marcados como **Excluído** na aba *Produtos e Estoque* não participam.

### Regras de geração (mantidas do simulador original, agora com limite de estoque)

1. Os cupons são distribuídos proporcionalmente entre as formas de pagamento com saldo > 0 (`max(1, int(saldo_forma / saldo_total * quantidade))`). Se a média por cupom passar de R$ 800, a quantidade da forma é aumentada (até `min(ceil(saldo/800), qtd * 2)`).
2. Cada cupom tem no máximo **6 itens** e busca atingir **90% a 110% do valor alvo**:
   - último cupom da forma: alvo = saldo restante;
   - demais: `média_restante × random(0,3..1,8)`, limitado entre R$ 20,00 e 70% do saldo restante (sem ultrapassar o saldo).
3. Quantidades sorteadas respeitam o estoque remanescente simulado:
   - `KG`: até 3 kg por item (mínimo 0,1 kg ou o que restar), 3 casas decimais, respeitando o orçamento do item;
   - `DZ`: 1 a 3 dúzias; `FD`: 1 a 2; demais (`UN`): 1 a 5 unidades — sempre limitado pelo estoque disponível.
4. O mesmo produto não se repete dentro do mesmo cupom.
5. Se o total ficar abaixo do alvo, os itens são ajustados proporcionalmente (fator até 200×), sempre com teto no estoque remanescente. Excesso de arredondamento é reduzido e o valor é complementado com incrementos que caibam no alvo/estoque.
6. O estoque simulado (`EstoqueRemanescente` e `Consumido`) é atualizado **em memória** a cada cupom; o banco não é alterado. Produtos podem esgotar durante a simulação e deixam de ser sorteados.
7. Sobras acima de R$ 20,00 geram cupons extras; sobras menores ficam registradas como saldo restante no resumo. Se o estoque/acabarem os itens elegíveis, a geração para e informa o motivo.
8. Os cupons são embaralhados (variando a ordem das formas de pagamento) e renumerados de `0001` a `N`.
9. Duração/valores são arredondados em centavos; o total de cada item é `quantidade × preço efetivo`.

### Saídas

- **Texto do cupom** no mesmo layout do simulador original (cabeçalho `HORTIFRUTI SANTO ANDRÉ`, `CUPOM FISCAL SIMULADO`, `COD`, `QTD`, nome, preço unitário, total, forma de pagamento) seguido do bloco **RESUMO DA GERAÇÃO**.
- **KPIs na tela**: estoque elegível inicial (venda), vendido, estoque restante, redução percentual, cupons/itens, produtos afetados, vendas por forma, estoque positivo total e custo consumido.
- **Grid de produtos**: estoque C000100, consumido na simulação, restante, valor em estoque, entradas, saídas, kardex C000032 e status. Cores destacam produtos negativos, consumidos, excluídos e sem preço. Colunas ordenáveis por código, maior valor em estoque, maior quantidade ou maior consumo.
- **Exportar JSON**: grava os cupons estruturados (UTF-8, sem BOM), no formato abaixo:

```json
[
  {
    "numero_cupom": 1,
    "forma_pagamento": "Cartão de Crédito",
    "total": 97.04,
    "data_hora": "20/12/2026 14:30:00",
    "produtos": [
      {
        "codigo": 10,
        "nome": "MELANCIA",
        "unidade": "KG",
        "quantidade": 1.715,
        "preco_unitario": 3.50,
        "valor_total": 6.00
      }
    ]
  }
]
```

> O campo `codigo` é o código numérico do produto em `C000025` (ex.: `'000010'` → `10`); na digitação do PDV o código é enviado com no mínimo 3 dígitos (`010`), mantendo o formato do simulador antigo. Códigos com mais de 3 dígitos são enviados completos.

---

## Macro de teclado

A macro usa a API nativa do Windows (`keybd_event`, `MapVirtualKey`, `VkKeyScanEx`) em uma `TThread`, sem dependências externas (não precisa de PyAutoGUI). O fluxo é idêntico ao simulador que já funcionava:

1. **Contagem inicial** (padrão 3 s) para posicionar o cursor no PDV. A interface não rouba o foco.
2. Para cada item:
   - digita a quantidade (`KG` com 3 casas e vírgula, ex.: `1,250`; `UN/DZ/FD` inteiros);
   - pressiona `*`;
   - digita o código do produto (mínimo 3 dígitos com zeros à esquerda);
   - pressiona `Enter`;
   - aguarda os delays configurados.
3. Finalização do cupom:
   - `F7`;
   - setas para baixo: **Cartão de Crédito = 2**, **Cartão de Débito = 3**, **Pix = 5**;
   - `Enter` 3 vezes;
   - aguarda o delay "Antes do ESC";
   - `ESC` 2 vezes;
   - aguarda o delay "Entre cupons".
4. **Pausar/Retomar/Cancelar**:
   - Pausar interrompe entre teclas/delays; Retomar exibe uma contagem de 2 s para você devolver o foco ao PDV antes de continuar;
   - Cancelar pede confirmação e encerra a thread;
   - Fechar a janela durante a execução pergunta se deseja cancelar e sair (a janela só fecha após a thread encerrar).
5. O progresso é exibido na barra de status (por cupom concluído) e a thread é dona do próprio ciclo de vida (`FreeOnTerminate`), com callbacks sincronizados para a UI.

### Perfis de velocidade (ms) — aba **Macro (Velocidade em ms)**

Os valores de cada perfil são **editáveis em milissegundos** e salvos no INI; o perfil **Rápido** foi otimizado e pode ser calibrado livremente conforme o PDV. Padrões iniciais:

| Campo | Lenta | Normal | Rápida |
|---|---:|---:|---:|
| Intervalo entre teclas (ms) | 100 | 50 | 20 |
| Após digitar a quantidade (ms) | 500 | 300 | 80 |
| Após pressionar `*` (ms) | 500 | 300 | 80 |
| Após digitar o código (ms) | 500 | 300 | 80 |
| Após Enter do item (ms) | 1200 | 800 | 180 |
| Após F7 (ms) | 2000 | 1000 | 300 |
| Entre setas do pagamento (ms) | 500 | 300 | 100 |
| Após selecionar pagamento (ms) | 800 | 500 | 150 |
| Entre Enter de confirmação (ms) | 600 | 400 | 130 |
| Antes do ESC / aguardar cupom (ms) | 3000 | 1200 | 800 |
| Entre ESC (ms) | 800 | 500 | 100 |
| Entre cupons (ms) | 3000 | 2000 | 400 |
| Contagem inicial (segundos) | 3 | 3 | 3 |

Botões da aba: **Salvar Configurações** (grava os três perfis no INI), **Restaurar Padrão do Perfil** (restaura o preset do perfil atual). Ao executar a macro, os valores editados do perfil atual também são validados e salvos automaticamente. Os limites aceitos são 0 a 600.000 ms por campo e 0 a 60 s para a contagem inicial.

> A macro envia teclas reais para a janela em primeiro plano. Teste primeiro com poucos cupons e velocidades mais lentas; não use mouse/teclado durante a execução.

---

## Interface (4 abas)

1. **Simulação** — parâmetros, botões *Gerar Cupons*/*Limpar Resultados*, KPIs de estoque/vendas, botões da macro (*Executar Sequência*, *Pausar*, *Retomar*, *Cancelar*, *Exportar JSON*) e pré-visualização dos cupons.
2. **Produtos e Estoque** — resumo do estoque, busca, filtros (`Todos`, `Estoque positivo`, `Estoque negativo`, `Estoque zero`, `Incluídos na simulação`, `Com consumo na simulação`), ordenação, botões *Marcar elegíveis* / *Desmarcar todos* / *Atualizar do banco* e grid completa. Clique na coluna **Incluir** para marcar/desmarcar um produto (mudanças de inclusão valem para a próxima geração).
3. **Macro (Velocidade em ms)** — explicação do fluxo, seletor de perfil e os 13 campos de tempo.
4. **Banco de Dados** — caminho do `BASE.FDB`, servidor, porta, usuário, senha, cliente Firebird opcional, botões *Testar Conexão*, *Salvar e Recarregar Estoque* e *Restaurar Padrão*, além de explicação da leitura e do cliente `fbclient.dll` detectado.

Rodapé permanente com mensagens de status, barra de progresso e percentual.

---

## Compilação no Delphi 12 Community (IDE)

O projeto foi escrito para compilar na IDE (o `dcc32` Community não aceita compilação por linha de comando), usando apenas VCL + FireDAC (já incluídos no Delphi 12), sem componentes de terceiros.

1. Abra o **Delphi 12 Athens**.
2. `File > Open Project...` e selecione `SimuladorCuponsHortifruti.dpr` (ou o `.dproj`).
3. No **Project Manager**, selecione a plataforma **Windows 32-bit** (recomendado: é o alvo que roda em Windows 7 SP1, 8, 10 e 11 com o `fbclient.dll` 32 bits do Firebird 2.5) e a configuração **Release**.
4. `Project > Build` (ou `Shift+F9`). O executável será gerado em `.\Win32\Release\SimuladorCuponsHortifruti.exe`.
5. Se o IDE pedir para salvar/atualizar o `.dproj`, aceite; os fontes `.pas`/`.dfm` são a referência do projeto.

### Firebird / cliente `fbclient.dll`

- O app usa FireDAC com `DriverID=FB`, `Protocol=TCPIP`, `Server=localhost`, `Port=3050`, `CharacterSet=WIN1252` e as credenciais configuráveis (padrão `SYSDBA` / `masterkey`).
- O executável Win32 precisa de um **`fbclient.dll` 32 bits**. O app procura nesta ordem:
  1. `fbclient.dll` na **pasta do executável**;
  2. `C:\Athenas\server\fbclient.dll` (cliente 32 bits existente nessa máquina);
  3. `C:\Program Files (x86)\Firebird\Firebird_2_5\bin\fbclient.dll`;
  4. `C:\Program Files (x86)\Firebird\Firebird_3_0\bin\fbclient.dll`;
  5. `C:\Windows\SysWOW64\fbclient.dll`;
  6. caminho informado no campo **Cliente Firebird (opcional)** da aba *Banco de Dados* / `fbclient.dll` no PATH.
- Para outra máquina, copie o `fbclient.dll` 32 bits (do Firebird 2.5 client ou de `C:\Athenas\server`) para a pasta do `.exe` ou instale o Firebird 2.5. Se o cliente usado exigir o runtime Visual C++ 2005 (`MSVCR80.dll`), instale o runtime correspondente (o instalador do Firebird 2.5 client normalmente já provê as dependências).
- Se compilar para **Win64**, será necessário um `fbclient.dll` 64 bits (o app procura `C:\Athenas\server\bkp\modulo\fbclient.dll`, Firebird em `Program Files` e `System32`).

### Configuração persistente

O INI é salvo em `%LOCALAPPDATA%\SimuladorCuponsHortifruti\config.ini` (ou na pasta do exe se `LOCALAPPDATA` não existir), com seções `[Banco]` e `[Macro]` (perfis `MacroLenta`, `MacroNormal`, `MacroRapida`, `PerfilSelecionado`). Na primeira execução, usa os padrões embutidos (`C:\Athenas\server\bd\BASE.FDB`, `localhost:3050`, `SYSDBA`/`masterkey`) e tenta conectar automaticamente ao abrir a janela.

---

## Compatibilidade Windows 7 → Windows 11

- Compile em **Win32** para máxima compatibilidade (o Delphi 12 Athens suporta Windows 7 SP1+ como alvo para aplicações Win32/Win64; o IDE em si exige Windows 10/11).
- Apenas VCL, RTL e APIs Win32 clássicas (`keybd_event`, `GetKeyboardLayout`, `VkKeyScanEx`, `MapVirtualKey`, `PostMessage`, `DrawText`) — sem bibliotecas externas de automação, sem .NET/Java, sem WebView/APIs exclusivas de Windows 10.
- O manifesto padrão do projeto inclui compatibilidade com Windows 7/8/8.1/10/11 e Common Controls 6.
- Fonte padrão `Segoe UI` (presente desde o Windows Vista/7); a interface foi construída para caber em resoluções 1366×768 ou maiores, com redimensionamento e largura mínima de 980 px.
- A macro funciona com o layout de teclado ativo (ABNT2/pt-BR ou outros), pois usa `VkKeyScanEx` para descobrir a tecla e o modificador corretos de cada caractere (`0-9`, `,`, `*`).

---

## Limitações e observações

- A simulação **não grava** no banco: não cria movimentos em `C000032` nem altera `C000100`. Ela calcula o consumo de estoque em memória para planejar os cupons; quem executa as vendas reais no PDV é a macro.
- A quantidade gerada pode ser diferente da solicitada em casos extremos (pouco saldo para muitos cupons, saldo muito baixo, falta de estoque ou de produtos elegíveis); o resumo e o saldo restante deixam isso explícito.
- A coluna **Kardex (C000032)** é apenas conferência; nesta base há diferenças entre o kardex acumulado e `C000100.ESTOQUE_ATUAL` (a fonte da verdade é `C000100`, conforme `resumo_estoque.md`).
- O ajuste de preço de produtos com `PRECOVENDA = 0` usa `PRECOCUSTO` como fallback (na base atual ocorre com CEBOLA). Se `PRECOCUSTO` também for zero, o item é marcado como `Sem preço` e não participa.
- Ao pausar e retomar a macro, o app aguarda 2 segundos para você focar novamente o PDV. Alterar a janela ativa durante a execução envia teclas para a janela errada; cancele e reinicie se isso ocorrer.
- O projeto foi entregue em fontes UTF-8 (com BOM nos `.pas`/`.dpr` para preservar acentos no Delphi); caso o compilador aponte algum erro, envie a mensagem exata para ajuste.
