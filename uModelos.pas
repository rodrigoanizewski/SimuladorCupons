unit uModelos;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

const
  FORMA_CREDITO = 'Cartão de Crédito';
  FORMA_DEBITO  = 'Cartão de Débito';
  FORMA_PIX     = 'Pix';

type
  TProdutoEstoque = class
  private
    function GetEstoquePositivo: Boolean;
    function GetTemPreco: Boolean;
    function GetPodeIncluir: Boolean;
    function GetStatusTexto: string;
  public
    Codigo: string;
    CodigoInt: Integer;
    CodigoMacro: string;
    Nome: string;
    Unidade: string;
    Fornecedor: string;
    PrecoCusto: Double;
    PrecoVenda: Double;
    PrecoEfetivo: Double;
    PrecoFallback: Boolean;

    // Estoque real (C000100 agregado por produto/filial)
    EstoqueInicial: Double;
    EstoqueContabilInicial: Double;
    Entradas: Double;
    Saidas: Double;
    QtdFiliais: Integer;

    // Conferência kardex (C000032)
    KardexSaldo: Double;
    UltimoMovimento: TDateTime;

    // Campos da simulação em memória (não alteram o banco)
    EstoqueRemanescente: Double;
    Consumido: Double;
    PesoSimulacao: Double;
    Incluido: Boolean;

    procedure ResetarSimulacao;
    property EstoquePositivo: Boolean read GetEstoquePositivo;
    property TemPreco: Boolean read GetTemPreco;
    property PodeIncluir: Boolean read GetPodeIncluir;
    property StatusTexto: string read GetStatusTexto;
  end;

  TItemCupom = class
  public
    Produto: TProdutoEstoque;
    Codigo: string;
    CodigoInt: Integer;
    CodigoMacro: string;
    Nome: string;
    Unidade: string;
    Quantidade: Double;
    QuantidadeOriginal: Double;
    PrecoUnitario: Double;
    ValorTotal: Double;
    function QuantidadeTexto: string;
  end;

  TCupom = class
  public
    NumeroCupom: Integer;
    FormaPagamento: string;
    Total: Double;
    DataHora: string;
    Itens: TObjectList<TItemCupom>;
    constructor Create;
    destructor Destroy; override;
  end;

  TResumoSimulacao = record
    TotalCupons: Integer;
    TotalItens: Integer;
    ProdutosAfetados: Integer;
    VendasCredito: Double;
    VendasDebito: Double;
    VendasPix: Double;
    TotalVendido: Double;
    EstoqueInicialElegivelVenda: Double;
    EstoqueInicialElegivelCusto: Double;
    ConsumidoVenda: Double;
    ConsumidoCusto: Double;
    EstoqueRestanteElegivelVenda: Double;
    EstoqueRestanteElegivelCusto: Double;
    ReducaoPercentual: Double;
    SaldoRestanteCredito: Double;
    SaldoRestanteDebito: Double;
    SaldoRestantePix: Double;
    EstoquePositivoTotalVenda: Double;
    EstoquePositivoTotalCusto: Double;
    procedure Limpar;
  end;

  TConfigBanco = record
    Caminho: string;
    Servidor: string;
    Porta: Integer;
    Usuario: string;
    Senha: string;
    ClienteFB: string;
  end;

  TConfigMacro = record
    IntervaloTeclasMs: Integer;
    AposQuantidadeMs: Integer;
    AposAsteriscoMs: Integer;
    AposCodigoMs: Integer;
    AposEnterItemMs: Integer;
    AposF7Ms: Integer;
    EntreSetasMs: Integer;
    AposSelecaoPagMs: Integer;
    EntreEntersMs: Integer;
    AntesEscMs: Integer;
    EntreEscsMs: Integer;
    EntreCuponsMs: Integer;
    ContagemInicialSeg: Integer;
  end;

  TEstrategiaEstoque = (eeEquilibrado, eeExcesso, eeConcentrado, eeAleatorio);

function CodigoMacroDe(const ACodigo: string): string;
function NormalizarUnidade(const AUnidade: string): string;
function Arredondar2(const Valor: Double): Double;
function Arredondar3(const Valor: Double): Double;
function FormatValor(const Valor: Double): string;
function FormatMoeda(const Valor: Double): string;
function FormatNumeroEstoque(const Valor: Double): string;
function FormatPercentual(const Valor: Double): string;
function FormatQuantidade(const Quantidade: Double; const Unidade: string): string;
function FormatoJSONMoeda(const Valor: Double): string;
function FormatoJSONNumero(const Valor: Double): string;
function ParseMoeda(const Texto: string; out Valor: Double): Boolean;

implementation

var
  GFormatoBR: TFormatSettings;
  GFormatoInv: TFormatSettings;

function CodigoMacroDe(const ACodigo: string): string;
var
  CodLimpo: string;
  N: Integer;
begin
  CodLimpo := Trim(ACodigo);
  N := StrToIntDef(CodLimpo, 0);
  if N > 0 then
    Result := Format('%.3d', [N])
  else
    Result := CodLimpo;
end;

function NormalizarUnidade(const AUnidade: string): string;
begin
  Result := UpperCase(Trim(AUnidade));
  if Result = '' then
    Result := 'UN';
end;

function Arredondar2(const Valor: Double): Double;
begin
  Result := Round(Valor * 100.0) / 100.0;
end;

function Arredondar3(const Valor: Double): Double;
begin
  Result := Round(Valor * 1000.0) / 1000.0;
end;

function FormatValor(const Valor: Double): string;
begin
  Result := FormatFloat('#,##0.00', Valor, GFormatoBR);
end;

function FormatMoeda(const Valor: Double): string;
begin
  Result := 'R$ ' + FormatValor(Valor);
end;

function FormatNumeroEstoque(const Valor: Double): string;
begin
  Result := FormatFloat('#,##0.###', Valor, GFormatoBR);
end;

function FormatPercentual(const Valor: Double): string;
begin
  Result := FormatFloat('0.00', Valor, GFormatoBR) + '%';
end;

function FormatQuantidade(const Quantidade: Double; const Unidade: string): string;
begin
  if NormalizarUnidade(Unidade) = 'KG' then
    Result := FormatFloat('0.000', Quantidade, GFormatoBR)
  else
    Result := IntToStr(Round(Quantidade));
end;

function FormatoJSONMoeda(const Valor: Double): string;
begin
  Result := FormatFloat('0.00', Valor, GFormatoInv);
end;

function FormatoJSONNumero(const Valor: Double): string;
begin
  Result := FormatFloat('0.###', Valor, GFormatoInv);
end;

function ParseMoeda(const Texto: string; out Valor: Double): Boolean;
var
  S: string;
  Posicao: Integer;
begin
  Result := False;
  Valor := 0;
  S := Trim(Texto);
  if S = '' then
    Exit;

  if (Length(S) >= 2) and (UpCase(S[1]) = 'R') and (S[2] = '$') then
    S := Trim(Copy(S, 3, MaxInt));
  S := StringReplace(S, ' ', '', [rfReplaceAll]);
  if S = '' then
    Exit;

  if (Pos(',', S) > 0) and (Pos('.', S) > 0) then
  begin
    if LastDelimiter(',', S) > LastDelimiter('.', S) then
    begin
      // Formato brasileiro: 1.234,56
      S := StringReplace(S, '.', '', [rfReplaceAll]);
      S := StringReplace(S, ',', '.', [rfReplaceAll]);
    end
    else
    begin
      // Formato norte-americano: 1,234.56
      S := StringReplace(S, ',', '', [rfReplaceAll]);
    end;
  end
  else if Pos(',', S) > 0 then
  begin
    Posicao := Pos(',', S);
    if Pos(',', Copy(S, Posicao + 1, MaxInt)) > 0 then
      // Várias vírgulas: separador de milhar
      S := StringReplace(S, ',', '', [rfReplaceAll])
    else
      // Uma vírgula: separador decimal
      S := StringReplace(S, ',', '.', [rfReplaceAll]);
  end;

  Result := TryStrToFloat(S, Valor, GFormatoInv);
end;

{ TProdutoEstoque }

function TProdutoEstoque.GetEstoquePositivo: Boolean;
begin
  Result := EstoqueInicial > 0.0001;
end;

function TProdutoEstoque.GetTemPreco: Boolean;
begin
  Result := PrecoEfetivo > 0;
end;

function TProdutoEstoque.GetPodeIncluir: Boolean;
begin
  Result := EstoquePositivo and TemPreco;
end;

function TProdutoEstoque.GetStatusTexto: string;
begin
  if EstoqueInicial < -0.0001 then
    Result := 'Negativo'
  else if not EstoquePositivo then
    Result := 'Zerado'
  else if not TemPreco then
    Result := 'Sem preço'
  else if Incluido then
    Result := 'Incluído'
  else
    Result := 'Excluído';
end;

procedure TProdutoEstoque.ResetarSimulacao;
begin
  EstoqueRemanescente := EstoqueInicial;
  Consumido := 0;
  PesoSimulacao := 0;
end;

{ TItemCupom }

function TItemCupom.QuantidadeTexto: string;
begin
  Result := FormatQuantidade(Quantidade, Unidade);
end;

{ TCupom }

constructor TCupom.Create;
begin
  inherited Create;
  Itens := TObjectList<TItemCupom>.Create(True);
end;

destructor TCupom.Destroy;
begin
  Itens.Free;
  inherited Destroy;
end;

{ TResumoSimulacao }

procedure TResumoSimulacao.Limpar;
begin
  TotalCupons := 0;
  TotalItens := 0;
  ProdutosAfetados := 0;
  VendasCredito := 0;
  VendasDebito := 0;
  VendasPix := 0;
  TotalVendido := 0;
  EstoqueInicialElegivelVenda := 0;
  EstoqueInicialElegivelCusto := 0;
  ConsumidoVenda := 0;
  ConsumidoCusto := 0;
  EstoqueRestanteElegivelVenda := 0;
  EstoqueRestanteElegivelCusto := 0;
  ReducaoPercentual := 0;
  SaldoRestanteCredito := 0;
  SaldoRestanteDebito := 0;
  SaldoRestantePix := 0;
  EstoquePositivoTotalVenda := 0;
  EstoquePositivoTotalCusto := 0;
end;

initialization
  GFormatoBR := TFormatSettings.Create;
  GFormatoBR.DecimalSeparator := ',';
  GFormatoBR.ThousandSeparator := '.';

  GFormatoInv := TFormatSettings.Create;
  GFormatoInv.DecimalSeparator := '.';
  GFormatoInv.ThousandSeparator := ',';

end.
