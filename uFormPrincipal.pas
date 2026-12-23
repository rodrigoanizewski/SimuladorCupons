unit uFormPrincipal;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Math,
  System.Generics.Collections, System.Generics.Defaults,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Grids, Vcl.ComCtrls,
  uModelos, uConfig, uBancoDados, uSimulador, uMacro;

type
  TfrmPrincipal = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    // Dados da aplicação
    FDados: TDadosFirebird;
    FConfigBanco: TConfigBanco;
    FProdutos: TObjectList<TProdutoEstoque>;
    FCupons: TObjectList<TCupom>;
    FListaFiltrada: TList<TProdutoEstoque>;
    FResumo: TResumoSimulacao;
    FPerfisMacro: array[0..2] of TConfigMacro;
    FPerfilMacroAtual: Integer;
    FCarregandoMacro: Boolean;
    FConstruindoUI: Boolean;
    FMacroPausadoUI: Boolean;
    FEncerrarAposMacro: Boolean;
    FJaCarregouProdutos: Boolean;
    FMacroThread: TMacroThread;
    FTimerFiltro: TTimer;

    // Cabeçalho / status
    pnlHeader, pnlStatus: TPanel;
    lblTitulo, lblSubtitulo, lblConexao: TLabel;
    lblStatus: TLabel;
    lblProgresso: TLabel;
    pbProgresso: TProgressBar;

    // Páginas
    pcPrincipal: TPageControl;
    tsSimulacao, tsProdutos, tsMacro, tsBanco: TTabSheet;

    // Aba Simulação
    pnlSimTop, pnlSimAcoes: TPanel;
    gbConfiguracao, gbResumo, gbCupons: TGroupBox;
    edtCredito, edtDebito, edtPix, edtQuantidade: TEdit;
    cmbEstrategia: TComboBox;
    btnGerar, btnLimpar: TButton;
    lblKpiInicial, lblKpiVendido, lblKpiRestante, lblKpiReducao: TLabel;
    lblKpiCupons, lblKpiAfetados, lblKpiVendasCredito, lblKpiVendasDebitoPix: TLabel;
    lblKpiEstoqueTotal, lblKpiCustoConsumido: TLabel;
    btnExecutarMacro, btnPausarMacro, btnRetomarMacro, btnCancelarMacro,
      btnExportarJSON: TButton;
    mmoCupons: TMemo;

    // Aba Produtos e Estoque
    gbResumoProdutos, gbFiltrosProdutos: TGroupBox;
    lblResumoProdutos1, lblResumoProdutos2: TLabel;
    edtBusca: TEdit;
    cmbFiltroProdutos, cmbOrdenacaoProdutos: TComboBox;
    btnMarcarElegiveis, btnDesmarcarTodos, btnAtualizarProdutos: TButton;
    lblDicaProdutos: TLabel;
    grdProdutos: TStringGrid;

    // Aba Macro
    gbMacroInfo, gbMacroPerfil, gbMacroCampos: TGroupBox;
    lblInfoMacro, lblPerfilMacroInfo: TLabel;
    cmbPerfilMacro: TComboBox;
    FEditsMacro: array[0..12] of TEdit;
    pnlMacroBotoes: TPanel;
    btnSalvarMacro, btnRestaurarMacro: TButton;

    // Aba Banco de Dados
    gbBancoConexao, gbBancoInfo: TGroupBox;
    edtDbCaminho, edtDbServidor, edtDbPorta, edtDbUsuario, edtDbSenha,
      edtDbCliente: TEdit;
    lblDbClienteDetectado, lblDbStatus: TLabel;
    btnTestarBanco, btnSalvarBanco, btnRestaurarBanco: TButton;

    // Construção da interface
    function CriarLabel(AParent: TWinControl; ALeft, ATop: Integer;
      const ATexto: string; ABold: Boolean = False; AFontSize: Integer = 0;
      ACor: TColor = clBlack): TLabel;
    function CriarEdit(AParent: TWinControl; ALeft, ATop, AWidth: Integer;
      const ATexto: string = ''): TEdit;
    function CriarBotao(AParent: TWinControl; ALeft, ATop, AWidth, AHeight: Integer;
      const ACaption: string; AOnClick: TNotifyEvent): TButton;
    function CriarGrupo(AParent: TWinControl; const ACaption: string): TGroupBox;
    procedure ConstruirUI;
    procedure ConstruirAbaSimulacao;
    procedure ConstruirAbaProdutos;
    procedure ConstruirAbaMacro;
    procedure ConstruirAbaBanco;

    // Configuração / macro
    procedure CarregarConfiguracoesIniciais;
    procedure AplicarConfigBancoNosCampos(const AConfig: TConfigBanco);
    function LerConfigBancoDosCampos(out AConfig: TConfigBanco;
      out AErro: string): Boolean;
    procedure AtualizarLabelClienteFB(const AConfig: TConfigBanco);
    procedure SalvarConfiguracoesMacroNoArquivo;
    procedure PreencherEditsMacro(const AConfig: TConfigMacro);
    function LerEditsMacro(out AConfig: TConfigMacro; out AErro: string): Boolean;
    procedure LerEditsMacroSemErro(var AConfig: TConfigMacro);
    function LerEdicaoInteira(AEdit: TEdit; out AValor: Integer): Boolean;

    // Dados / estado da interface
    function CarregarProdutosDoBanco(const AConfig: TConfigBanco;
      AMostrarSucesso: Boolean): Boolean;
    procedure LimparSimulacao;
    procedure AtualizarConexaoStatus(const ATexto: string; ACor: TColor);
    procedure AtualizarEstadoUI;
    procedure AtualizarResumoEstoque;
    procedure AtualizarResumoSimulacao;
    procedure AtualizarGridProdutos;
    procedure AlternarInclusaoProduto(P: TProdutoEstoque);

    // Handlers
    procedure BotaoGerarClick(Sender: TObject);
    procedure BotaoLimparClick(Sender: TObject);
    procedure BotaoExecutarMacroClick(Sender: TObject);
    procedure BotaoPausarMacroClick(Sender: TObject);
    procedure BotaoRetomarMacroClick(Sender: TObject);
    procedure BotaoCancelarMacroClick(Sender: TObject);
    procedure BotaoExportarJSONClick(Sender: TObject);
    procedure PerfilMacroChange(Sender: TObject);
    procedure BotaoSalvarMacroClick(Sender: TObject);
    procedure BotaoRestaurarMacroClick(Sender: TObject);
    procedure BotaoTestarBancoClick(Sender: TObject);
    procedure BotaoSalvarBancoClick(Sender: TObject);
    procedure BotaoRestaurarBancoClick(Sender: TObject);
    procedure BotaoAtualizarProdutosClick(Sender: TObject);
    procedure BotaoMarcarElegiveisClick(Sender: TObject);
    procedure BotaoDesmarcarTodosClick(Sender: TObject);
    procedure BuscaProdutoChange(Sender: TObject);
    procedure TimerFiltroTimer(Sender: TObject);
    procedure FiltroOrdenacaoChange(Sender: TObject);
    procedure GridProdutosDrawCell(Sender: TObject; ACol, ARow: Longint;
      Rect: TRect; State: TGridDrawState);
    procedure GridProdutosClick(Sender: TObject);
    procedure MacroStatus(const AStatus: string);
    procedure MacroProgresso(AProgresso: Integer);
    procedure MacroFinalizada(ASucesso: Boolean; const AMensagem: string);
  public
  end;

var
  frmPrincipal: TfrmPrincipal;

implementation

{$R *.dfm}

const
  NOMES_CAMPOS_MACRO: array[0..12] of string = (
    'Intervalo entre teclas (ms):',
    'Após digitar a quantidade (ms):',
    'Após pressionar * (ms):',
    'Após digitar o código (ms):',
    'Após Enter do item (ms):',
    'Após F7 (ms):',
    'Entre setas do pagamento (ms):',
    'Após selecionar pagamento (ms):',
    'Entre Enter de confirmação (ms):',
    'Antes do ESC (aguardar cupom) (ms):',
    'Entre ESC (ms):',
    'Entre cupons (ms):',
    'Contagem inicial (segundos):'
  );

function RGBColor(R, G, B: Byte): TColor;
begin
  Result := TColor(R or (G shl 8) or (B shl 16));
end;

procedure DefinirMargens(AControl: TControl; ALeft, ATop, ARight, ABottom: Integer);
begin
  AControl.AlignWithMargins := True;
  AControl.Margins.Left := ALeft;
  AControl.Margins.Top := ATop;
  AControl.Margins.Right := ARight;
  AControl.Margins.Bottom := ABottom;
end;

function CompararProdutos(const A, B: TProdutoEstoque; AOrdenacao: Integer): Integer;
var
  VA, VB: Double;
begin
  Result := 0;
  case AOrdenacao of
    1: // Maior valor em estoque
      begin
        VA := A.EstoqueInicial * A.PrecoEfetivo;
        VB := B.EstoqueInicial * B.PrecoEfetivo;
        if VA > VB then Result := -1
        else if VA < VB then Result := 1;
      end;
    2: // Maior quantidade em estoque
      begin
        if A.EstoqueInicial > B.EstoqueInicial then Result := -1
        else if A.EstoqueInicial < B.EstoqueInicial then Result := 1;
      end;
    3: // Maior consumo na simulação
      begin
        VA := A.Consumido * A.PrecoEfetivo;
        VB := B.Consumido * B.PrecoEfetivo;
        if VA > VB then Result := -1
        else if VA < VB then Result := 1;
      end;
  end;
  if Result = 0 then
  begin
    if A.CodigoInt < B.CodigoInt then Result := -1
    else if A.CodigoInt > B.CodigoInt then Result := 1
    else Result := CompareText(A.Codigo, B.Codigo);
  end;
end;

{ TfrmPrincipal - construção }

function TfrmPrincipal.CriarLabel(AParent: TWinControl; ALeft, ATop: Integer;
  const ATexto: string; ABold: Boolean; AFontSize: Integer; ACor: TColor): TLabel;
begin
  Result := TLabel.Create(AParent);
  Result.Parent := AParent;
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Caption := ATexto;
  Result.Transparent := True;
  if ABold then
    Result.Font.Style := [fsBold];
  if AFontSize > 0 then
    Result.Font.Size := AFontSize;
  if ACor <> clBlack then
    Result.Font.Color := ACor;
end;

function TfrmPrincipal.CriarEdit(AParent: TWinControl; ALeft, ATop,
  AWidth: Integer; const ATexto: string): TEdit;
begin
  Result := TEdit.Create(AParent);
  Result.Parent := AParent;
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Width := AWidth;
  Result.Text := ATexto;
end;

function TfrmPrincipal.CriarBotao(AParent: TWinControl; ALeft, ATop, AWidth,
  AHeight: Integer; const ACaption: string; AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AParent);
  Result.Parent := AParent;
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Width := AWidth;
  Result.Height := AHeight;
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
end;

function TfrmPrincipal.CriarGrupo(AParent: TWinControl;
  const ACaption: string): TGroupBox;
begin
  Result := TGroupBox.Create(AParent);
  Result.Parent := AParent;
  Result.Caption := ACaption;
end;

procedure TfrmPrincipal.ConstruirUI;
begin
  Constraints.MinWidth := 980;
  Constraints.MinHeight := 640;
  DoubleBuffered := True;

  // Cabeçalho
  pnlHeader := TPanel.Create(Self);
  pnlHeader.Parent := Self;
  pnlHeader.Align := alTop;
  pnlHeader.Height := 58;
  pnlHeader.BevelOuter := bvNone;
  pnlHeader.ParentBackground := False;
  pnlHeader.Color := RGBColor(31, 41, 55);

  lblTitulo := TLabel.Create(pnlHeader);
  lblTitulo.Parent := pnlHeader;
  lblTitulo.Left := 16;
  lblTitulo.Top := 7;
  lblTitulo.Caption := 'Simulador de Cupons Fiscais - Hortifruti';
  lblTitulo.Font.Name := 'Segoe UI';
  lblTitulo.Font.Size := 15;
  lblTitulo.Font.Style := [fsBold];
  lblTitulo.Font.Color := clWhite;
  lblTitulo.Transparent := True;

  lblSubtitulo := TLabel.Create(pnlHeader);
  lblSubtitulo.Parent := pnlHeader;
  lblSubtitulo.Left := 18;
  lblSubtitulo.Top := 34;
  lblSubtitulo.Caption := 'Simulação inteligente de vendas para redução de estoque | Firebird 2.5';
  lblSubtitulo.Font.Size := 9;
  lblSubtitulo.Font.Color := RGBColor(203, 213, 225);
  lblSubtitulo.Transparent := True;

  lblConexao := TLabel.Create(pnlHeader);
  lblConexao.Parent := pnlHeader;
  lblConexao.AutoSize := False;
  lblConexao.Width := 430;
  lblConexao.Height := 20;
  lblConexao.Left := 1120 - 446;
  lblConexao.Top := 19;
  lblConexao.Alignment := taRightJustify;
  lblConexao.Anchors := [akTop, akRight];
  lblConexao.Caption := 'Desconectado';
  lblConexao.Font.Size := 9;
  lblConexao.Font.Style := [fsBold];
  lblConexao.Font.Color := RGBColor(148, 163, 184);
  lblConexao.Transparent := True;

  // Rodapé de status
  pnlStatus := TPanel.Create(Self);
  pnlStatus.Parent := Self;
  pnlStatus.Align := alBottom;
  pnlStatus.Height := 44;
  pnlStatus.BevelOuter := bvNone;
  pnlStatus.ParentBackground := False;
  pnlStatus.Color := RGBColor(241, 245, 249);

  lblStatus := TLabel.Create(pnlStatus);
  lblStatus.Parent := pnlStatus;
  lblStatus.AutoSize := False;
  lblStatus.Left := 12;
  lblStatus.Top := 14;
  lblStatus.Width := 792;
  lblStatus.Height := 18;
  lblStatus.Anchors := [akLeft, akTop, akRight];
  lblStatus.Caption := 'Pronto.';
  lblStatus.Font.Color := RGBColor(30, 41, 59);
  lblStatus.Transparent := True;

  pbProgresso := TProgressBar.Create(pnlStatus);
  pbProgresso.Parent := pnlStatus;
  pbProgresso.Left := 1120 - 56 - 8 - 240;
  pbProgresso.Top := 14;
  pbProgresso.Width := 240;
  pbProgresso.Height := 16;
  pbProgresso.Anchors := [akTop, akRight];
  pbProgresso.Min := 0;
  pbProgresso.Max := 100;
  pbProgresso.Position := 0;

  lblProgresso := TLabel.Create(pnlStatus);
  lblProgresso.Parent := pnlStatus;
  lblProgresso.AutoSize := False;
  lblProgresso.Left := 1120 - 50;
  lblProgresso.Top := 15;
  lblProgresso.Width := 42;
  lblProgresso.Height := 16;
  lblProgresso.Alignment := taRightJustify;
  lblProgresso.Anchors := [akTop, akRight];
  lblProgresso.Caption := '0%';
  lblProgresso.Font.Style := [fsBold];
  lblProgresso.Font.Color := RGBColor(30, 41, 59);
  lblProgresso.Transparent := True;

  // Páginas
  pcPrincipal := TPageControl.Create(Self);
  pcPrincipal.Parent := Self;
  pcPrincipal.Align := alClient;

  tsSimulacao := TTabSheet.Create(pcPrincipal);
  tsSimulacao.PageControl := pcPrincipal;
  tsSimulacao.Caption := 'Simulação';

  tsProdutos := TTabSheet.Create(pcPrincipal);
  tsProdutos.PageControl := pcPrincipal;
  tsProdutos.Caption := 'Produtos e Estoque';

  tsMacro := TTabSheet.Create(pcPrincipal);
  tsMacro.PageControl := pcPrincipal;
  tsMacro.Caption := 'Macro (Velocidade em ms)';

  tsBanco := TTabSheet.Create(pcPrincipal);
  tsBanco.PageControl := pcPrincipal;
  tsBanco.Caption := 'Banco de Dados';

  ConstruirAbaSimulacao;
  ConstruirAbaProdutos;
  ConstruirAbaMacro;
  ConstruirAbaBanco;

  pcPrincipal.ActivePage := tsSimulacao;
end;

procedure TfrmPrincipal.ConstruirAbaSimulacao;
var
  lbl: TLabel;
begin
  pnlSimTop := TPanel.Create(tsSimulacao);
  pnlSimTop.Parent := tsSimulacao;
  pnlSimTop.Align := alTop;
  pnlSimTop.Height := 238;
  pnlSimTop.BevelOuter := bvNone;
  pnlSimTop.ParentBackground := False;

  // Parâmetros
  gbConfiguracao := CriarGrupo(pnlSimTop, 'Parâmetros da simulação');
  gbConfiguracao.Align := alLeft;
  gbConfiguracao.Width := 440;
  DefinirMargens(gbConfiguracao, 8, 8, 4, 8);

  CriarLabel(gbConfiguracao, 12, 25, 'Valor total Crédito (R$):');
  edtCredito := CriarEdit(gbConfiguracao, 205, 22, 190, '500.00');

  CriarLabel(gbConfiguracao, 12, 51, 'Valor total Débito (R$):');
  edtDebito := CriarEdit(gbConfiguracao, 205, 48, 190, '300.00');

  CriarLabel(gbConfiguracao, 12, 77, 'Valor total Pix (R$):');
  edtPix := CriarEdit(gbConfiguracao, 205, 74, 190, '200.00');

  CriarLabel(gbConfiguracao, 12, 103, 'Quantidade de cupons:');
  edtQuantidade := CriarEdit(gbConfiguracao, 205, 100, 190, '10');

  CriarLabel(gbConfiguracao, 12, 129, 'Estratégia de estoque:');
  cmbEstrategia := TComboBox.Create(gbConfiguracao);
  cmbEstrategia.Parent := gbConfiguracao;
  cmbEstrategia.Left := 205;
  cmbEstrategia.Top := 126;
  cmbEstrategia.Width := 190;
  cmbEstrategia.Style := csDropDownList;
  cmbEstrategia.Items.Add('Excesso (prioriza maior estoque)');
  cmbEstrategia.Items.Add('Equilibrado (proporcional)');
  cmbEstrategia.Items.Add('Concentrado (foco extremo)');
  cmbEstrategia.Items.Add('Aleatório');
  cmbEstrategia.ItemIndex := 0;

  btnGerar := CriarBotao(gbConfiguracao, 12, 158, 396, 30, 'Gerar Cupons', BotaoGerarClick);
  btnGerar.Default := True;
  btnLimpar := CriarBotao(gbConfiguracao, 12, 192, 396, 26, 'Limpar Resultados', BotaoLimparClick);

  // Resumo / KPIs
  gbResumo := CriarGrupo(pnlSimTop, 'Resumo da simulação e do estoque');
  gbResumo.Align := alClient;
  DefinirMargens(gbResumo, 4, 8, 8, 8);

  CriarLabel(gbResumo, 12, 25, 'Estoque elegível (venda):');
  lblKpiInicial := CriarLabel(gbResumo, 190, 25, 'R$ 0,00', True);
  lblKpiInicial.AutoSize := False;
  lblKpiInicial.Width := 140;

  CriarLabel(gbResumo, 12, 51, 'Vendido na simulação:');
  lblKpiVendido := CriarLabel(gbResumo, 190, 51, 'R$ 0,00', True);
  lblKpiVendido.AutoSize := False;
  lblKpiVendido.Width := 140;
  lblKpiVendido.Font.Color := RGBColor(21, 128, 61);

  CriarLabel(gbResumo, 12, 77, 'Estoque restante (venda):');
  lblKpiRestante := CriarLabel(gbResumo, 190, 77, 'R$ 0,00', True);
  lblKpiRestante.AutoSize := False;
  lblKpiRestante.Width := 140;

  CriarLabel(gbResumo, 12, 103, 'Redução do estoque:');
  lblKpiReducao := CriarLabel(gbResumo, 190, 103, '0,00%', True, 0, RGBColor(21, 128, 61));
  lblKpiReducao.AutoSize := False;
  lblKpiReducao.Width := 140;

  CriarLabel(gbResumo, 345, 25, 'Cupons / itens:');
  lblKpiCupons := CriarLabel(gbResumo, 500, 25, '0 / 0', True);
  lblKpiCupons.AutoSize := False;
  lblKpiCupons.Width := 150;

  CriarLabel(gbResumo, 345, 51, 'Produtos afetados:');
  lblKpiAfetados := CriarLabel(gbResumo, 500, 51, '0', True);
  lblKpiAfetados.AutoSize := False;
  lblKpiAfetados.Width := 150;

  CriarLabel(gbResumo, 345, 77, 'Vendas Crédito:');
  lblKpiVendasCredito := CriarLabel(gbResumo, 500, 77, 'R$ 0,00', True);
  lblKpiVendasCredito.AutoSize := False;
  lblKpiVendasCredito.Width := 150;

  CriarLabel(gbResumo, 345, 103, 'Vendas Débito / Pix:');
  lblKpiVendasDebitoPix := CriarLabel(gbResumo, 500, 103, 'R$ 0,00 / R$ 0,00', True);
  lblKpiVendasDebitoPix.AutoSize := False;
  lblKpiVendasDebitoPix.Width := 160;

  lblKpiEstoqueTotal := CriarLabel(gbResumo, 12, 136,
    'Estoque positivo total: R$ 0,00 (venda) | R$ 0,00 (custo) | Incluídos: 0');
  lblKpiCustoConsumido := CriarLabel(gbResumo, 12, 160,
    'Custo do estoque consumido: R$ 0,00');

  // Ações da macro / exportação
  pnlSimAcoes := TPanel.Create(tsSimulacao);
  pnlSimAcoes.Parent := tsSimulacao;
  pnlSimAcoes.Align := alTop;
  pnlSimAcoes.Height := 38;
  pnlSimAcoes.BevelOuter := bvNone;
  pnlSimAcoes.ParentBackground := False;

  btnExecutarMacro := CriarBotao(pnlSimAcoes, 8, 5, 180, 28,
    'Executar Sequência (Macro)', BotaoExecutarMacroClick);
  btnPausarMacro := CriarBotao(pnlSimAcoes, 196, 5, 92, 28,
    'Pausar', BotaoPausarMacroClick);
  btnRetomarMacro := CriarBotao(pnlSimAcoes, 294, 5, 92, 28,
    'Retomar', BotaoRetomarMacroClick);
  btnCancelarMacro := CriarBotao(pnlSimAcoes, 392, 5, 96, 28,
    'Cancelar', BotaoCancelarMacroClick);
  btnExportarJSON := CriarBotao(pnlSimAcoes, 496, 5, 140, 28,
    'Exportar JSON', BotaoExportarJSONClick);
  lbl := CriarLabel(pnlSimAcoes, 650, 12,
    'Cupons em memória prontos para macro e exportação JSON.', False, 8,
    RGBColor(75, 85, 99));

  // Cupons gerados
  gbCupons := CriarGrupo(tsSimulacao, 'Cupons gerados');
  gbCupons.Align := alClient;
  DefinirMargens(gbCupons, 8, 4, 8, 8);

  mmoCupons := TMemo.Create(gbCupons);
  mmoCupons.Parent := gbCupons;
  mmoCupons.Align := alClient;
  DefinirMargens(mmoCupons, 8, 4, 8, 8);
  mmoCupons.ReadOnly := True;
  mmoCupons.WordWrap := False;
  mmoCupons.ScrollBars := ssBoth;
  mmoCupons.Font.Name := 'Courier New';
  mmoCupons.Font.Size := 9;
  mmoCupons.Color := RGBColor(17, 24, 39);
  mmoCupons.Font.Color := RGBColor(229, 231, 235);
  mmoCupons.DoubleBuffered := True;
end;

procedure TfrmPrincipal.ConstruirAbaProdutos;
begin
  gbResumoProdutos := CriarGrupo(tsProdutos, 'Resumo do estoque (C000100)');
  gbResumoProdutos.Align := alTop;
  gbResumoProdutos.Height := 70;
  DefinirMargens(gbResumoProdutos, 8, 8, 8, 0);

  lblResumoProdutos1 := CriarLabel(gbResumoProdutos, 12, 22,
    'Nenhum produto carregado.');
  lblResumoProdutos2 := CriarLabel(gbResumoProdutos, 12, 44, '');

  gbFiltrosProdutos := CriarGrupo(tsProdutos, 'Filtros e ações');
  gbFiltrosProdutos.Align := alTop;
  gbFiltrosProdutos.Height := 78;
  DefinirMargens(gbFiltrosProdutos, 8, 6, 8, 0);

  CriarLabel(gbFiltrosProdutos, 10, 24, 'Buscar:');
  edtBusca := CriarEdit(gbFiltrosProdutos, 58, 20, 190);

  CriarLabel(gbFiltrosProdutos, 258, 24, 'Filtro:');
  cmbFiltroProdutos := TComboBox.Create(gbFiltrosProdutos);
  cmbFiltroProdutos.Parent := gbFiltrosProdutos;
  cmbFiltroProdutos.Left := 300;
  cmbFiltroProdutos.Top := 20;
  cmbFiltroProdutos.Width := 180;
  cmbFiltroProdutos.Style := csDropDownList;
  cmbFiltroProdutos.Items.Add('Todos');
  cmbFiltroProdutos.Items.Add('Estoque positivo');
  cmbFiltroProdutos.Items.Add('Estoque negativo');
  cmbFiltroProdutos.Items.Add('Estoque zero');
  cmbFiltroProdutos.Items.Add('Incluídos na simulação');
  cmbFiltroProdutos.Items.Add('Com consumo na simulação');
  cmbFiltroProdutos.ItemIndex := 0;

  CriarLabel(gbFiltrosProdutos, 492, 24, 'Ordenar por:');
  cmbOrdenacaoProdutos := TComboBox.Create(gbFiltrosProdutos);
  cmbOrdenacaoProdutos.Parent := gbFiltrosProdutos;
  cmbOrdenacaoProdutos.Left := 564;
  cmbOrdenacaoProdutos.Top := 20;
  cmbOrdenacaoProdutos.Width := 230;
  cmbOrdenacaoProdutos.Style := csDropDownList;
  cmbOrdenacaoProdutos.Items.Add('Código');
  cmbOrdenacaoProdutos.Items.Add('Maior valor em estoque');
  cmbOrdenacaoProdutos.Items.Add('Maior quantidade em estoque');
  cmbOrdenacaoProdutos.Items.Add('Maior consumo na simulação');
  cmbOrdenacaoProdutos.ItemIndex := 0;

  btnMarcarElegiveis := CriarBotao(gbFiltrosProdutos, 10, 48, 140, 24,
    'Marcar elegíveis', BotaoMarcarElegiveisClick);
  btnDesmarcarTodos := CriarBotao(gbFiltrosProdutos, 158, 48, 120, 24,
    'Desmarcar todos', BotaoDesmarcarTodosClick);
  btnAtualizarProdutos := CriarBotao(gbFiltrosProdutos, 286, 48, 160, 24,
    'Atualizar do banco', BotaoAtualizarProdutosClick);
  lblDicaProdutos := CriarLabel(gbFiltrosProdutos, 456, 52,
    'Clique na coluna Incluir para marcar/desmarcar um produto.', False, 8,
    RGBColor(75, 85, 99));

  grdProdutos := TStringGrid.Create(tsProdutos);
  grdProdutos.Parent := tsProdutos;
  grdProdutos.Align := alClient;
  DefinirMargens(grdProdutos, 8, 6, 8, 8);
  grdProdutos.FixedRows := 1;
  grdProdutos.FixedCols := 0;
  grdProdutos.ColCount := 15;
  grdProdutos.RowCount := 1;
  grdProdutos.DefaultRowHeight := 22;
  grdProdutos.RowHeights[0] := 26;
  grdProdutos.Options := [goFixedVertLine, goFixedHorzLine, goVertLine,
    goHorzLine, goColSizing, goRowSelect, goThumbTracking];
  grdProdutos.ScrollBars := ssBoth;
  grdProdutos.Color := clWhite;
  grdProdutos.DoubleBuffered := True;
  grdProdutos.DefaultDrawing := False;
  grdProdutos.ColWidths[0] := 58;
  grdProdutos.ColWidths[1] := 62;
  grdProdutos.ColWidths[2] := 240;
  grdProdutos.ColWidths[3] := 42;
  grdProdutos.ColWidths[4] := 160;
  grdProdutos.ColWidths[5] := 78;
  grdProdutos.ColWidths[6] := 78;
  grdProdutos.ColWidths[7] := 105;
  grdProdutos.ColWidths[8] := 86;
  grdProdutos.ColWidths[9] := 96;
  grdProdutos.ColWidths[10] := 118;
  grdProdutos.ColWidths[11] := 86;
  grdProdutos.ColWidths[12] := 82;
  grdProdutos.ColWidths[13] := 104;
  grdProdutos.ColWidths[14] := 86;

  grdProdutos.Cells[0, 0] := 'Incluir';
  grdProdutos.Cells[1, 0] := 'Código';
  grdProdutos.Cells[2, 0] := 'Produto';
  grdProdutos.Cells[3, 0] := 'Un.';
  grdProdutos.Cells[4, 0] := 'Fornecedor';
  grdProdutos.Cells[5, 0] := 'Custo (R$)';
  grdProdutos.Cells[6, 0] := 'Venda (R$)';
  grdProdutos.Cells[7, 0] := 'Estoque (C000100)';
  grdProdutos.Cells[8, 0] := 'Consumido';
  grdProdutos.Cells[9, 0] := 'Restante';
  grdProdutos.Cells[10, 0] := 'Valor estoque (R$)';
  grdProdutos.Cells[11, 0] := 'Entradas';
  grdProdutos.Cells[12, 0] := 'Saídas';
  grdProdutos.Cells[13, 0] := 'Kardex (C000032)';
  grdProdutos.Cells[14, 0] := 'Status';

  grdProdutos.OnDrawCell := GridProdutosDrawCell;
  grdProdutos.OnClick := GridProdutosClick;

  // Eventos depois de definir os itens iniciais
  edtBusca.OnChange := BuscaProdutoChange;
  cmbFiltroProdutos.OnChange := FiltroOrdenacaoChange;
  cmbOrdenacaoProdutos.OnChange := FiltroOrdenacaoChange;
end;

procedure TfrmPrincipal.ConstruirAbaMacro;
var
  I, LX, EX, RY: Integer;
  lbl: TLabel;
begin
  gbMacroInfo := CriarGrupo(tsMacro, 'Como a macro atua no PDV');
  gbMacroInfo.Align := alTop;
  gbMacroInfo.Height := 112;
  DefinirMargens(gbMacroInfo, 8, 8, 8, 0);

  lblInfoMacro := CriarLabel(gbMacroInfo, 10, 20,
    'Para cada item: quantidade (KG com 3 casas decimais e vírgula; UN/DZ/FD inteiros) -> * -> código do produto -> Enter.' +
    #13#10 + 'Finalização: F7 -> setas para baixo (Crédito=2, Débito=3, Pix=5) -> Enter 3x -> aguarda cupom -> ESC 2x.' +
    #13#10 + 'Ao executar, posicione o cursor no PDV durante a contagem inicial. Use Pausar, Retomar ou Cancelar se precisar intervir.' +
    #13#10 + 'Ajuste os tempos em milissegundos (ms) abaixo para cada perfil; o perfil Rápido pode ser calibrado livremente.');
  lblInfoMacro.AutoSize := False;
  lblInfoMacro.WordWrap := True;
  lblInfoMacro.Width := 860;
  lblInfoMacro.Height := 82;
  lblInfoMacro.Font.Color := RGBColor(51, 65, 85);

  gbMacroPerfil := CriarGrupo(tsMacro, 'Perfil de velocidade');
  gbMacroPerfil.Align := alTop;
  gbMacroPerfil.Height := 62;
  DefinirMargens(gbMacroPerfil, 8, 6, 8, 0);

  CriarLabel(gbMacroPerfil, 10, 24, 'Perfil:');
  cmbPerfilMacro := TComboBox.Create(gbMacroPerfil);
  cmbPerfilMacro.Parent := gbMacroPerfil;
  cmbPerfilMacro.Left := 60;
  cmbPerfilMacro.Top := 20;
  cmbPerfilMacro.Width := 130;
  cmbPerfilMacro.Style := csDropDownList;
  cmbPerfilMacro.Items.Add('Lenta');
  cmbPerfilMacro.Items.Add('Normal');
  cmbPerfilMacro.Items.Add('Rápida');
  cmbPerfilMacro.ItemIndex := 1;
  cmbPerfilMacro.OnChange := PerfilMacroChange;

  lblPerfilMacroInfo := CriarLabel(gbMacroPerfil, 210, 24,
    'Os valores abaixo pertencem ao perfil selecionado.');
  lblPerfilMacroInfo.Font.Color := RGBColor(51, 65, 85);

  gbMacroCampos := CriarGrupo(tsMacro,
    'Tempos do perfil selecionado (milissegundos)');
  gbMacroCampos.Align := alTop;
  gbMacroCampos.Height := 238;
  DefinirMargens(gbMacroCampos, 8, 6, 8, 0);

  for I := 0 to 12 do
  begin
    if I <= 6 then
    begin
      LX := 12;
      EX := 258;
      RY := 26 + I * 28;
    end
    else
    begin
      LX := 490;
      EX := 760;
      RY := 26 + (I - 7) * 28;
    end;
    lbl := CriarLabel(gbMacroCampos, LX, RY + 3, NOMES_CAMPOS_MACRO[I]);
    FEditsMacro[I] := CriarEdit(gbMacroCampos, EX, RY, 80);
  end;

  pnlMacroBotoes := TPanel.Create(tsMacro);
  pnlMacroBotoes.Parent := tsMacro;
  pnlMacroBotoes.Align := alTop;
  pnlMacroBotoes.Height := 42;
  pnlMacroBotoes.BevelOuter := bvNone;
  pnlMacroBotoes.ParentBackground := False;
  DefinirMargens(pnlMacroBotoes, 8, 2, 8, 0);

  btnSalvarMacro := CriarBotao(pnlMacroBotoes, 8, 4, 180, 28,
    'Salvar Configurações', BotaoSalvarMacroClick);
  btnRestaurarMacro := CriarBotao(pnlMacroBotoes, 196, 4, 200, 28,
    'Restaurar Padrão do Perfil', BotaoRestaurarMacroClick);
  lbl := CriarLabel(pnlMacroBotoes, 410, 10,
    'Os valores editados são usados e salvos ao executar a macro.', False, 8,
    RGBColor(75, 85, 99));
end;

procedure TfrmPrincipal.ConstruirAbaBanco;
var
  lbl: TLabel;
begin
  gbBancoConexao := CriarGrupo(tsBanco,
    'Conexão Firebird 2.5 (somente leitura)');
  gbBancoConexao.Align := alTop;
  gbBancoConexao.Height := 256;
  DefinirMargens(gbBancoConexao, 8, 8, 8, 0);

  CriarLabel(gbBancoConexao, 12, 27, 'Caminho do banco (BASE.FDB):');
  edtDbCaminho := CriarEdit(gbBancoConexao, 200, 23, 620);

  CriarLabel(gbBancoConexao, 12, 53, 'Servidor:');
  edtDbServidor := CriarEdit(gbBancoConexao, 200, 49, 180);

  CriarLabel(gbBancoConexao, 400, 53, 'Porta:');
  edtDbPorta := CriarEdit(gbBancoConexao, 445, 49, 70);

  CriarLabel(gbBancoConexao, 12, 79, 'Usuário:');
  edtDbUsuario := CriarEdit(gbBancoConexao, 200, 75, 180);

  CriarLabel(gbBancoConexao, 400, 79, 'Senha:');
  edtDbSenha := CriarEdit(gbBancoConexao, 445, 75, 140);
  edtDbSenha.PasswordChar := '*';

  CriarLabel(gbBancoConexao, 12, 105, 'Cliente Firebird (opcional):');
  edtDbCliente := CriarEdit(gbBancoConexao, 200, 101, 620);

  lbl := CriarLabel(gbBancoConexao, 200, 127,
    'Vazio = busca automática (pasta do exe, C:\Athenas\server, Firebird instalado).',
    False, 8, RGBColor(100, 116, 139));

  lblDbClienteDetectado := CriarLabel(gbBancoConexao, 12, 150, '');
  lblDbClienteDetectado.AutoSize := False;
  lblDbClienteDetectado.Width := 900;
  lblDbClienteDetectado.Font.Color := RGBColor(51, 65, 85);

  lblDbStatus := CriarLabel(gbBancoConexao, 12, 172,
    'Status: aguardando conexão...');
  lblDbStatus.AutoSize := False;
  lblDbStatus.Width := 900;
  lblDbStatus.Font.Style := [fsBold];
  lblDbStatus.Font.Color := RGBColor(51, 65, 85);

  btnTestarBanco := CriarBotao(gbBancoConexao, 12, 206, 140, 28,
    'Testar Conexão', BotaoTestarBancoClick);
  btnSalvarBanco := CriarBotao(gbBancoConexao, 160, 206, 210, 28,
    'Salvar e Recarregar Estoque', BotaoSalvarBancoClick);
  btnRestaurarBanco := CriarBotao(gbBancoConexao, 378, 206, 150, 28,
    'Restaurar Padrão', BotaoRestaurarBancoClick);

  gbBancoInfo := CriarGrupo(tsBanco, 'Sobre a leitura do estoque');
  gbBancoInfo.Align := alTop;
  gbBancoInfo.Height := 180;
  DefinirMargens(gbBancoInfo, 8, 8, 8, 0);

  lbl := CriarLabel(gbBancoInfo, 10, 22,
    'O aplicativo é somente leitura: consulta C000025 (produtos), C000032 (movimentações/kardex), ' +
    'C000100 (estoque real por produto/filial) e C000009 (fornecedores). Nenhum dado é gravado no banco.' +
    #13#10 + 'Estoque usado na simulação: soma de C000100.ESTOQUE_ATUAL por produto (todas as filiais), que segue ' +
    'ESTOQUE_ATUAL = ESTOQUE_INICIAL + ENTRADAS - SAIDAS, conforme resumo_estoque.md. ' +
    'O campo legado C000025.ESTOQUE não é utilizado.' +
    #13#10 + 'A coluna Kardex (C000032) exibe a soma de MOVIMENTO_ESTOQUE com SITUACAO nula ou 1, apenas para conferência. ' +
    #13#10 + 'Produtos com estoque negativo ou zerado não participam da simulação. Se PRECOVENDA for zero, usa-se PRECOCUSTO como preço efetivo.');
  lbl.AutoSize := False;
  lbl.WordWrap := True;
  lbl.Width := 880;
  lbl.Height := 148;
  lbl.Font.Color := RGBColor(51, 65, 85);
end;

{ TfrmPrincipal - configuração }

procedure TfrmPrincipal.AplicarConfigBancoNosCampos(const AConfig: TConfigBanco);
begin
  edtDbCaminho.Text := AConfig.Caminho;
  edtDbServidor.Text := AConfig.Servidor;
  edtDbPorta.Text := IntToStr(AConfig.Porta);
  edtDbUsuario.Text := AConfig.Usuario;
  edtDbSenha.Text := AConfig.Senha;
  edtDbCliente.Text := AConfig.ClienteFB;
end;

function TfrmPrincipal.LerConfigBancoDosCampos(out AConfig: TConfigBanco;
  out AErro: string): Boolean;
begin
  Result := False;
  AErro := '';
  AConfig.Caminho := Trim(edtDbCaminho.Text);
  AConfig.Servidor := Trim(edtDbServidor.Text);
  AConfig.Usuario := Trim(edtDbUsuario.Text);
  AConfig.Senha := edtDbSenha.Text;
  AConfig.ClienteFB := Trim(edtDbCliente.Text);

  if AConfig.Caminho = '' then
  begin
    AErro := 'Informe o caminho do banco de dados (BASE.FDB).';
    Exit;
  end;
  if AConfig.Servidor = '' then
  begin
    AErro := 'Informe o servidor Firebird (ex.: localhost).';
    Exit;
  end;
  if (not TryStrToInt(Trim(edtDbPorta.Text), AConfig.Porta)) or
    (AConfig.Porta < 1) or (AConfig.Porta > 65535) then
  begin
    AErro := 'Porta inválida. Informe um número entre 1 e 65535.';
    Exit;
  end;
  if AConfig.Usuario = '' then
  begin
    AErro := 'Informe o usuário do banco de dados.';
    Exit;
  end;
  Result := True;
end;

procedure TfrmPrincipal.AtualizarLabelClienteFB(const AConfig: TConfigBanco);
begin
  lblDbClienteDetectado.Caption := 'Cliente Firebird utilizado: ' +
    FDados.ClienteFBResolvido(AConfig);
end;

procedure TfrmPrincipal.AtualizarConexaoStatus(const ATexto: string; ACor: TColor);
begin
  lblConexao.Caption := ATexto;
  lblConexao.Font.Color := ACor;
end;

function TfrmPrincipal.LerEdicaoInteira(AEdit: TEdit; out AValor: Integer): Boolean;
begin
  Result := TryStrToInt(Trim(AEdit.Text), AValor);
end;

procedure TfrmPrincipal.PreencherEditsMacro(const AConfig: TConfigMacro);
var
  Valores: array[0..12] of Integer;
  I: Integer;
begin
  Valores[0] := AConfig.IntervaloTeclasMs;
  Valores[1] := AConfig.AposQuantidadeMs;
  Valores[2] := AConfig.AposAsteriscoMs;
  Valores[3] := AConfig.AposCodigoMs;
  Valores[4] := AConfig.AposEnterItemMs;
  Valores[5] := AConfig.AposF7Ms;
  Valores[6] := AConfig.EntreSetasMs;
  Valores[7] := AConfig.AposSelecaoPagMs;
  Valores[8] := AConfig.EntreEntersMs;
  Valores[9] := AConfig.AntesEscMs;
  Valores[10] := AConfig.EntreEscsMs;
  Valores[11] := AConfig.EntreCuponsMs;
  Valores[12] := AConfig.ContagemInicialSeg;
  for I := 0 to 12 do
    FEditsMacro[I].Text := IntToStr(Valores[I]);
end;

function TfrmPrincipal.LerEditsMacro(out AConfig: TConfigMacro;
  out AErro: string): Boolean;
var
  I, V: Integer;
begin
  Result := False;
  AErro := '';
  AConfig := FPerfisMacro[FPerfilMacroAtual];
  for I := 0 to 12 do
  begin
    if not LerEdicaoInteira(FEditsMacro[I], V) then
    begin
      AErro := 'Valor inválido no campo "' + NOMES_CAMPOS_MACRO[I] + '". Informe um número inteiro.';
      Exit;
    end;
    if I = 12 then
    begin
      if (V < 0) or (V > 60) then
      begin
        AErro := 'A contagem inicial deve estar entre 0 e 60 segundos.';
        Exit;
      end;
    end
    else if (V < 0) or (V > 600000) then
    begin
      AErro := 'O campo "' + NOMES_CAMPOS_MACRO[I] + '" deve estar entre 0 e 600000 ms.';
      Exit;
    end;
    case I of
      0: AConfig.IntervaloTeclasMs := V;
      1: AConfig.AposQuantidadeMs := V;
      2: AConfig.AposAsteriscoMs := V;
      3: AConfig.AposCodigoMs := V;
      4: AConfig.AposEnterItemMs := V;
      5: AConfig.AposF7Ms := V;
      6: AConfig.EntreSetasMs := V;
      7: AConfig.AposSelecaoPagMs := V;
      8: AConfig.EntreEntersMs := V;
      9: AConfig.AntesEscMs := V;
      10: AConfig.EntreEscsMs := V;
      11: AConfig.EntreCuponsMs := V;
      12: AConfig.ContagemInicialSeg := V;
    end;
  end;
  Result := True;
end;

procedure TfrmPrincipal.LerEditsMacroSemErro(var AConfig: TConfigMacro);
var
  I, V: Integer;
begin
  for I := 0 to 12 do
  begin
    if not LerEdicaoInteira(FEditsMacro[I], V) then
      Continue;
    if I = 12 then
    begin
      if (V < 0) or (V > 60) then
        Continue;
    end
    else if (V < 0) or (V > 600000) then
      Continue;
    case I of
      0: AConfig.IntervaloTeclasMs := V;
      1: AConfig.AposQuantidadeMs := V;
      2: AConfig.AposAsteriscoMs := V;
      3: AConfig.AposCodigoMs := V;
      4: AConfig.AposEnterItemMs := V;
      5: AConfig.AposF7Ms := V;
      6: AConfig.EntreSetasMs := V;
      7: AConfig.AposSelecaoPagMs := V;
      8: AConfig.EntreEntersMs := V;
      9: AConfig.AntesEscMs := V;
      10: AConfig.EntreEscsMs := V;
      11: AConfig.EntreCuponsMs := V;
      12: AConfig.ContagemInicialSeg := V;
    end;
  end;
end;

procedure TfrmPrincipal.SalvarConfiguracoesMacroNoArquivo;
var
  I: Integer;
begin
  LerEditsMacroSemErro(FPerfisMacro[FPerfilMacroAtual]);
  try
    for I := 0 to 2 do
      SalvarConfigMacro(I, FPerfisMacro[I]);
    SalvarIndicePerfilMacro(FPerfilMacroAtual);
  except
    // Não impede o fechamento do aplicativo em caso de falha de escrita
  end;
end;

procedure TfrmPrincipal.CarregarConfiguracoesIniciais;
var
  I, Idx: Integer;
begin
  FConfigBanco := CarregarConfigBanco;
  AplicarConfigBancoNosCampos(FConfigBanco);
  AtualizarLabelClienteFB(FConfigBanco);

  for I := 0 to 2 do
    FPerfisMacro[I] := CarregarConfigMacro(I);

  Idx := CarregarIndicePerfilMacro;
  if (Idx < 0) or (Idx > 2) then
    Idx := 1;
  FPerfilMacroAtual := Idx;

  FCarregandoMacro := True;
  try
    cmbPerfilMacro.ItemIndex := Idx;
    PreencherEditsMacro(FPerfisMacro[Idx]);
  finally
    FCarregandoMacro := False;
  end;
  lblPerfilMacroInfo.Caption := 'Perfil selecionado: ' + NomePerfilMacro(Idx) +
    '. Edite os tempos em ms conforme necessário.';
end;

{ TfrmPrincipal - dados / estado }

function TfrmPrincipal.CarregarProdutosDoBanco(const AConfig: TConfigBanco;
  AMostrarSucesso: Boolean): Boolean;
var
  NovaLista: TObjectList<TProdutoEstoque>;
  I, Positivos, Negativos: Integer;
  P: TProdutoEstoque;
begin
  Result := False;
  NovaLista := nil;
  Screen.Cursor := crHourGlass;
  try
    try
      NovaLista := FDados.CarregarProdutos(AConfig);

      FProdutos.Free;
      FProdutos := NovaLista;
      NovaLista := nil;

      FConfigBanco := AConfig;
      try
        SalvarConfigBanco(AConfig);
      except
        // Falha ao salvar configuração não impede o uso dos dados carregados
      end;

      LimparSimulacao;
      AtualizarResumoEstoque;
      AtualizarResumoSimulacao;

      Positivos := 0;
      Negativos := 0;
      for I := 0 to FProdutos.Count - 1 do
      begin
        P := FProdutos[I];
        if P.EstoqueInicial > 0.0001 then
          Inc(Positivos)
        else if P.EstoqueInicial < -0.0001 then
          Inc(Negativos);
      end;

      AtualizarConexaoStatus(Format('Conectado | %d produtos | %d positivos | %d negativos',
        [FProdutos.Count, Positivos, Negativos]), RGBColor(134, 239, 172));
      lblDbStatus.Caption := Format('Conexão OK. %d produtos carregados do banco.',
        [FProdutos.Count]);
      lblDbStatus.Font.Color := RGBColor(21, 128, 61);
      AtualizarLabelClienteFB(AConfig);
      lblStatus.Caption := Format('Estoque carregado: %d produtos.', [FProdutos.Count]);

      if AMostrarSucesso then
        MessageDlg(Format('Conexão realizada e estoque carregado com sucesso!' +
          #13#10 + '%d produtos encontrados.', [FProdutos.Count]),
          mtInformation, [mbOK], 0);

      Result := True;
    except
      on E: Exception do
      begin
        NovaLista.Free;
        AtualizarConexaoStatus('Desconectado', RGBColor(252, 165, 165));
        lblDbStatus.Caption := 'Falha na conexão: ' + E.Message;
        lblDbStatus.Font.Color := RGBColor(185, 28, 28);
        AtualizarLabelClienteFB(AConfig);
        AtualizarEstadoUI;
        MessageDlg('Falha ao carregar produtos do banco:' + #13#10 + E.Message,
          mtError, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmPrincipal.LimparSimulacao;
var
  I: Integer;
begin
  if FCupons <> nil then
    FCupons.Clear;
  FResumo.Limpar;
  for I := 0 to FProdutos.Count - 1 do
    FProdutos[I].ResetarSimulacao;
  if mmoCupons <> nil then
    mmoCupons.Text := '';
  if pbProgresso <> nil then
  begin
    pbProgresso.Position := 0;
    lblProgresso.Caption := '0%';
  end;
  AtualizarResumoSimulacao;
  AtualizarResumoEstoque;
  AtualizarGridProdutos;
  AtualizarEstadoUI;
end;

procedure TfrmPrincipal.AtualizarEstadoUI;
var
  I: Integer;
  Ativa: Boolean;
begin
  Ativa := FMacroThread <> nil;
  btnGerar.Enabled := not Ativa;
  btnLimpar.Enabled := not Ativa;
  btnExecutarMacro.Enabled := (not Ativa) and (FCupons.Count > 0);
  btnExportarJSON.Enabled := (not Ativa) and (FCupons.Count > 0);
  btnPausarMacro.Enabled := Ativa and (not FMacroPausadoUI);
  btnRetomarMacro.Enabled := Ativa and FMacroPausadoUI;
  btnCancelarMacro.Enabled := Ativa;

  btnSalvarMacro.Enabled := not Ativa;
  btnRestaurarMacro.Enabled := not Ativa;
  cmbPerfilMacro.Enabled := not Ativa;
  for I := 0 to 12 do
    FEditsMacro[I].Enabled := not Ativa;

  btnTestarBanco.Enabled := not Ativa;
  btnSalvarBanco.Enabled := not Ativa;
  btnRestaurarBanco.Enabled := not Ativa;

  btnAtualizarProdutos.Enabled := not Ativa;
  btnMarcarElegiveis.Enabled := not Ativa;
  btnDesmarcarTodos.Enabled := not Ativa;
end;

procedure TfrmPrincipal.AtualizarResumoEstoque;
var
  I, Total, Positivos, Negativos, Zerados, Incluidos: Integer;
  P: TProdutoEstoque;
  ValPosVenda, ValPosCusto: Double;
begin
  Total := FProdutos.Count;
  Positivos := 0;
  Negativos := 0;
  Zerados := 0;
  Incluidos := 0;
  ValPosVenda := 0;
  ValPosCusto := 0;

  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if P.EstoqueInicial > 0.0001 then
    begin
      Inc(Positivos);
      ValPosVenda := ValPosVenda + P.EstoqueInicial * P.PrecoEfetivo;
      ValPosCusto := ValPosCusto + P.EstoqueInicial * P.PrecoCusto;
    end
    else if P.EstoqueInicial < -0.0001 then
      Inc(Negativos)
    else
      Inc(Zerados);

    if P.Incluido and P.PodeIncluir then
      Inc(Incluidos);
  end;

  if Total = 0 then
  begin
    lblResumoProdutos1.Caption :=
      'Nenhum produto carregado. Verifique a conexão na aba Banco de Dados.';
    lblResumoProdutos2.Caption := '';
    Exit;
  end;

  lblResumoProdutos1.Caption := Format(
    'Produtos: %d  |  Estoque positivo: %d  |  Negativo: %d  |  Zerado: %d  |  Incluídos na simulação: %d',
    [Total, Positivos, Negativos, Zerados, Incluidos]);
  lblResumoProdutos2.Caption := Format(
    'Estoque positivo total (venda): %s  |  (custo): %s  |  Consumido na simulação (venda): %s',
    [FormatMoeda(ValPosVenda), FormatMoeda(ValPosCusto),
     FormatMoeda(FResumo.TotalVendido)]);
end;

procedure TfrmPrincipal.AtualizarResumoSimulacao;
var
  I, Incluidos: Integer;
  P: TProdutoEstoque;
  InicVenda, RestVenda, PosTotalVenda, PosTotalCusto, Pct: Double;
begin
  InicVenda := 0;
  RestVenda := 0;
  PosTotalVenda := 0;
  PosTotalCusto := 0;
  Incluidos := 0;

  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    if P.Incluido and P.PodeIncluir then
    begin
      InicVenda := InicVenda + P.EstoqueInicial * P.PrecoEfetivo;
      RestVenda := RestVenda + P.EstoqueRemanescente * P.PrecoEfetivo;
      Inc(Incluidos);
    end;
    if P.EstoqueInicial > 0.0001 then
    begin
      PosTotalVenda := PosTotalVenda + P.EstoqueInicial * P.PrecoEfetivo;
      PosTotalCusto := PosTotalCusto + P.EstoqueInicial * P.PrecoCusto;
    end;
  end;

  if InicVenda > 0 then
    Pct := (FResumo.TotalVendido / InicVenda) * 100
  else
    Pct := 0;

  lblKpiInicial.Caption := FormatMoeda(InicVenda);
  lblKpiVendido.Caption := FormatMoeda(FResumo.TotalVendido);
  lblKpiRestante.Caption := FormatMoeda(RestVenda);
  lblKpiReducao.Caption := FormatPercentual(Pct);
  lblKpiCupons.Caption := Format('%d cupons / %d itens',
    [FResumo.TotalCupons, FResumo.TotalItens]);
  lblKpiAfetados.Caption := IntToStr(FResumo.ProdutosAfetados);
  lblKpiVendasCredito.Caption := FormatMoeda(FResumo.VendasCredito);
  lblKpiVendasDebitoPix.Caption := FormatMoeda(FResumo.VendasDebito) + ' / ' +
    FormatMoeda(FResumo.VendasPix);
  lblKpiEstoqueTotal.Caption := Format(
    'Estoque positivo total: %s (venda) | %s (custo) | Incluídos: %d',
    [FormatMoeda(PosTotalVenda), FormatMoeda(PosTotalCusto), Incluidos]);
  lblKpiCustoConsumido.Caption := 'Custo do estoque consumido: ' +
    FormatMoeda(FResumo.ConsumidoCusto) + '   |   Saldos restantes: Crédito ' +
    FormatMoeda(FResumo.SaldoRestanteCredito) + ' | Débito ' +
    FormatMoeda(FResumo.SaldoRestanteDebito) + ' | Pix ' +
    FormatMoeda(FResumo.SaldoRestantePix);
end;

procedure TfrmPrincipal.AtualizarGridProdutos;
var
  I, Ordenacao, Filtro, TopAntigo: Integer;
  P: TProdutoEstoque;
  Termo, Texto: string;
  Row: Integer;
  IncluirTxt: string;
  OrdenacaoLocal: Integer;
begin
  if (grdProdutos = nil) or (FListaFiltrada = nil) then
    Exit;

  Termo := UpperCase(Trim(edtBusca.Text));
  Filtro := cmbFiltroProdutos.ItemIndex;
  FListaFiltrada.Clear;

  for I := 0 to FProdutos.Count - 1 do
  begin
    P := FProdutos[I];
    case Filtro of
      1: if not (P.EstoqueInicial > 0.0001) then Continue;
      2: if not (P.EstoqueInicial < -0.0001) then Continue;
      3: if Abs(P.EstoqueInicial) > 0.0001 then Continue;
      4: if not (P.Incluido and P.PodeIncluir) then Continue;
      5: if not (P.Consumido > 0.0001) then Continue;
    end;
    if Termo <> '' then
    begin
      Texto := UpperCase(P.Codigo + ' ' + P.CodigoMacro + ' ' + P.Nome + ' ' +
        P.Fornecedor + ' ' + P.Unidade);
      if Pos(Termo, Texto) = 0 then
        Continue;
    end;
    FListaFiltrada.Add(P);
  end;

  Ordenacao := cmbOrdenacaoProdutos.ItemIndex;
  if FListaFiltrada.Count > 1 then
  begin
    OrdenacaoLocal := Ordenacao;
    FListaFiltrada.Sort(TComparer<TProdutoEstoque>.Construct(
      function(const A, B: TProdutoEstoque): Integer
      begin
        Result := CompararProdutos(A, B, OrdenacaoLocal);
      end));
  end;

  TopAntigo := grdProdutos.TopRow;
  grdProdutos.RowCount := FListaFiltrada.Count + 1;
  for Row := 0 to FListaFiltrada.Count - 1 do
  begin
    P := FListaFiltrada[Row];
    if P.PodeIncluir then
    begin
      if P.Incluido then
        IncluirTxt := 'Sim'
      else
        IncluirTxt := 'Não';
    end
    else
      IncluirTxt := '-';
    grdProdutos.Cells[0, Row + 1] := IncluirTxt;
    grdProdutos.Cells[1, Row + 1] := P.CodigoMacro;
    grdProdutos.Cells[2, Row + 1] := P.Nome;
    grdProdutos.Cells[3, Row + 1] := P.Unidade;
    grdProdutos.Cells[4, Row + 1] := P.Fornecedor;
    grdProdutos.Cells[5, Row + 1] := FormatValor(P.PrecoCusto);
    grdProdutos.Cells[6, Row + 1] := FormatValor(P.PrecoEfetivo);
    grdProdutos.Cells[7, Row + 1] := FormatNumeroEstoque(P.EstoqueInicial);
    grdProdutos.Cells[8, Row + 1] := FormatNumeroEstoque(P.Consumido);
    grdProdutos.Cells[9, Row + 1] := FormatNumeroEstoque(P.EstoqueRemanescente);
    grdProdutos.Cells[10, Row + 1] := FormatValor(P.EstoqueInicial * P.PrecoEfetivo);
    grdProdutos.Cells[11, Row + 1] := FormatNumeroEstoque(P.Entradas);
    grdProdutos.Cells[12, Row + 1] := FormatNumeroEstoque(P.Saidas);
    grdProdutos.Cells[13, Row + 1] := FormatNumeroEstoque(P.KardexSaldo);
    grdProdutos.Cells[14, Row + 1] := P.StatusTexto;
  end;
  if TopAntigo > FListaFiltrada.Count then
    TopAntigo := FListaFiltrada.Count;
  if TopAntigo < 0 then
    TopAntigo := 0;
  if TopAntigo > 0 then
    grdProdutos.TopRow := TopAntigo;
  grdProdutos.Invalidate;
end;

procedure TfrmPrincipal.AlternarInclusaoProduto(P: TProdutoEstoque);
begin
  if (FMacroThread <> nil) or (P = nil) or (not P.PodeIncluir) then
    Exit;
  P.Incluido := not P.Incluido;
  AtualizarResumoEstoque;
  AtualizarResumoSimulacao;
  AtualizarGridProdutos;
  if FCupons.Count > 0 then
    lblStatus.Caption := 'Inclusão alterada. Gere os cupons novamente para aplicar a mudança.'
  else
    lblStatus.Caption := 'Produto ' + P.CodigoMacro + ' - ' + P.Nome + ': ' + P.StatusTexto;
end;

{ TfrmPrincipal - eventos de simulação }

procedure TfrmPrincipal.BotaoGerarClick(Sender: TObject);
var
  Cred, Deb, Pix: Double;
  Qtd: Integer;
  Erro: string;
  Estrategia: TEstrategiaEstoque;
  Sim: TSimulador;
  Novos: TObjectList<TCupom>;
  Resumo: TResumoSimulacao;
  Texto: string;
begin
  if FMacroThread <> nil then
    Exit;

  if not ParseMoeda(edtCredito.Text, Cred) then
  begin
    MessageDlg('Valor inválido para o Crédito. Use, por exemplo, 500.00 ou 500,00.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if not ParseMoeda(edtDebito.Text, Deb) then
  begin
    MessageDlg('Valor inválido para o Débito. Use, por exemplo, 300.00 ou 300,00.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if not ParseMoeda(edtPix.Text, Pix) then
  begin
    MessageDlg('Valor inválido para o Pix. Use, por exemplo, 200.00 ou 200,00.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Cred < 0) or (Deb < 0) or (Pix < 0) then
  begin
    MessageDlg('Os valores de saldo não podem ser negativos.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if (not TryStrToInt(Trim(edtQuantidade.Text), Qtd)) or (Qtd < 1) or (Qtd > 500) then
  begin
    MessageDlg('A quantidade de cupons deve ser um número inteiro entre 1 e 500.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Cred + Deb + Pix) <= 0 then
  begin
    MessageDlg('Informe pelo menos um saldo maior que zero.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if FProdutos.Count = 0 then
  begin
    MessageDlg('Nenhum produto carregado. Conecte-se ao banco na aba Banco de Dados.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  case cmbEstrategia.ItemIndex of
    1: Estrategia := eeEquilibrado;
    2: Estrategia := eeConcentrado;
    3: Estrategia := eeAleatorio;
  else
    Estrategia := eeExcesso;
  end;

  LimparSimulacao;
  Novos := TObjectList<TCupom>.Create(True);
  try
    Sim := TSimulador.Create(FProdutos, Estrategia);
    try
      if not Sim.Gerar(Cred, Deb, Pix, Qtd, Novos, Resumo, Erro) then
      begin
        MessageDlg(Erro, mtWarning, [mbOK], 0);
        lblStatus.Caption := 'Simulação não gerou cupons: ' + Erro;
        Exit;
      end;
    finally
      Sim.Free;
    end;

    FCupons.Free;
    FCupons := Novos;
    Novos := nil;
    FResumo := Resumo;

    Texto := MontarTextoCompleto(FCupons, FResumo);
    mmoCupons.Text := Texto;

    AtualizarResumoSimulacao;
    AtualizarResumoEstoque;
    AtualizarGridProdutos;
    AtualizarEstadoUI;

    lblStatus.Caption := Format(
      '%d cupons gerados com sucesso. Total vendido: %s. Redução do estoque elegível: %s.',
      [FResumo.TotalCupons, FormatMoeda(FResumo.TotalVendido),
       FormatPercentual(FResumo.ReducaoPercentual)]);
  finally
    Novos.Free;
  end;
end;

procedure TfrmPrincipal.BotaoLimparClick(Sender: TObject);
begin
  if FMacroThread <> nil then
    Exit;
  LimparSimulacao;
  lblStatus.Caption := 'Resultados limpos. Produtos disponíveis para nova simulação.';
end;

procedure TfrmPrincipal.BotaoExecutarMacroClick(Sender: TObject);
var
  Config: TConfigMacro;
  Erro, Msg: string;
begin
  if FMacroThread <> nil then
    Exit;
  if FCupons.Count = 0 then
  begin
    MessageDlg('Nenhum cupom gerado para executar!', mtWarning, [mbOK], 0);
    Exit;
  end;

  if not LerEditsMacro(Config, Erro) then
  begin
    MessageDlg(Erro, mtWarning, [mbOK], 0);
    Exit;
  end;
  FPerfisMacro[FPerfilMacroAtual] := Config;
  SalvarConfiguracoesMacroNoArquivo;

  Msg := 'AUTOMAÇÃO DE TECLADO REAL' + #13#10 + #13#10 +
    Format('Serão executados %d cupons automaticamente com o perfil %s.',
      [FCupons.Count, NomePerfilMacro(FPerfilMacroAtual)]) + #13#10 + #13#10 +
    'PROCESSO POR CUPOM:' + #13#10 +
    '  - Cada item: quantidade * código + Enter' + #13#10 +
    '  - F7 para finalizar' + #13#10 +
    '  - Setas para selecionar pagamento (Crédito=2, Débito=3, Pix=5)' + #13#10 +
    '  - Enter 3x para confirmar' + #13#10 +
    '  - ESC 2x para sair' + #13#10 + #13#10 +
    'IMPORTANTE:' + #13#10 +
    '  - Posicione o cursor no PDV durante a contagem inicial.' + #13#10 +
    '  - Deixe o sistema de PDV aberto e pronto.' + #13#10 +
    '  - Não mexa no mouse/teclado durante a execução.' + #13#10 +
    '  - Use Pausar/Cancelar se precisar intervir.' + #13#10 + #13#10 +
    'Deseja continuar?';

  if MessageDlg(Msg, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  FMacroPausadoUI := False;
  FEncerrarAposMacro := False;
  pbProgresso.Position := 0;
  lblProgresso.Caption := '0%';

  FMacroThread := TMacroThread.Create(FCupons, Config, MacroStatus,
    MacroProgresso, MacroFinalizada);
  FMacroThread.Start;
  lblStatus.Caption := 'Preparando execução automática...';
  AtualizarEstadoUI;
end;

procedure TfrmPrincipal.BotaoPausarMacroClick(Sender: TObject);
begin
  if FMacroThread = nil then
    Exit;
  FMacroThread.Pausar;
  FMacroPausadoUI := True;
  lblStatus.Caption := 'Execução pausada pelo usuário.';
  AtualizarEstadoUI;
end;

procedure TfrmPrincipal.BotaoRetomarMacroClick(Sender: TObject);
begin
  if FMacroThread = nil then
    Exit;
  FMacroThread.Retomar;
  FMacroPausadoUI := False;
  lblStatus.Caption := 'Retomando... Posicione o cursor no PDV!';
  AtualizarEstadoUI;
end;

procedure TfrmPrincipal.BotaoCancelarMacroClick(Sender: TObject);
begin
  if FMacroThread = nil then
    Exit;
  if MessageDlg('Deseja realmente cancelar a execução?', mtConfirmation,
    [mbYes, mbNo], 0) = mrYes then
  begin
    FMacroThread.Cancelar;
    lblStatus.Caption := 'Cancelando execução...';
    btnCancelarMacro.Enabled := False;
  end;
end;

procedure TfrmPrincipal.BotaoExportarJSONClick(Sender: TObject);
var
  Dialogo: TSaveDialog;
begin
  if FCupons.Count = 0 then
  begin
    MessageDlg('Nenhum cupom gerado para exportar!', mtWarning, [mbOK], 0);
    Exit;
  end;

  Dialogo := TSaveDialog.Create(Self);
  try
    Dialogo.Title := 'Exportar cupons para JSON';
    Dialogo.Filter := 'Arquivos JSON (*.json)|*.json|Todos os arquivos (*.*)|*.*';
    Dialogo.DefaultExt := 'json';
    Dialogo.FileName := 'cupons_macro_' + FormatDateTime('yyyymmdd_hhnnss', Now) + '.json';
    Dialogo.Options := [ofOverwritePrompt, ofHideReadOnly];
    if Dialogo.Execute then
    begin
      try
        SalvarTextoUTF8(Dialogo.FileName, ExportarCuponsJSON(FCupons));
        lblStatus.Caption := 'Cupons exportados para: ' + Dialogo.FileName;
        MessageDlg('Cupons exportados com sucesso!' + #13#10 + Dialogo.FileName,
          mtInformation, [mbOK], 0);
      except
        on E: Exception do
          MessageDlg('Erro ao exportar: ' + E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    Dialogo.Free;
  end;
end;

{ TfrmPrincipal - eventos de macro }

procedure TfrmPrincipal.PerfilMacroChange(Sender: TObject);
var
  NovoIdx: Integer;
begin
  if FCarregandoMacro or FConstruindoUI or (FMacroThread <> nil) then
    Exit;
  NovoIdx := cmbPerfilMacro.ItemIndex;
  if (NovoIdx < 0) or (NovoIdx > 2) or (NovoIdx = FPerfilMacroAtual) then
    Exit;

  LerEditsMacroSemErro(FPerfisMacro[FPerfilMacroAtual]);
  FPerfilMacroAtual := NovoIdx;
  FCarregandoMacro := True;
  try
    PreencherEditsMacro(FPerfisMacro[FPerfilMacroAtual]);
  finally
    FCarregandoMacro := False;
  end;
  lblPerfilMacroInfo.Caption := 'Perfil selecionado: ' +
    NomePerfilMacro(FPerfilMacroAtual) + '. Edite os tempos em ms conforme necessário.';
  try
    SalvarIndicePerfilMacro(FPerfilMacroAtual);
  except
  end;
end;

procedure TfrmPrincipal.BotaoSalvarMacroClick(Sender: TObject);
var
  Config: TConfigMacro;
  Erro: string;
  I: Integer;
begin
  if FMacroThread <> nil then
    Exit;
  if not LerEditsMacro(Config, Erro) then
  begin
    MessageDlg(Erro, mtWarning, [mbOK], 0);
    Exit;
  end;
  FPerfisMacro[FPerfilMacroAtual] := Config;
  try
    for I := 0 to 2 do
      SalvarConfigMacro(I, FPerfisMacro[I]);
    SalvarIndicePerfilMacro(FPerfilMacroAtual);
    lblStatus.Caption := 'Configurações de macro salvas para o perfil ' +
      NomePerfilMacro(FPerfilMacroAtual) + '.';
  except
    on E: Exception do
      MessageDlg('Erro ao salvar configurações: ' + E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TfrmPrincipal.BotaoRestaurarMacroClick(Sender: TObject);
begin
  if FMacroThread <> nil then
    Exit;
  FPerfisMacro[FPerfilMacroAtual] := MacroPresetPorIndice(FPerfilMacroAtual);
  FCarregandoMacro := True;
  try
    PreencherEditsMacro(FPerfisMacro[FPerfilMacroAtual]);
  finally
    FCarregandoMacro := False;
  end;
  lblStatus.Caption := 'Perfil ' + NomePerfilMacro(FPerfilMacroAtual) +
    ' restaurado para os valores padrão.';
end;

procedure TfrmPrincipal.MacroStatus(const AStatus: string);
begin
  lblStatus.Caption := AStatus;
end;

procedure TfrmPrincipal.MacroProgresso(AProgresso: Integer);
begin
  if AProgresso < 0 then
    AProgresso := 0
  else if AProgresso > 100 then
    AProgresso := 100;
  pbProgresso.Position := AProgresso;
  lblProgresso.Caption := IntToStr(AProgresso) + '%';
end;

procedure TfrmPrincipal.MacroFinalizada(ASucesso: Boolean; const AMensagem: string);
var
  Encerrar: Boolean;
begin
  FMacroThread := nil;
  FMacroPausadoUI := False;
  lblStatus.Caption := AMensagem;
  if ASucesso then
  begin
    pbProgresso.Position := 100;
    lblProgresso.Caption := '100%';
  end;
  AtualizarEstadoUI;
  if (not ASucesso) and (Pos('Erro:', AMensagem) = 1) then
    MessageDlg(AMensagem, mtError, [mbOK], 0);
  Encerrar := FEncerrarAposMacro;
  FEncerrarAposMacro := False;
  if Encerrar then
    PostMessage(Handle, WM_CLOSE, 0, 0);
end;

{ TfrmPrincipal - eventos de produtos }

procedure TfrmPrincipal.BuscaProdutoChange(Sender: TObject);
begin
  if FConstruindoUI then
    Exit;
  FTimerFiltro.Enabled := False;
  FTimerFiltro.Enabled := True;
end;

procedure TfrmPrincipal.TimerFiltroTimer(Sender: TObject);
begin
  FTimerFiltro.Enabled := False;
  AtualizarGridProdutos;
end;

procedure TfrmPrincipal.FiltroOrdenacaoChange(Sender: TObject);
begin
  if FConstruindoUI then
    Exit;
  AtualizarGridProdutos;
end;

procedure TfrmPrincipal.GridProdutosClick(Sender: TObject);
var
  Pt: TPoint;
  Coord: TGridCoord;
  Idx: Integer;
begin
  if FMacroThread <> nil then
    Exit;
  if grdProdutos.RowCount <= 1 then
    Exit;
  Pt := grdProdutos.ScreenToClient(Mouse.CursorPos);
  Coord := grdProdutos.MouseCoord(Pt.X, Pt.Y);
  if (Coord.Y >= 1) and (Coord.X = 0) then
  begin
    Idx := Coord.Y - 1;
    if (Idx >= 0) and (Idx < FListaFiltrada.Count) then
      AlternarInclusaoProduto(FListaFiltrada[Idx]);
  end;
end;

procedure TfrmPrincipal.GridProdutosDrawCell(Sender: TObject; ACol, ARow: Longint;
  Rect: TRect; State: TGridDrawState);
var
  P: TProdutoEstoque;
  S: string;
  R: TRect;
  Bg, Fg: TColor;
  Alinhamento: UINT;
  Negrito: Boolean;
begin
  if (ARow > 0) and (ARow - 1 >= FListaFiltrada.Count) then
    Exit;

  R := Rect;
  if ARow = 0 then
  begin
    Bg := RGBColor(31, 41, 55);
    Fg := clWhite;
    Negrito := True;
  end
  else
  begin
    P := FListaFiltrada[ARow - 1];
    if (gdRowSelected in State) or (gdSelected in State) then
    begin
      Bg := RGBColor(219, 234, 254);
      Fg := RGBColor(30, 58, 138);
      Negrito := (ACol = 0);
    end
    else if not P.PodeIncluir then
    begin
      Bg := RGBColor(249, 250, 251);
      Fg := RGBColor(107, 114, 128);
      Negrito := False;
    end
    else if P.EstoqueInicial < -0.0001 then
    begin
      Bg := RGBColor(254, 242, 242);
      Fg := RGBColor(185, 28, 28);
      Negrito := False;
    end
    else if P.Consumido > 0.0001 then
    begin
      Bg := RGBColor(240, 253, 244);
      Fg := RGBColor(22, 101, 52);
      Negrito := False;
    end
    else if not P.Incluido then
    begin
      Bg := RGBColor(249, 250, 251);
      Fg := RGBColor(75, 85, 99);
      Negrito := False;
    end
    else
    begin
      Bg := clWhite;
      Fg := RGBColor(31, 41, 55);
      Negrito := False;
    end;

    if ACol = 0 then
    begin
      Negrito := True;
      if P.Incluido then
        Fg := RGBColor(21, 128, 61)
      else if P.PodeIncluir then
        Fg := RGBColor(185, 28, 28)
      else
        Fg := RGBColor(107, 114, 128);
    end;
  end;

  with grdProdutos.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := Bg;
    FillRect(R);
    Font.Color := Fg;
    if Negrito then
      Font.Style := [fsBold]
    else
      Font.Style := [];
    Brush.Style := bsClear;
  end;

  S := grdProdutos.Cells[ACol, ARow];
  Inc(R.Left, 4);
  Dec(R.Right, 3);
  if ARow = 0 then
  begin
    if (ACol = 2) or (ACol = 4) then
      Alinhamento := DT_LEFT
    else
      Alinhamento := DT_CENTER;
  end
  else
  begin
    case ACol of
      0, 3, 14: Alinhamento := DT_CENTER;
      5, 6, 7, 8, 9, 10, 11, 12, 13: Alinhamento := DT_RIGHT;
    else
      Alinhamento := DT_LEFT;
    end;
  end;
  DrawText(grdProdutos.Canvas.Handle, S, Length(S), R,
    Alinhamento or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
  grdProdutos.Canvas.Brush.Style := bsSolid;
end;

procedure TfrmPrincipal.BotaoMarcarElegiveisClick(Sender: TObject);
var
  I: Integer;
begin
  if FMacroThread <> nil then
    Exit;
  for I := 0 to FProdutos.Count - 1 do
    FProdutos[I].Incluido := FProdutos[I].PodeIncluir;
  AtualizarResumoEstoque;
  AtualizarResumoSimulacao;
  AtualizarGridProdutos;
  if FCupons.Count > 0 then
    lblStatus.Caption := 'Produtos elegíveis marcados. Gere os cupons novamente para aplicar.'
  else
    lblStatus.Caption := 'Todos os produtos com estoque positivo e preço válido foram marcados.';
end;

procedure TfrmPrincipal.BotaoDesmarcarTodosClick(Sender: TObject);
var
  I: Integer;
begin
  if FMacroThread <> nil then
    Exit;
  for I := 0 to FProdutos.Count - 1 do
    FProdutos[I].Incluido := False;
  AtualizarResumoEstoque;
  AtualizarResumoSimulacao;
  AtualizarGridProdutos;
  if FCupons.Count > 0 then
    lblStatus.Caption := 'Produtos desmarcados. Gere os cupons novamente para aplicar.'
  else
    lblStatus.Caption := 'Todos os produtos foram desmarcados da simulação.';
end;

procedure TfrmPrincipal.BotaoAtualizarProdutosClick(Sender: TObject);
var
  Erro: string;
  Config: TConfigBanco;
begin
  if FMacroThread <> nil then
    Exit;
  Config := FConfigBanco;
  if Trim(Config.Caminho) = '' then
  begin
    if not LerConfigBancoDosCampos(Config, Erro) then
    begin
      MessageDlg(Erro, mtWarning, [mbOK], 0);
      Exit;
    end;
  end;
  CarregarProdutosDoBanco(Config, False);
end;

{ TfrmPrincipal - eventos de banco de dados }

procedure TfrmPrincipal.BotaoTestarBancoClick(Sender: TObject);
var
  Config: TConfigBanco;
  Erro, Versao: string;
begin
  if FMacroThread <> nil then
    Exit;
  if not LerConfigBancoDosCampos(Config, Erro) then
  begin
    MessageDlg(Erro, mtWarning, [mbOK], 0);
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    try
      Versao := '';
      if FDados.TestarConexao(Config, Versao) then
      begin
        AtualizarLabelClienteFB(Config);
        lblDbStatus.Caption := 'Conexão OK! Firebird ' + Versao;
        lblDbStatus.Font.Color := RGBColor(21, 128, 61);
        MessageDlg('Conexão realizada com sucesso!' + #13#10 + 'Firebird ' + Versao,
          mtInformation, [mbOK], 0);
      end;
    except
      on E: Exception do
      begin
        lblDbStatus.Caption := 'Falha na conexão: ' + E.Message;
        lblDbStatus.Font.Color := RGBColor(185, 28, 28);
        MessageDlg('Falha na conexão:' + #13#10 + E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmPrincipal.BotaoSalvarBancoClick(Sender: TObject);
var
  Config: TConfigBanco;
  Erro: string;
begin
  if FMacroThread <> nil then
    Exit;
  if not LerConfigBancoDosCampos(Config, Erro) then
  begin
    MessageDlg(Erro, mtWarning, [mbOK], 0);
    Exit;
  end;
  if CarregarProdutosDoBanco(Config, True) then
    lblDbStatus.Font.Color := RGBColor(21, 128, 61);
end;

procedure TfrmPrincipal.BotaoRestaurarBancoClick(Sender: TObject);
var
  Config: TConfigBanco;
begin
  if FMacroThread <> nil then
    Exit;
  Config := ConfigBancoPadrao;
  AplicarConfigBancoNosCampos(Config);
  AtualizarLabelClienteFB(Config);
  lblDbStatus.Caption := 'Valores padrão restaurados. Clique em "Salvar e Recarregar Estoque" para conectar.';
  lblDbStatus.Font.Color := RGBColor(51, 65, 85);
end;

{ TfrmPrincipal - ciclo de vida }

procedure TfrmPrincipal.FormCreate(Sender: TObject);
begin
  FDados := TDadosFirebird.Create;
  FProdutos := TObjectList<TProdutoEstoque>.Create(True);
  FCupons := TObjectList<TCupom>.Create(True);
  FListaFiltrada := TList<TProdutoEstoque>.Create;
  FResumo.Limpar;
  Randomize;

  FTimerFiltro := TTimer.Create(Self);
  FTimerFiltro.Enabled := False;
  FTimerFiltro.Interval := 300;
  FTimerFiltro.OnTimer := TimerFiltroTimer;

  FConstruindoUI := True;
  try
    ConstruirUI;
  finally
    FConstruindoUI := False;
  end;

  CarregarConfiguracoesIniciais;
  AtualizarResumoSimulacao;
  AtualizarResumoEstoque;
  AtualizarGridProdutos;
  AtualizarEstadoUI;
  lblStatus.Caption := 'Pronto. Conectando ao banco de dados...';
end;

procedure TfrmPrincipal.FormShow(Sender: TObject);
begin
  if FJaCarregouProdutos then
    Exit;
  FJaCarregouProdutos := True;
  CarregarProdutosDoBanco(FConfigBanco, False);
end;

procedure TfrmPrincipal.FormDestroy(Sender: TObject);
begin
  if FMacroThread <> nil then
    FMacroThread.Cancelar;
  FListaFiltrada.Free;
  FCupons.Free;
  FProdutos.Free;
  FDados.Free;
end;

procedure TfrmPrincipal.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FMacroThread <> nil then
  begin
    CanClose := False;
    if MessageDlg('Há uma execução automática em andamento. Deseja cancelar e sair?',
      mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    begin
      FEncerrarAposMacro := True;
      FMacroThread.Cancelar;
      lblStatus.Caption := 'Cancelando execução para fechar...';
    end;
    Exit;
  end;
  SalvarConfiguracoesMacroNoArquivo;
  CanClose := True;
end;

end.
