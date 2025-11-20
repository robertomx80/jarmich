program Jarmich;

uses
  Vcl.Forms,
  Umain in 'Umain.pas' {Fmain},
  UTnsNames in '..\..\..\..\Documents\Componentes\TnsNames\UTnsNames.pas',
  UHiloAcumulados in 'UHiloAcumulados.pas',
  UHiloSincro in 'UHiloSincro.pas',
  UHiloDistribucion in 'UHiloDistribucion.pas',
  UHiloCamara in 'UHiloCamara.pas',
  UHiloCierrePeriodo in 'UHiloCierrePeriodo.pas',
  UHiloSincroEgresos in 'UHiloSincroEgresos.pas',
  UTHRanking in 'UTHRanking.pas',
  UTHRankingHoy in 'UTHRankingHoy.pas',
  UAutoActualizar in '..\..\..\..\Documents\Componentes\AutoActualizar\UAutoActualizar.pas',
  UHiloSincroAcumVentas in 'UHiloSincroAcumVentas.pas',
  UTHAgente in 'UTHAgente.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFmain, Fmain);
  Application.Run;
end.
