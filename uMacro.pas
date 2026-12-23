unit uMacro;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  Winapi.Windows, uModelos;

type
  TMacroStatusEvent = procedure(const AStatus: string) of object;
  TMacroProgressoEvent = procedure(AProgresso: Integer) of object;
  TMacroFinalizarEvent = procedure(ASucesso: Boolean; const AMensagem: string) of object;

  TMacroThread = class(TThread)
  private
    FCupons: TObjectList<TCupom>;
    FDelay: TConfigMacro;
    FOnStatus: TMacroStatusEvent;
    FOnProgresso: TMacroProgressoEvent;
    FOnFinalizar: TMacroFinalizarEvent;
    FMensagemStatus: string;
    FProgressoAtual: Integer;
    FMensagemFinal: string;
    FErroMsg: string;
    FSucesso: Boolean;
    FCancelado: Boolean;
    FPausado: Boolean;
    procedure DoSyncStatus;
    procedure DoSyncProgresso;
    procedure DoSyncFinalizar;
    procedure SetStatus(const AStatus: string);
    procedure SetProgresso(AProgresso: Integer);
    function AguardarPausa: Boolean;
    function Esperar(AMilissegundos: Integer): Boolean;
    function EnviarCaractere(const C: Char): Boolean;
    function DigitarTexto(const ATexto: string): Boolean;
    function PressionarTecla(AVK: Word; ATeclaEstendida: Boolean): Boolean;
    function ExecutarItem(AItem: TItemCupom; ANumeroItem, ATotalItens: Integer): Boolean;
    function FinalizarCupom(const AForma: string; ANumeroCupom: Integer): Boolean;
    function ExecutarCupom(ACupom: TCupom; ANumero, ATotal: Integer): Boolean;
    function ExecutarTudo: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(ACupons: TObjectList<TCupom>; const ADelay: TConfigMacro;
      AOnStatus: TMacroStatusEvent; AOnProgresso: TMacroProgressoEvent;
      AOnFinalizar: TMacroFinalizarEvent); reintroduce;
    procedure Pausar;
    procedure Retomar;
    procedure Cancelar;
  end;

implementation

procedure EnviarTeclaVirtual(AVK: Byte; ATeclaEstendida: Boolean);
var
  Scan: Byte;
  FlagsDown, FlagsUp: DWORD;
begin
  Scan := Byte(MapVirtualKey(AVK, 0));
  FlagsDown := 0;
  FlagsUp := KEYEVENTF_KEYUP;
  if ATeclaEstendida then
  begin
    FlagsDown := FlagsDown or KEYEVENTF_EXTENDEDKEY;
    FlagsUp := FlagsUp or KEYEVENTF_EXTENDEDKEY;
  end;
  keybd_event(AVK, Scan, FlagsDown, 0);
  keybd_event(AVK, Scan, FlagsUp, 0);
end;

{ TMacroThread }

constructor TMacroThread.Create(ACupons: TObjectList<TCupom>;
  const ADelay: TConfigMacro; AOnStatus: TMacroStatusEvent;
  AOnProgresso: TMacroProgressoEvent; AOnFinalizar: TMacroFinalizarEvent);
begin
  inherited Create(True); // inicia suspensa; chamar Start na thread principal
  FreeOnTerminate := True;
  FCupons := ACupons;
  FDelay := ADelay;
  FOnStatus := AOnStatus;
  FOnProgresso := AOnProgresso;
  FOnFinalizar := AOnFinalizar;
  FCancelado := False;
  FPausado := False;
  FSucesso := False;
  FMensagemFinal := '';
  FErroMsg := '';
  FProgressoAtual := 0;
end;

procedure TMacroThread.Pausar;
begin
  FPausado := True;
end;

procedure TMacroThread.Retomar;
begin
  FPausado := False;
end;

procedure TMacroThread.Cancelar;
begin
  FCancelado := True;
  FPausado := False;
end;

procedure TMacroThread.DoSyncStatus;
begin
  if Assigned(FOnStatus) then
    FOnStatus(FMensagemStatus);
end;

procedure TMacroThread.DoSyncProgresso;
begin
  if Assigned(FOnProgresso) then
    FOnProgresso(FProgressoAtual);
end;

procedure TMacroThread.DoSyncFinalizar;
begin
  if Assigned(FOnFinalizar) then
    FOnFinalizar(FSucesso, FMensagemFinal);
end;

procedure TMacroThread.SetStatus(const AStatus: string);
begin
  FMensagemStatus := AStatus;
  Synchronize(DoSyncStatus);
end;

procedure TMacroThread.SetProgresso(AProgresso: Integer);
begin
  if AProgresso < 0 then
    AProgresso := 0
  else if AProgresso > 100 then
    AProgresso := 100;
  FProgressoAtual := AProgresso;
  Synchronize(DoSyncProgresso);
end;

function TMacroThread.AguardarPausa: Boolean;
var
  Contagem: Integer;
begin
  if FCancelado then
    Exit(False);
  if FPausado then
  begin
    while FPausado and (not FCancelado) do
      Sleep(30);
    if FCancelado then
      Exit(False);
    // Dá tempo para o usuário voltar o foco para a janela do PDV
    SetStatus('Retomando em 2 segundos... Posicione o cursor no PDV agora!');
    Contagem := 2000;
    while Contagem > 0 do
    begin
      if FCancelado then
        Exit(False);
      if FPausado then
      begin
        while FPausado and (not FCancelado) do
          Sleep(30);
        if FCancelado then
          Exit(False);
      end;
      Sleep(20);
      Dec(Contagem, 20);
    end;
  end;
  Result := not FCancelado;
end;

function TMacroThread.Esperar(AMilissegundos: Integer): Boolean;
var
  Restante, Passo: Integer;
begin
  Restante := AMilissegundos;
  if Restante < 0 then
    Restante := 0;

  while Restante > 0 do
  begin
    if not AguardarPausa then
      Exit(False);
    Passo := Restante;
    if Passo > 10 then
      Passo := 10;
    Sleep(Passo);
    Dec(Restante, Passo);
  end;

  Result := AguardarPausa;
end;

function TMacroThread.EnviarCaractere(const C: Char): Boolean;
var
  R: SHORT;
  VK: Byte;
  TeclaShift, TeclaCtrl, TeclaAlt: Boolean;

  procedure PressionarModificador(AVKMod: Byte; ABaixar: Boolean);
  var
    Flags: DWORD;
  begin
    Flags := 0;
    if not ABaixar then
      Flags := KEYEVENTF_KEYUP;
    keybd_event(AVKMod, Byte(MapVirtualKey(AVKMod, 0)), Flags, 0);
  end;

begin
  Result := False;
  R := VkKeyScanEx(C, GetKeyboardLayout(0));
  if R = -1 then
  begin
    FErroMsg := 'Caractere não suportado pelo teclado: ' + C;
    Exit;
  end;

  VK := Byte(R and $FF);
  TeclaShift := (R and $100) <> 0;
  TeclaCtrl := (R and $200) <> 0;
  TeclaAlt := (R and $400) <> 0;

  if TeclaShift then
    PressionarModificador(VK_SHIFT, True);
  if TeclaCtrl then
    PressionarModificador(VK_CONTROL, True);
  if TeclaAlt then
    PressionarModificador(VK_MENU, True);

  keybd_event(VK, Byte(MapVirtualKey(VK, 0)), 0, 0);
  keybd_event(VK, Byte(MapVirtualKey(VK, 0)), KEYEVENTF_KEYUP, 0);

  if TeclaAlt then
    PressionarModificador(VK_MENU, False);
  if TeclaCtrl then
    PressionarModificador(VK_CONTROL, False);
  if TeclaShift then
    PressionarModificador(VK_SHIFT, False);

  Result := True;
end;

function TMacroThread.DigitarTexto(const ATexto: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(ATexto) do
  begin
    if not Esperar(0) then
      Exit(False);
    if not EnviarCaractere(ATexto[I]) then
      Exit(False);
    if not Esperar(FDelay.IntervaloTeclasMs) then
      Exit(False);
  end;
  Result := True;
end;

function TMacroThread.PressionarTecla(AVK: Word; ATeclaEstendida: Boolean): Boolean;
begin
  if not Esperar(0) then
    Exit(False);
  EnviarTeclaVirtual(Byte(AVK), ATeclaEstendida);
  Result := True;
end;

function TMacroThread.ExecutarItem(AItem: TItemCupom; ANumeroItem,
  ATotalItens: Integer): Boolean;
var
  QtdTxt, CodTxt: string;
begin
  Result := False;
  if FCancelado then
    Exit;

  SetStatus(Format('Item %d/%d: %s', [ANumeroItem, ATotalItens, AItem.Nome]));

  // 1) Quantidade
  QtdTxt := AItem.QuantidadeTexto;
  SetStatus('Digitando quantidade: ' + QtdTxt);
  if not DigitarTexto(QtdTxt) then
    Exit;
  if not Esperar(FDelay.AposQuantidadeMs) then
    Exit;

  // 2) Asterisco
  SetStatus('Pressionando *');
  if not Esperar(0) then
    Exit;
  if not EnviarCaractere('*') then
    Exit;
  if not Esperar(FDelay.AposAsteriscoMs) then
    Exit;

  // 3) Código do produto
  CodTxt := AItem.CodigoMacro;
  SetStatus('Digitando código: ' + CodTxt);
  if not DigitarTexto(CodTxt) then
    Exit;
  if not Esperar(FDelay.AposCodigoMs) then
    Exit;

  // 4) Enter para confirmar o item
  SetStatus('Confirmando item (Enter)');
  if not PressionarTecla(VK_RETURN, False) then
    Exit;
  if not Esperar(FDelay.AposEnterItemMs) then
    Exit;

  Result := True;
end;

function TMacroThread.FinalizarCupom(const AForma: string;
  ANumeroCupom: Integer): Boolean;
var
  Setas, K: Integer;
begin
  Result := False;
  if FCancelado then
    Exit;

  // 1) F7 para finalizar
  SetStatus(Format('Finalizando cupom %d (F7)', [ANumeroCupom]));
  if not PressionarTecla(VK_F7, False) then
    Exit;
  if not Esperar(FDelay.AposF7Ms) then
    Exit;

  // 2) Setas para baixo conforme a forma de pagamento
  if AForma = FORMA_CREDITO then
    Setas := 2
  else if AForma = FORMA_DEBITO then
    Setas := 3
  else if AForma = FORMA_PIX then
    Setas := 5
  else
    Setas := 0;

  SetStatus('Selecionando pagamento: ' + AForma);
  for K := 1 to Setas do
  begin
    if not PressionarTecla(VK_DOWN, True) then
      Exit;
    if not Esperar(FDelay.EntreSetasMs) then
      Exit;
  end;
  if not Esperar(FDelay.AposSelecaoPagMs) then
    Exit;

  // 3) Enter 3 vezes para confirmar
  SetStatus('Confirmando pagamento (Enter 3x)');
  for K := 1 to 3 do
  begin
    if not PressionarTecla(VK_RETURN, False) then
      Exit;
    if not Esperar(FDelay.EntreEntersMs) then
      Exit;
  end;

  // Aguarda o cupom aparecer
  SetStatus('Aguardando cupom aparecer...');
  if not Esperar(FDelay.AntesEscMs) then
    Exit;

  // 4) ESC 2 vezes para sair
  SetStatus('Saindo (ESC 2x)');
  for K := 1 to 2 do
  begin
    if not PressionarTecla(VK_ESCAPE, False) then
      Exit;
    if not Esperar(FDelay.EntreEscsMs) then
      Exit;
  end;

  if not Esperar(FDelay.EntreCuponsMs) then
    Exit;

  Result := True;
end;

function TMacroThread.ExecutarCupom(ACupom: TCupom; ANumero,
  ATotal: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  if FCancelado then
    Exit;

  SetStatus(Format('CUPOM %d/%d', [ANumero, ATotal]));

  for I := 0 to ACupom.Itens.Count - 1 do
  begin
    if FCancelado then
      Exit;
    if not ExecutarItem(ACupom.Itens[I], I + 1, ACupom.Itens.Count) then
      Exit;
  end;

  if not FinalizarCupom(ACupom.FormaPagamento, ANumero) then
    Exit;

  SetStatus(Format('Cupom %d concluído - %s', [ANumero, FormatMoeda(ACupom.Total)]));
  Result := True;
end;

function TMacroThread.ExecutarTudo: Boolean;
var
  I, TotalCupons: Integer;
begin
  Result := False;
  if FCupons.Count = 0 then
  begin
    FErroMsg := 'Nenhum cupom para executar.';
    Exit;
  end;

  // Contagem regressiva para posicionar o cursor no PDV
  for I := FDelay.ContagemInicialSeg downto 1 do
  begin
    if FCancelado then
      Exit;
    SetStatus(Format('Iniciando em %d segundos... Posicione o cursor no PDV agora!', [I]));
    if not Esperar(1000) then
      Exit;
  end;
  if not Esperar(500) then
    Exit;

  TotalCupons := FCupons.Count;
  for I := 0 to TotalCupons - 1 do
  begin
    if FCancelado then
      Exit;
    if not ExecutarCupom(FCupons[I], I + 1, TotalCupons) then
      Exit;
    SetProgresso(Round(((I + 1) / TotalCupons) * 100));
  end;

  Result := True;
end;

procedure TMacroThread.Execute;
begin
  try
    try
      FSucesso := ExecutarTudo;
    except
      on E: Exception do
      begin
        FSucesso := False;
        FErroMsg := E.Message;
      end;
    end;

    if FCancelado then
    begin
      FSucesso := False;
      FMensagemFinal := 'Execução cancelada pelo usuário.';
    end
    else if FSucesso then
      FMensagemFinal := 'Todos os cupons foram executados com sucesso!'
    else if FErroMsg <> '' then
      FMensagemFinal := 'Erro: ' + FErroMsg
    else
      FMensagemFinal := 'Execução interrompida.';

    if FSucesso then
      SetProgresso(100);
  finally
    Synchronize(DoSyncFinalizar);
  end;
end;

end.
