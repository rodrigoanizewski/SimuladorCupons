unit uBancoDados;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, uModelos;

type
  TDadosFirebird = class
  public
    function ClienteFBResolvido(const AConfig: TConfigBanco): string;
    function TestarConexao(const AConfig: TConfigBanco; out AVersao: string): Boolean;
    function CarregarProdutos(const AConfig: TConfigBanco): TObjectList<TProdutoEstoque>;
  end;

implementation

uses
  Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Stan.Param,
  FireDAC.DatS, FireDAC.DApt.Intf, FireDAC.DApt,
  FireDAC.Phys.Intf, FireDAC.Phys, FireDAC.Phys.FB, FireDAC.Phys.FBDef,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client, FireDAC.Comp.UI,
  FireDAC.UI.Intf, FireDAC.VCLUI.Wait;

const
  // Consulta somente leitura:
  //  - C000025: cadastro de produtos
  //  - C000100: estoque real por produto/filial (agregado por produto)
  //  - C000032: movimentações (saldo kardex para conferência)
  //  - C000009: fornecedores (nome/fantasia)
  SQL_PRODUTOS =
    'SELECT ' +
    '  P.CODIGO AS CODIGO, ' +
    '  TRIM(P.PRODUTO) AS PRODUTO, ' +
    '  TRIM(P.UNIDADE) AS UNIDADE, ' +
    '  CASE ' +
    '    WHEN TRIM(COALESCE(F.FANTASIA, '''')) <> '''' THEN TRIM(F.FANTASIA) ' +
    '    WHEN F.NOME IS NOT NULL THEN TRIM(F.NOME) ' +
    '    ELSE '''' ' +
    '  END AS FORNECEDOR, ' +
    '  COALESCE(P.PRECOCUSTO, 0) AS PRECO_CUSTO, ' +
    '  COALESCE(P.PRECOVENDA, 0) AS PRECO_VENDA, ' +
    '  COALESCE(E.ESTOQUE_INICIAL, 0) AS ESTOQUE_INICIAL_TOTAL, ' +
    '  COALESCE(E.ENTRADAS, 0) AS ENTRADAS_TOTAL, ' +
    '  COALESCE(E.SAIDAS, 0) AS SAIDAS_TOTAL, ' +
    '  COALESCE(E.ESTOQUE_ATUAL, 0) AS ESTOQUE_ATUAL_TOTAL, ' +
    '  COALESCE(E.QTD_FILIAIS, 0) AS QTD_FILIAIS, ' +
    '  COALESCE(K.KARDEX_SALDO, 0) AS KARDEX_SALDO, ' +
    '  K.ULTIMO_MOVIMENTO AS ULTIMO_MOVIMENTO ' +
    'FROM C000025 P ' +
    'LEFT JOIN ( ' +
    '  SELECT CODPRODUTO, ' +
    '         SUM(ESTOQUE_INICIAL) AS ESTOQUE_INICIAL, ' +
    '         SUM(ENTRADAS) AS ENTRADAS, ' +
    '         SUM(SAIDAS) AS SAIDAS, ' +
    '         SUM(ESTOQUE_ATUAL) AS ESTOQUE_ATUAL, ' +
    '         COUNT(*) AS QTD_FILIAIS ' +
    '  FROM C000100 ' +
    '  GROUP BY CODPRODUTO ' +
    ') E ON E.CODPRODUTO = P.CODIGO ' +
    'LEFT JOIN ( ' +
    '  SELECT CODPRODUTO, ' +
    '         SUM(CASE WHEN (SITUACAO IS NULL OR SITUACAO = 1) THEN COALESCE(MOVIMENTO_ESTOQUE, 0) ELSE 0 END) AS KARDEX_SALDO, ' +
    '         MAX(DATA) AS ULTIMO_MOVIMENTO ' +
    '  FROM C000032 ' +
    '  GROUP BY CODPRODUTO ' +
    ') K ON K.CODPRODUTO = P.CODIGO ' +
    'LEFT JOIN C000009 F ON F.CODIGO = P.CODFORNECEDOR ' +
    'ORDER BY P.CODIGO';

var
  GWaitCursor: TFDGUIxWaitCursor = nil;

function PrimeiroArquivoExistente(const ALista: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(ALista) to High(ALista) do
    if FileExists(ALista[I]) then
    begin
      Result := ALista[I];
      Exit;
    end;
end;

{ TDadosFirebird }

function LocalizarClienteFB(const AConfig: TConfigBanco): string;
var
  AppDir: string;
begin
  if Trim(AConfig.ClienteFB) <> '' then
  begin
    Result := Trim(AConfig.ClienteFB);
    Exit;
  end;

  AppDir := ExtractFilePath(ParamStr(0));
{$IFDEF WIN64}
  Result := PrimeiroArquivoExistente([
    IncludeTrailingPathDelimiter(AppDir) + 'fbclient.dll',
    'C:\Athenas\server\bkp\modulo\fbclient.dll',
    'C:\Program Files\Firebird\Firebird_2_5\bin\fbclient.dll',
    'C:\Program Files\Firebird\Firebird_3_0\bin\fbclient.dll',
    'C:\Windows\System32\fbclient.dll'
  ]);
{$ELSE}
  Result := PrimeiroArquivoExistente([
    IncludeTrailingPathDelimiter(AppDir) + 'fbclient.dll',
    'C:\Athenas\server\fbclient.dll',
    'C:\Program Files (x86)\Firebird\Firebird_2_5\bin\fbclient.dll',
    'C:\Program Files (x86)\Firebird\Firebird_3_0\bin\fbclient.dll',
    'C:\Windows\SysWOW64\fbclient.dll'
  ]);
{$ENDIF}
end;

function TDadosFirebird.ClienteFBResolvido(const AConfig: TConfigBanco): string;
begin
  Result := LocalizarClienteFB(AConfig);
  if Result = '' then
    Result := 'fbclient.dll (busca padrão do Windows/PATH)';
end;

procedure ConectarFirebird(const AConfig: TConfigBanco; AConexao: TFDConnection);
var
  Link: TFDPhysFBDriverLink;
  Cliente: string;
begin
  Cliente := LocalizarClienteFB(AConfig);
  if GWaitCursor = nil then
    GWaitCursor := TFDGUIxWaitCursor.Create(nil);

  Link := TFDPhysFBDriverLink.Create(AConexao);
  if Cliente <> '' then
    Link.VendorLib := Cliente;

  AConexao.LoginPrompt := False;
  AConexao.Params.Clear;
  AConexao.Params.Add('Protocol=TCPIP');
  AConexao.Params.Add('Server=' + AConfig.Servidor);
  AConexao.Params.Add('Port=' + IntToStr(AConfig.Porta));
  AConexao.Params.Add('Database=' + AConfig.Caminho);
  AConexao.Params.Add('User_Name=' + AConfig.Usuario);
  AConexao.Params.Add('Password=' + AConfig.Senha);
  AConexao.Params.Add('CharacterSet=WIN1252');
  AConexao.DriverName := 'FB';
  AConexao.Connected := True;
end;

function TDadosFirebird.TestarConexao(const AConfig: TConfigBanco; out AVersao: string): Boolean;
var
  Conexao: TFDConnection;
  Query: TFDQuery;
begin
  Result := False;
  AVersao := '';
  Conexao := TFDConnection.Create(nil);
  Query := nil;
  try
    ConectarFirebird(AConfig, Conexao);
    Query := TFDQuery.Create(nil);
    Query.Connection := Conexao;
    Query.SQL.Text :=
      'SELECT RDB$GET_CONTEXT(''SYSTEM'', ''ENGINE_VERSION'') AS VERSAO FROM RDB$DATABASE';
    Query.Open;
    if not Query.IsEmpty then
      AVersao := Trim(Query.Fields[0].AsString);
    Result := True;
  finally
    Query.Free;
    Conexao.Free;
  end;
end;

function TDadosFirebird.CarregarProdutos(const AConfig: TConfigBanco): TObjectList<TProdutoEstoque>;
var
  Conexao: TFDConnection;
  Query: TFDQuery;
  Lista: TObjectList<TProdutoEstoque>;
  P: TProdutoEstoque;
begin
  Result := nil;
  Lista := nil;
  Conexao := TFDConnection.Create(nil);
  Query := nil;
  try
    ConectarFirebird(AConfig, Conexao);
    Lista := TObjectList<TProdutoEstoque>.Create(True);
    Query := TFDQuery.Create(nil);
    Query.Connection := Conexao;
    Query.SQL.Text := SQL_PRODUTOS;
    Query.Open;

    while not Query.Eof do
    begin
      P := TProdutoEstoque.Create;
      try
        P.Codigo := Trim(Query.FieldByName('CODIGO').AsString);
        P.CodigoInt := StrToIntDef(P.Codigo, 0);
        P.CodigoMacro := CodigoMacroDe(P.Codigo);
        P.Nome := Trim(Query.FieldByName('PRODUTO').AsString);
        P.Unidade := NormalizarUnidade(Query.FieldByName('UNIDADE').AsString);
        P.Fornecedor := Trim(Query.FieldByName('FORNECEDOR').AsString);

        P.PrecoCusto := Query.FieldByName('PRECO_CUSTO').AsFloat;
        P.PrecoVenda := Query.FieldByName('PRECO_VENDA').AsFloat;
        if P.PrecoVenda > 0 then
        begin
          P.PrecoEfetivo := P.PrecoVenda;
          P.PrecoFallback := False;
        end
        else if P.PrecoCusto > 0 then
        begin
          P.PrecoEfetivo := P.PrecoCusto;
          P.PrecoFallback := True;
        end
        else
        begin
          P.PrecoEfetivo := 0;
          P.PrecoFallback := False;
        end;

        // C000100 agregado (fonte da verdade do estoque atual)
        P.EstoqueContabilInicial := Query.FieldByName('ESTOQUE_INICIAL_TOTAL').AsFloat;
        P.Entradas := Query.FieldByName('ENTRADAS_TOTAL').AsFloat;
        P.Saidas := Query.FieldByName('SAIDAS_TOTAL').AsFloat;
        P.EstoqueInicial := Query.FieldByName('ESTOQUE_ATUAL_TOTAL').AsFloat;
        P.QtdFiliais := Query.FieldByName('QTD_FILIAIS').AsInteger;

        // C000032 agregado (kardex informativo)
        P.KardexSaldo := Query.FieldByName('KARDEX_SALDO').AsFloat;
        if Query.FieldByName('ULTIMO_MOVIMENTO').IsNull then
          P.UltimoMovimento := 0
        else
          P.UltimoMovimento := Query.FieldByName('ULTIMO_MOVIMENTO').AsDateTime;

        P.ResetarSimulacao;
        P.Incluido := P.PodeIncluir;
        Lista.Add(P);
      except
        P.Free;
        raise;
      end;
      Query.Next;
    end;

    Result := Lista;
    Lista := nil;
  finally
    Query.Free;
    Lista.Free;
    Conexao.Free;
  end;
end;

initialization
  GWaitCursor := nil;

finalization
  GWaitCursor.Free;

end.
