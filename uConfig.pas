unit uConfig;

interface

uses
  System.SysUtils, System.IniFiles, uModelos;

function ConfigBancoPadrao: TConfigBanco;
function MacroLenta: TConfigMacro;
function MacroNormal: TConfigMacro;
function MacroRapida: TConfigMacro;
function MacroPresetPorIndice(AIndice: Integer): TConfigMacro;
function NomePerfilMacro(AIndice: Integer): string;
function CaminhoArquivoConfig: string;
function CarregarConfigBanco: TConfigBanco;
procedure SalvarConfigBanco(const AConfig: TConfigBanco);
function CarregarConfigMacro(AIndicePerfil: Integer): TConfigMacro;
procedure SalvarConfigMacro(AIndicePerfil: Integer; const AConfig: TConfigMacro);
function CarregarIndicePerfilMacro: Integer;
procedure SalvarIndicePerfilMacro(AIndice: Integer);

implementation

function ConfigBancoPadrao: TConfigBanco;
begin
  Result.Caminho := 'C:\Athenas\server\bd\BASE.FDB';
  Result.Servidor := 'localhost';
  Result.Porta := 3050;
  Result.Usuario := 'SYSDBA';
  Result.Senha := 'masterkey';
  Result.ClienteFB := '';
end;

function MacroLenta: TConfigMacro;
begin
  Result.IntervaloTeclasMs := 100;
  Result.AposQuantidadeMs := 500;
  Result.AposAsteriscoMs := 500;
  Result.AposCodigoMs := 500;
  Result.AposEnterItemMs := 1200;
  Result.AposF7Ms := 2000;
  Result.EntreSetasMs := 500;
  Result.AposSelecaoPagMs := 800;
  Result.EntreEntersMs := 600;
  Result.AntesEscMs := 3000;
  Result.EntreEscsMs := 800;
  Result.EntreCuponsMs := 3000;
  Result.ContagemInicialSeg := 3;
end;

function MacroNormal: TConfigMacro;
begin
  Result.IntervaloTeclasMs := 50;
  Result.AposQuantidadeMs := 300;
  Result.AposAsteriscoMs := 300;
  Result.AposCodigoMs := 300;
  Result.AposEnterItemMs := 800;
  Result.AposF7Ms := 1000;
  Result.EntreSetasMs := 300;
  Result.AposSelecaoPagMs := 500;
  Result.EntreEntersMs := 400;
  Result.AntesEscMs := 1200;
  Result.EntreEscsMs := 500;
  Result.EntreCuponsMs := 2000;
  Result.ContagemInicialSeg := 3;
end;

function MacroRapida: TConfigMacro;
begin
  Result.IntervaloTeclasMs := 20;
  Result.AposQuantidadeMs := 80;
  Result.AposAsteriscoMs := 80;
  Result.AposCodigoMs := 80;
  Result.AposEnterItemMs := 180;
  Result.AposF7Ms := 300;
  Result.EntreSetasMs := 100;
  Result.AposSelecaoPagMs := 150;
  Result.EntreEntersMs := 130;
  Result.AntesEscMs := 800;
  Result.EntreEscsMs := 100;
  Result.EntreCuponsMs := 400;
  Result.ContagemInicialSeg := 3;
end;

function MacroPresetPorIndice(AIndice: Integer): TConfigMacro;
begin
  case AIndice of
    0: Result := MacroLenta;
    2: Result := MacroRapida;
  else
    Result := MacroNormal;
  end;
end;

function NomePerfilMacro(AIndice: Integer): string;
begin
  case AIndice of
    0: Result := 'Lenta';
    2: Result := 'Rápida';
  else
    Result := 'Normal';
  end;
end;

function SecaoPerfilMacro(AIndice: Integer): string;
begin
  case AIndice of
    0: Result := 'MacroLenta';
    2: Result := 'MacroRapida';
  else
    Result := 'MacroNormal';
  end;
end;

function CaminhoArquivoConfig: string;
var
  Base: string;
begin
  Base := GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then
    Base := ExtractFilePath(ParamStr(0))
  else
    Base := IncludeTrailingPathDelimiter(Base) + 'SimuladorCuponsHortifruti';
  if not DirectoryExists(Base) then
    ForceDirectories(Base);
  Result := IncludeTrailingPathDelimiter(Base) + 'config.ini';
end;

function LerInteiroNaoNegativo(AIni: TIniFile; const ASecao, AChave: string;
  AValorPadrao, AMaximo: Integer): Integer;
begin
  Result := AIni.ReadInteger(ASecao, AChave, AValorPadrao);
  if (Result < 0) or ((AMaximo > 0) and (Result > AMaximo)) then
    Result := AValorPadrao;
end;

function CarregarConfigBanco: TConfigBanco;
var
  Ini: TIniFile;
  Caminho: string;
begin
  Result := ConfigBancoPadrao;
  Caminho := CaminhoArquivoConfig;
  if not FileExists(Caminho) then
    Exit;
  Ini := TIniFile.Create(Caminho);
  try
    Result.Caminho := Ini.ReadString('Banco', 'Caminho', Result.Caminho);
    Result.Servidor := Ini.ReadString('Banco', 'Servidor', Result.Servidor);
    Result.Porta := LerInteiroNaoNegativo(Ini, 'Banco', 'Porta', Result.Porta, 65535);
    if Result.Porta < 1 then
      Result.Porta := ConfigBancoPadrao.Porta;
    Result.Usuario := Ini.ReadString('Banco', 'Usuario', Result.Usuario);
    Result.Senha := Ini.ReadString('Banco', 'Senha', Result.Senha);
    Result.ClienteFB := Ini.ReadString('Banco', 'ClienteFB', Result.ClienteFB);
    if Trim(Result.Caminho) = '' then
      Result.Caminho := ConfigBancoPadrao.Caminho;
    if Trim(Result.Servidor) = '' then
      Result.Servidor := ConfigBancoPadrao.Servidor;
    if Trim(Result.Usuario) = '' then
      Result.Usuario := ConfigBancoPadrao.Usuario;
  finally
    Ini.Free;
  end;
end;

procedure SalvarConfigBanco(const AConfig: TConfigBanco);
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(CaminhoArquivoConfig);
  try
    Ini.WriteString('Banco', 'Caminho', AConfig.Caminho);
    Ini.WriteString('Banco', 'Servidor', AConfig.Servidor);
    Ini.WriteInteger('Banco', 'Porta', AConfig.Porta);
    Ini.WriteString('Banco', 'Usuario', AConfig.Usuario);
    Ini.WriteString('Banco', 'Senha', AConfig.Senha);
    Ini.WriteString('Banco', 'ClienteFB', AConfig.ClienteFB);
  finally
    Ini.Free;
  end;
end;

function CarregarConfigMacro(AIndicePerfil: Integer): TConfigMacro;
var
  Ini: TIniFile;
  Secao: string;
  Caminho: string;
begin
  Result := MacroPresetPorIndice(AIndicePerfil);
  Caminho := CaminhoArquivoConfig;
  if not FileExists(Caminho) then
    Exit;
  Ini := TIniFile.Create(Caminho);
  try
    Secao := SecaoPerfilMacro(AIndicePerfil);
    Result.IntervaloTeclasMs := LerInteiroNaoNegativo(Ini, Secao, 'IntervaloTeclasMs', Result.IntervaloTeclasMs, 600000);
    Result.AposQuantidadeMs := LerInteiroNaoNegativo(Ini, Secao, 'AposQuantidadeMs', Result.AposQuantidadeMs, 600000);
    Result.AposAsteriscoMs := LerInteiroNaoNegativo(Ini, Secao, 'AposAsteriscoMs', Result.AposAsteriscoMs, 600000);
    Result.AposCodigoMs := LerInteiroNaoNegativo(Ini, Secao, 'AposCodigoMs', Result.AposCodigoMs, 600000);
    Result.AposEnterItemMs := LerInteiroNaoNegativo(Ini, Secao, 'AposEnterItemMs', Result.AposEnterItemMs, 600000);
    Result.AposF7Ms := LerInteiroNaoNegativo(Ini, Secao, 'AposF7Ms', Result.AposF7Ms, 600000);
    Result.EntreSetasMs := LerInteiroNaoNegativo(Ini, Secao, 'EntreSetasMs', Result.EntreSetasMs, 600000);
    Result.AposSelecaoPagMs := LerInteiroNaoNegativo(Ini, Secao, 'AposSelecaoPagMs', Result.AposSelecaoPagMs, 600000);
    Result.EntreEntersMs := LerInteiroNaoNegativo(Ini, Secao, 'EntreEntersMs', Result.EntreEntersMs, 600000);
    Result.AntesEscMs := LerInteiroNaoNegativo(Ini, Secao, 'AntesEscMs', Result.AntesEscMs, 600000);
    Result.EntreEscsMs := LerInteiroNaoNegativo(Ini, Secao, 'EntreEscsMs', Result.EntreEscsMs, 600000);
    Result.EntreCuponsMs := LerInteiroNaoNegativo(Ini, Secao, 'EntreCuponsMs', Result.EntreCuponsMs, 600000);
    Result.ContagemInicialSeg := LerInteiroNaoNegativo(Ini, Secao, 'ContagemInicialSeg', Result.ContagemInicialSeg, 60);
  finally
    Ini.Free;
  end;
end;

procedure SalvarConfigMacro(AIndicePerfil: Integer; const AConfig: TConfigMacro);
var
  Ini: TIniFile;
  Secao: string;
begin
  Ini := TIniFile.Create(CaminhoArquivoConfig);
  try
    Secao := SecaoPerfilMacro(AIndicePerfil);
    Ini.WriteInteger(Secao, 'IntervaloTeclasMs', AConfig.IntervaloTeclasMs);
    Ini.WriteInteger(Secao, 'AposQuantidadeMs', AConfig.AposQuantidadeMs);
    Ini.WriteInteger(Secao, 'AposAsteriscoMs', AConfig.AposAsteriscoMs);
    Ini.WriteInteger(Secao, 'AposCodigoMs', AConfig.AposCodigoMs);
    Ini.WriteInteger(Secao, 'AposEnterItemMs', AConfig.AposEnterItemMs);
    Ini.WriteInteger(Secao, 'AposF7Ms', AConfig.AposF7Ms);
    Ini.WriteInteger(Secao, 'EntreSetasMs', AConfig.EntreSetasMs);
    Ini.WriteInteger(Secao, 'AposSelecaoPagMs', AConfig.AposSelecaoPagMs);
    Ini.WriteInteger(Secao, 'EntreEntersMs', AConfig.EntreEntersMs);
    Ini.WriteInteger(Secao, 'AntesEscMs', AConfig.AntesEscMs);
    Ini.WriteInteger(Secao, 'EntreEscsMs', AConfig.EntreEscsMs);
    Ini.WriteInteger(Secao, 'EntreCuponsMs', AConfig.EntreCuponsMs);
    Ini.WriteInteger(Secao, 'ContagemInicialSeg', AConfig.ContagemInicialSeg);
  finally
    Ini.Free;
  end;
end;

function CarregarIndicePerfilMacro: Integer;
var
  Ini: TIniFile;
  Caminho: string;
begin
  Result := 1; // Normal
  Caminho := CaminhoArquivoConfig;
  if not FileExists(Caminho) then
    Exit;
  Ini := TIniFile.Create(Caminho);
  try
    Result := Ini.ReadInteger('Macro', 'PerfilSelecionado', Result);
    if (Result < 0) or (Result > 2) then
      Result := 1;
  finally
    Ini.Free;
  end;
end;

procedure SalvarIndicePerfilMacro(AIndice: Integer);
var
  Ini: TIniFile;
begin
  if (AIndice < 0) or (AIndice > 2) then
    AIndice := 1;
  Ini := TIniFile.Create(CaminhoArquivoConfig);
  try
    Ini.WriteInteger('Macro', 'PerfilSelecionado', AIndice);
  finally
    Ini.Free;
  end;
end;

end.
