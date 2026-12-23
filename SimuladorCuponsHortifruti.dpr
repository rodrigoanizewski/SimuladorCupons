program SimuladorCuponsHortifruti;

uses
  Vcl.Forms,
  uFormPrincipal in 'uFormPrincipal.pas' {frmPrincipal},
  uModelos in 'uModelos.pas',
  uConfig in 'uConfig.pas',
  uBancoDados in 'uBancoDados.pas',
  uSimulador in 'uSimulador.pas',
  uMacro in 'uMacro.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TfrmPrincipal, frmPrincipal);
  Application.Run;
end.
