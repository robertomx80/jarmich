program Jarmich;

uses
  Vcl.Forms,
  Umain in 'Umain.pas' {Fmain},
  UTnsNames in '..\..\..\..\Documents\Componentes\TnsNames\UTnsNames.pas',
  UHiloAcumulados in 'UHiloAcumulados.pas',
  UHiloSincro in 'UHiloSincro.pas',
  UHiloDistribucion in 'UHiloDistribucion.pas',
  UHiloCierre in '..\CUBO - 1.1.7.0 No se actualiza posiciones hoy\UHiloCierre.pas',
  UHiloCamara in 'UHiloCamara.pas',
  UHiloCierrePeriodo in 'UHiloCierrePeriodo.pas',
  UHiloSincroEgresos in 'UHiloSincroEgresos.pas',
  UTHRanking in 'UTHRanking.pas',
  UTHRankingHoy in 'UTHRankingHoy.pas',
  UAutoActualizar in '..\..\..\..\Documents\Componentes\AutoActualizar\UAutoActualizar.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TFmain, Fmain);
  Application.Run;
end.
