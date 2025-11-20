unit Umain;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls,
  Vcl.ExtCtrls, system.IOUtils, Data.DB, Data.SqlExpr, IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP, UTnsnames, Data.DBXFirebird,
  dateutils, UHiloAlertas, System.Generics.Collections, UhiloTickets,
  UhiloCierrePeriodo, UHiloSincro, UhiloSincroEgresos, UhiloDistribucion,
  UhiloCamara, UTHRankingHoy, UthCampania, UhiloAcumulados, UautoActualizar,
  shellapi, UHiloCierre, UTHRanking, Vcl.AppEvnts, UthPagos, curl.Lib, Curl.Interfaces,
  XMLDoc, XMLIntf, system.JSON, Vcl.Grids, Winapi.TlHelp32, UTSincroAbasto,
  UHiloSincroAcumVentas,UTHAgente, System.SyncObjs, IdHashMessageDigest;

const
  aplicacion = 'JARMICH';
  archivo_Error = 'CuboMError.log';
  archivo_conexiones = 'tnsnames.cfb';

type
  TEstadoJArmich = record
    url, port, folder: string;
  end;

  Tconfiguracion = record
    sitio: string;
    activar_Guardian: boolean;
    directorio, IntervaloHilos: string;
    maxHilos: string;
    EstadoJArmich: TestadoJArmich;
    notificarActividad: TdateTime;
    habilitado:boolean;
  end;

  TTarea = record
    clase: string;
    nombre: string;
    intervalo, timeout: integer;
    EnEjecucion: Boolean;
    ProximaEjecucion: TdateTime;
    ProximoTimeOut: TdateTime;
    vecesEspera: integer;
    activo: Boolean;
  end;

  THiloControl = record
    intervalo, hilosActivos: integer;
    maxHilos: integer;
  end;

  TFmain = class(TForm)
    PageControl1: TPageControl;
    TabSheet1: TTabSheet;
    memoPrincipal: TMemo;
    TIniciar: TTimer;
    SQLConnection1: TSQLConnection;
    IdHTTP1: TIdHTTP;
    THilos: TTimer;
    SQLConnection2: TSQLConnection;
    Talertas: TTabSheet;
    memAlertas: TMemo;
    TabSheet2: TTabSheet;
    mtickets: TMemo;
    TabSheet3: TTabSheet;
    memAcumulados: TMemo;
    Sincronizacion: TTabSheet;
    msincro: TMemo;
    lblsincro: TLabel;
    TabSheet4: TTabSheet;
    memoResurtido: TMemo;
    pgResurtido: TProgressBar;
    TabSheet5: TTabSheet;
    memoCierre: TMemo;
    TabSheet6: TTabSheet;
    memoConteo: TMemo;
    TabSheet7: TTabSheet;
    memoCampania: TMemo;
    TabSheet8: TTabSheet;
    memoPagos: TMemo;
    TabSheet9: TTabSheet;
    msincEgreso: TMemo;
    TabSheet10: TTabSheet;
    memoRanking: TMemo;
    TabSheet11: TTabSheet;
    memoRanking2: TMemo;
    tmrVersion: TTimer;
    TabSheet12: TTabSheet;
    memoControlHilos: TMemo;
    ApplicationEvents1: TApplicationEvents;
    TrayIcon1: TTrayIcon;
    timerCamara: TTimer;
    Panel1: TPanel;
    GroupBox1: TGroupBox;
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    lblActivos: TLabel;
    lblMax: TLabel;
    lblEspera: TLabel;
    strHilos: TStringGrid;
    Button1: TButton;
    TabSheet13: TTabSheet;
    memoABasto: TMemo;
    memoAux: TMemo;
    statusAbasto: TStatusBar;
    TabSheet14: TTabSheet;
    memoGancho: TMemo;
    TabSheet15: TTabSheet;
    memoAgente: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure TIniciarTimer(Sender: TObject);
    procedure THilosTimer(Sender: TObject);
    procedure TrayIcon1Click(Sender: TObject);
    procedure tmrVersionTimer(Sender: TObject);
    procedure ApplicationEvents1Minimize(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure TrayIcon1DblClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure timerCamaraTimer(Sender: TObject);
  private
    { Private declarations }
    configuracion: Tconfiguracion;
    tnsnames: TTnsNames;
    hiloalerta: THAlertas;
    hiloTickets: THTickets;
    hiloCierrePeriodo: TTHilocierrePeriodo;
    hiloEgresos: TTSincronizacionEgresos;
    hiloCampania: THCampania;
    hiloRankingHoy: THRankingHoy;
    hiloRanking: THRanking;
    hiloCamara: TCamaraConteo;
    hiloDistribucion: TTResurtido;
    hiloAcumulado: TTAcumulados;
    hiloSincro: TTSincronizacion;
    hiloSincroAcumEgr: TTSincronizacionAcumEgr;
    hiloCierres: TTProcesosCierre;
    hiloPagos: THPagos;
    hiloAbasto: TSincroAbasto;
    hiloAgente:THAgente;
    numHilos: integer;
    estadoAnteriorHabilitado: boolean;  // Para detectar cambios en habilitación

    procedure notificarActividadJ(estado, mensaje, version: string);
    function crearConexiones: Boolean;
    function getConfigNumber(master, registro: string; crear: boolean; default: integer; comentario: string): Integer;
    procedure tablaConfiguracion;
    procedure tablaAbasto;
    procedure monitorearHilos;
    procedure detenerTodosLosHilos;
    procedure reiniciarHilos;
    function sincronizarConteo(cadena: string): Boolean;
    function prepararSincroConteo: boolean;
  public
    { Public declarations }
    conteoDescuadre: integer;
    cadenaLargaAgente:String;
    procedure slog(proceso, evento: string);
    function configuracionJarmich(master, registro: string; crear: Boolean; valor, comentario: string): string;
    function buscarConfiguracion(master, registro: string; crear: Boolean; valor, comentario: string): string; overload;
    function setConfiguracionJarmich(master, registro: string; crear: Boolean; valor, comentario: string): string;
    function hiloTerminado(clase: string; siguienteEjecion: TdateTime; TimeOut: integer): boolean;
    procedure AddLogMain(titulo: string; error: string = '');
    procedure AddLogHilos(titulo: string; error: string = '');
    function actualizarConteo: boolean;
    function conteopordia(fecha, url, usuario, password, sitio, dominio: string; primercamara:boolean): boolean;
    function crearTablaCacheConteo: Boolean;
    function sincronizarKevento: boolean;
  end;

var
  Fmain: TFmain;

implementation

{$R *.dfm}
var
  control: ThiloControl;
  Hilos: TList<Ttarea>;
  LogCS: TCriticalSection;  // Critical Section para proteger escritura de logs

procedure GetBuildInfo(var V1, V2, V3, V4: word);
var
  VerInfoSize, VerValueSize, Dummy: DWORD;
  VerInfo: Pointer;
  VerValue: PVSFixedFileInfo;
begin
  VerInfoSize := GetFileVersionInfoSize(PChar(ParamStr(0)), Dummy);
  if VerInfoSize > 0 then
  begin
    GetMem(VerInfo, VerInfoSize);
    try
      if GetFileVersionInfo(PChar(ParamStr(0)), 0, VerInfoSize, VerInfo) then
      begin
        VerQueryValue(VerInfo, '\', Pointer(VerValue), VerValueSize);

        with VerValue^ do
        begin
          V1 := dwFileVersionMS shr 16;
          V2 := dwFileVersionMS and $FFFF;
          V3 := dwFileVersionLS shr 16;
          V4 := dwFileVersionLS and $FFFF;
        end;
      end;
    finally
      FreeMem(VerInfo, VerInfoSize);
    end;
  end;
end;

function GetBuildInfoAsString: string;
var
  V1, V2, V3, V4: word;
begin
  GetBuildInfo(V1, V2, V3, V4);
  Result := IntToStr(V1) + '.' + IntToStr(V2) + '.' + IntToStr(V3) + '.' + IntToStr(V4);
end;

procedure LogControl(const s: string);
var
  directorio, archivo: string;
  linea: string;
begin
  // PROTECCION THREAD-SAFE: Critical Section para evitar escritura concurrente al archivo
  if Assigned(LogCS) then
    LogCS.Enter;
  try
    try
      // 1) Construimos siempre con string y usamos IncludeTrailingPathDelimiter
      directorio := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) + 'LOGS\JARMICH';

      // 2) Creamos recursivamente si hace falta
      if not TDirectory.Exists(directorio) then
        TDirectory.CreateDirectory(directorio);

      // 3) Nombre de fichero con formato ddmmyyyy (4 dígitos de año)
      archivo := IncludeTrailingPathDelimiter(directorio) + 'jarmich20_' + FormatDateTime('ddmmyyyy', Now) + '.txt';

      // 4) Preparamos la línea a añadir
      linea := FormatDateTime('dd/MM/yyyy hh:nn:ss', Now) + #9 + s + sLineBreak;

      // 5) Usamos AppendAllText para simplificar
      TFile.AppendAllText(archivo, linea, TEncoding.UTF8);

    except
      on E: Exception do
        // Mostrar error solo si estamos en el thread principal
        if GetCurrentThreadId = MainThreadID then
          Application.MessageBox(PChar('Ocurrió un error al guardar en el archivo de Log. (MAIN - LOG CONTROL)' + sLineBreak + 'Mensaje del sistema:' + sLineBreak + E.Message), 'Jarmich', MB_OK or MB_ICONERROR);
    end;
  finally
    if Assigned(LogCS) then
      LogCS.Leave;
  end;
end;

function ExecuteProcess(const FileName, Params: string; Folder: string; WaitUntilTerminated, WaitUntilIdle, RunMinimized: boolean; var ErrorCode: integer): boolean;
var
  CmdLine: string;
  WorkingDirP: PChar;
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
begin
  Result := true;
  CmdLine := '"' + FileName + '" ' + Params;
  if Folder = '' then
    Folder := ExcludeTrailingPathDelimiter(ExtractFilePath(FileName));
  ZeroMemory(@StartupInfo, SizeOf(StartupInfo));
  StartupInfo.cb := SizeOf(StartupInfo);
  if RunMinimized then
  begin
    StartupInfo.dwFlags := STARTF_USESHOWWINDOW;
    StartupInfo.wShowWindow := SW_SHOWMINIMIZED;
  end;
  if Folder <> '' then
    WorkingDirP := PChar(Folder)
  else
    WorkingDirP := nil;
  if not CreateProcess(nil, PChar(CmdLine), nil, nil, false, 0, nil, WorkingDirP, StartupInfo, ProcessInfo) then
  begin
    Result := false;
    ErrorCode := GetLastError;
    exit;
  end;
  with ProcessInfo do
  begin
    CloseHandle(hThread);
    if WaitUntilIdle then
      WaitForInputIdle(hProcess, INFINITE);
    if WaitUntilTerminated then
      repeat
        Application.ProcessMessages;
      until MsgWaitForMultipleObjects(1, hProcess, false, INFINITE, QS_ALLINPUT) <> WAIT_OBJECT_0 + 1;
    CloseHandle(hProcess);
  end;
end;

function processExists(exeFileName: string): Boolean;
var
  ContinueLoop: BOOL;
  FSnapshotHandle: THandle;
  FProcessEntry32: TProcessEntry32;
begin

  FSnapshotHandle := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  FProcessEntry32.dwSize := SizeOf(FProcessEntry32);
  ContinueLoop := Process32First(FSnapshotHandle, FProcessEntry32);
  Result := False;

  while Integer(ContinueLoop) <> 0 do
  begin
    if ((UpperCase(ExtractFileName(FProcessEntry32.szExeFile)) = UpperCase(exeFileName)) or (UpperCase(FProcessEntry32.szExeFile) = UpperCase(exeFileName))) then
    begin
      Result := True;
    end;
    ContinueLoop := Process32Next(FSnapshotHandle, FProcessEntry32);
  end;
  CloseHandle(FSnapshotHandle);

end;

function KillTask(ExeFileName: string): Integer;
const
  PROCESS_TERMINATE = $0001;
var
  ContinueLoop: BOOL;
  FSnapshotHandle: THandle;
  FProcessEntry32: TProcessEntry32;
begin
  Result := 0;
  FSnapshotHandle := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  FProcessEntry32.dwSize := SizeOf(FProcessEntry32);
  ContinueLoop := Process32First(FSnapshotHandle, FProcessEntry32);

  while Integer(ContinueLoop) <> 0 do
  begin
    if ((UpperCase(ExtractFileName(FProcessEntry32.szExeFile)) = UpperCase(ExeFileName)) or (UpperCase(FProcessEntry32.szExeFile) = UpperCase(ExeFileName))) then
      Result := Integer(TerminateProcess(OpenProcess(PROCESS_TERMINATE, BOOL(0), FProcessEntry32.th32ProcessID), 0));
    ContinueLoop := Process32Next(FSnapshotHandle, FProcessEntry32);
  end;
  CloseHandle(FSnapshotHandle);
end;

procedure descargarGuardian;
var
  s: TStream;
  httpget: TIdHTTP;
  ruta: string;
  rutaBD: string;
  FileName, Parameters, WorkingFolder: string;
  Error: integer;
  q: TsqlQuery;
  base: TsqlConnection;
  filevar: Text;
  modo: Word;
  stl: TstringList;
  cadena: string;
  encontrado: Boolean;
begin
  s := nil;
  httpget := nil;

  if fmain.configuracion.activar_Guardian then
  begin

    fmain.AddLogMain('Descargfar guardian');
    if processExists('Jguardian.exe') then
      KillTask('Jguardian.exe');

    fmain.AddLogMain('Tarea terminada');

    ruta := ExtractFilePath(application.ExeName) + 'Jguardian.exe';

    try
      s := TFileStream.Create(ruta, fmCreate);
      httpget := TIdHTTP.Create(nil);

      try
        fmain.AddLogMain('Descargando');
        httpget.Get('http://servicios.ramomichelle.com/files/Jguardian.exe', s);
        fmain.AddLogMain('Descargado');

        Parameters := '';
        WorkingFolder := '';

        ExecuteProcess(ruta, Parameters, WorkingFolder, false, false, false, Error);
        fmain.AddLogMain('Guardian Iniciado');
      except
        on e: exception do
        begin
          fmain.AddLogMain('Ocurrio un error al descargar e iniciar el Guardian' + #13 + #13 + 'Mensake del Sistema: ' + e.Message);
        end;
      end;

    finally
      if Assigned(s) then
        FreeAndNil(s);
      if Assigned(httpget) then
        FreeAndNil(httpget);

    end;
  end;

  ruta := ExtractFilePath(application.ExeName) + 'libcurl.dll';

  if not fileExists(ruta) then
  begin
    try
      s := TFileStream.Create(ruta, fmCreate);
      httpget := TIdHTTP.Create(nil);

      try

        httpget.Get('http://servicios.ramomichelle.com/files/libcurl.dll', s);

        Parameters := '';
        WorkingFolder := '';

      except
        on e: exception do
        begin
          fmain.AddLogMain('Ocurrio un error al descargar libcurl' + #13 + #13 + 'Mensake del Sistema: ' + e.Message);
        end;
      end;

    finally
      if Assigned(s) then
        FreeAndNil(s);
      if Assigned(httpget) then
        FreeAndNil(httpget);
    end;

  end;

     {
     try
             q:=TsqlQuery.Create(nil);
             httpget:=TIdHTTP.Create(nil);
             fmain.tnsnames.obteneryconectar('KEY',base);

             try

                  q.SQLConnection:=base;
                  q.Close;
                  q.SQL.Clear;
                  q.SQL.Add('SELECT KCK_VALORCAD FROM KCONF_KEY WHERE KCK_TIPO=''P'' AND KCK_MASTER=''PRINCIPAL'' AND KCK_REGISTRO=''Respaldos''');
                  q.Open;

                  rutaBD:=q.FieldByName('KCK_VALORCAD').AsString+'\EGRESOBIN.FDB';

                  if not  fileExists(rutaBD) then begin
                       s := TFileStream.Create(rutaBD, fmCreate);
                       try
                            httpget.Get('http://servicios.ramomichelle.com/descargas/EGRESOBIN.FDB',s);
                       except
                            on e:exception do begin
                                 fmain.AddLogMain('Ocurrio un error al descargar EGRESOBIN.FDB'+#13+#13+
                                    'Mensake del Sistema: '+e.Message);
                            end;
                       end;
                  end;

                  q.Close;

             except
                  on e:Exception do begin
                       fmain.AddLogMain('Error al descargar base  BINARIOS '+e.Message);
                  end;
             end;
     finally
          if assigned(s) then freeAndNil(s);

          freeAndNil(httpget);
          freeAndNil(q);
          base.Close;freeAndNil(base);

     end;
     }

     //showmessage(GetEnvironmentVariable('ProgramFiles(x86)'));
  try
    stl := TstringList.Create;
    try
      if rutaBD <> '' then
      begin
        ruta := GetEnvironmentVariable('ProgramFiles(x86)') + '\Firebird\Firebird_2_1\aliases.conf';

        if fileExists(ruta) then
        begin
          stl.LoadFromFile(ruta);

          encontrado := false;
          for cadena in stl do
          begin
            if pos('EGRESOBIN', cadena) > 0 then
            begin
              encontrado := true;
              break;
            end;
          end;

          if not encontrado then
          begin
            Assign(filevar, ruta);
            Append(filevar);
            writeln(filevar, '');
            WriteLn(filevar, 'EGRESOBIN = ' + rutaBD);
            CloseFile(filevar);
          end
          else
            fmain.addLogMain('No se encontro el archivo de configuracion de base de datos de firebird');
        end;
      end;
    except
      on e: Exception do
      begin
        fmain.AddLogMain('Error al crear el alias de base  BINARIOS ' + e.Message);
      end;
    end;
  finally
    freeAndNil(stl);
  end;


     //Mantenimiento
     {
     try
          q:=TsqlQuery.Create(nil);
          fmain.tnsnames.obteneryconectar('KEY',base);
          httpget:=TIdHTTP.Create(nil);

          try
               q.SQLConnection:=base;

               q.Close;
               q.SQL.Clear;
               q.SQL.Add('SELECT KCK_VALORCAD FROM KCONF_KEY WHERE KCK_TIPO=''P'' AND KCK_MASTER=''PRINCIPAL'' AND KCK_REGISTRO=''Respaldos''');
               q.Open;

               rutaBD:=q.FieldByName('KCK_VALORCAD').AsString+'\MTTO.FDB';

               if not  fileExists(rutaBD) then begin
                    s := TFileStream.Create(rutaBD, fmCreate);
                    try
                         httpget.Get('http://servicios.ramomichelle.com/descargas/MTTO.FDB',s);

                    except
                         on e:exception do begin
                              fmain.AddLogMain('Ocurrio un error al descargar MTTO.FDB'+#13+#13+
                                    'Mensake del Sistema: '+e.Message);
                         end;
                    end;
               end;

               q.Close;

          except
               on e:Exception do begin
                    fmain.AddLogMain('Error al descargar base  MTTO '+e.Message);
               end;
          end;
     finally
          freeAndNil(s);
          freeAndNil(httpget);
          freeAndNil(q);
          base.Close;freeAndNil(base);
     end;
     }

  try
    stl := TstringList.Create;

    try
      if rutaBD <> '' then
      begin
        ruta := GetEnvironmentVariable('ProgramFiles(x86)') + '\Firebird\Firebird_2_1\aliases.conf';

        if fileExists(ruta) then
        begin

          stl.LoadFromFile(ruta);

          encontrado := false;
          for cadena in stl do
          begin
            if pos('MTTO', cadena) > 0 then
            begin
              encontrado := true;
              break;
            end;
          end;

          if not encontrado then
          begin
            Assign(filevar, ruta);
            Append(filevar);
            writeln(filevar, '');
            WriteLn(filevar, 'MTTO = ' + rutaBD);
            CloseFile(filevar);
          end
          else
            fmain.addLogMain('No se encontro el archivo de configuracion de base de datos de firebird');
        end;
      end;
    except
      on e: Exception do
      begin
        fmain.AddLogMain('Error al crear el alias de base  BINARIOS ' + e.Message);
      end;
    end;
  finally
    freeAndNil(stl);
  end;

end;

function TFmain.actualizarConteo: boolean;
var
  q1: Tsqlquery;
  base: TsqlConnection;
  fechabase, fechaobjetivo: Tdate;
  continuar: boolean;
  urlCamara, passCamara, usercamara: string;
  error: string;
  NoCamara:integer;

begin
     try
          q1 := TSqlQuery.Create(nil);
          tnsNames.obteneryconectar('JARMICH', base);

          try
               addLogMain('Inicinado actualizacion de conteo');
               continuar := true;
               q1.SQLConnection := base;

               if continuar then  begin
                    q1.Close;
                    q1.SQL.Clear;
                    q1.SQL.Add('select current_date fecha from RDB$DATABASE');

                    try
                         q1.Open;
                         fechaobjetivo := q1.FieldByName('fecha').AsDateTime;
                         //fechaobjetivo:=IncDay(fechaobjetivo,-1);
                    except
                         on e: exception do   begin
                              error := 'Error al obtner fecha del servidor: ' + e.Message + ': ' + q1.SQL.Text;
                              continuar := false;
                         end;
                    end;
               end;

               if continuar then   begin
                    q1.Close;
                    q1.SQL.Clear;
                    q1.SQL.Add('select cope_ultimaejecucion  from TCON_PERMANENTE where cope_ID=''CONTADOR'' and cope_ultimaejecucion<= ''' + formatdatetime('YYYY-MM-DD', now) + '''');

                    try
                         q1.Open;
                         if q1.RecordCount = 0 then
                              continuar := false
                         else
                              fechabase := q1.FieldByName('cope_ultimaejecucion').AsDateTime;
                    except
                         on e: exception do begin
                              error := 'Error al obtner las consultas permanentes: ' + e.Message + ': ' + q1.SQL.Text;
                              continuar := false;
                         end;
                    end;
               end;

               if continuar then  begin
                    while fechabase <= fechaobjetivo do  begin
                         addLogMain('Obteniendo informacion de conteo de: ' + formatdatetime('yyyy-mm-dd', fechabase));
                         application.ProcessMessages;


                         q1.close;
                         q1.SQL.Clear;
                         q1.SQL.Add('select * from TCAMARA_CONTEO');

                         try
                              q1.Open;

                              NoCamara:=1;
                              while not q1.Eof do begin
                                   addLogMain('Obteniendo configuracion de camara : '+q1.FieldByName('CACO_ID').AsString);

                                   urlCamara:=q1.FieldByName('CACO_URL').AsString;
                                   usercamara:=q1.FieldByName('CACO_USER').AsString;
                                   passCamara:=q1.FieldByName('CACO_PASS').AsString;

                                   if (urlcamara='') or (usercamara='') or (passCamara='') then begin
                                        addLogMain('Datos de camara incompletos: ID: '+q1.fieldbyname('CACO_ID').asString);
                                   end
                                   else begin

                                        if NoCamara=1 then begin
                                             addLogMain('Conteo por dia primer camara');
                                             conteopordia(formatdatetime('yyyy-mm-dd', fechabase), urlCamara, usercamara, passCamara, configuracion.sitio, 'MICHELLE',true)
                                        end
                                        else begin
                                             addLogMain('Conteo por dia camaras subsecuentes camara');
                                             conteopordia(formatdatetime('yyyy-mm-dd', fechabase), urlCamara, usercamara, passCamara, configuracion.sitio, 'MICHELLE',false)
                                        end;

                                   end;

                                   inc(NoCamara);
                                   q1.Next;
                                   addLogMain('Siguiente camara');
                                   application.ProcessMessages;
                              end;
                         except
                              on e:exception do begin
                                   addlogMain('Ocurrio un error al consultar las camaras disponibles: '+e.Message+#13+q1.SQL.Text);
                                   break;
                              end;
                         end;

                         fechabase := IncDay(fechabase, 1);
                         application.ProcessMessages;
                    end;

                    if continuar then   begin
                         q1.close;
                         q1.sql.clear;
                         q1.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION=CAST(CURRENT_TIMESTAMP AS DATE)');
                         q1.sql.add('where COPE_ID=''CONTADOR''');
                         q1.ExecSQL;
                    end;
               end;
          except
               on e: exception do  begin
                    addLogMain('Error al obtener datos de conteo, posible error de conexion con la camara: ' + e.Message);
               end;
          end;
     finally
          if assigned(q1) then  begin
               q1.Close;
               freeAndNil(q1);
          end;

          // NO liberar base - es gestionada por tnsNames
          if assigned(base) then begin
               base.CloseDataSets;
          end;
     end;
end;

procedure TFmain.AddLogHilos(titulo, error: string);
begin
  // THREAD-SAFE: Sincronizar acceso al memo en el thread principal
  TThread.Synchronize(nil, procedure
  begin
    if error <> '' then
      memoControlHilos.Lines.Add(FormatDateTime('DD/mm/yyyy hh:nn:ss', now) + '->' + titulo + '@' + error)
    else
      memoControlHilos.Lines.Add(FormatDateTime('DD/mm/yyyy hh:nn:ss', now) + '->' + titulo);
  end);
end;

procedure TFmain.AddLogMain(titulo: string; error: string = '');
begin
  // THREAD-SAFE: Sincronizar acceso al memo en el thread principal
  TThread.Synchronize(nil, procedure
  begin
    memoPrincipal.Lines.BeginUpdate;
    try
      memoPrincipal.Lines.Add(FormatDateTime('DD/mm/yyyy hh:nn:ss', now));
      memoPrincipal.Lines.Add(titulo);

      if error <> '' then
      begin
        memoPrincipal.Lines.Add(error);
      end;
      memoPrincipal.Lines.Add('*********************');
    finally
      memoPrincipal.Lines.EndUpdate;
    end;
  end);

  // LogControl ahora es thread-safe con Critical Section
  logControl(titulo);
end;

procedure TFmain.ApplicationEvents1Minimize(Sender: TObject);
begin
  Hide();
  WindowState := wsMinimized;
  TrayIcon1.Visible := True;
end;

function TFmain.buscarConfiguracion(master, registro: string; crear: Boolean; valor, comentario: string): string;
var
  base: TSQLConnection;
  q1: TSQLQuery;
begin
  base := nil;
  q1 := nil;
  try
    q1 := TSQLQuery.Create(self);
    if tnsNames.obteneryconectar('SISTEMA', base) then
    begin
      try
        Result := '';

        q1.SQLConnection := base;
        q1.close;
        q1.sql.Clear;
        q1.sql.Add('Select conf_valor from tconfiguracion where conf_master=''' + master + ''' and conf_registro=''' + registro + '''');
        q1.Open;

        if q1.IsEmpty then
        begin
          if crear then
          begin
            q1.close;
            q1.SQL.Clear;
            q1.sql.add('INSERT INTO TCONFIGURACION (conf_master,conf_registro,conf_comentario,conf_valor)');
            q1.sql.add('VALUES(''' + master + ''',''' + registro + ''',''' + comentario + ''',''' + valor + ''')');

            try
              q1.ExecSQL;
            except
              on e: exception do
              begin
                result := '';
                AddLogMain('Error al crear la configuracion: ' + master + ':' + registro + ' ' + #13 + e.Message);
              end;
            end;
            Result := valor;
          end
          else
            Result := '';
        end
        else
          Result := q1.fieldbyname('conf_Valor').AsString;

      except
        on e: exception do
        begin
          Result := '';
          AddLogMain('Error al obtener configuraciones: ' + master + ':' + registro + ' ' + #13 + e.Message);
        end;
      end
    end
    else
    begin
      if Assigned(tnsnames) then
        AddLogMain('No se puede conectar a la base SISTEMA: ' + tnsnames.error)
      else
        AddLogMain('No se puede conectar a la base SISTEMA');
    end;
  finally
    if Assigned(q1) then
      q1.close;
    if Assigned(base) then
    begin
      base.CloseDataSets;
      base.Close;
      FreeAndNil(base);
    end;
    if Assigned(q1) then
      FreeAndNil(q1);
  end;
end;

function TFmain.configuracionJarmich(master, registro: string; crear: Boolean; valor, comentario: string): string;
var
  base: TSQLConnection;
  q1: TSQLQuery;
begin
  base := nil;
  q1 := nil;
  try
    q1 := TSQLQuery.Create(self);

    if tnsNames.obteneryconectar('JARMICH', base) then
    begin
      try
        Result := '';

        q1.SQLConnection := base;
        q1.close;
        q1.sql.Clear;
        q1.sql.Add('Select conf_valor from tconfiguracionv2 where conf_master=''' + master + ''' and conf_registro=''' + registro + '''');

        try
          q1.Open;

          if q1.IsEmpty then
          begin
            if crear then
            begin
              q1.close;
              q1.SQL.Clear;
              q1.sql.add('INSERT INTO TCONFIGURACIONV2 (conf_master,conf_registro,conf_comentario,conf_valor)');
              q1.sql.add('VALUES(''' + master + ''',''' + registro + ''',''' + comentario + ''',''' + valor + ''')');

              try
                q1.ExecSQL;
              except
                on e: Exception do
                begin
                  AddLogMain('Error al crear el registro de configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message);
                end;
              end;
              Result := valor;
            end
            else
              Result := '';
          end
          else
            Result := q1.fieldbyname('conf_Valor').AsString;
        except
          on e: exception do
          begin
            AddLogMain('Error al buscar el valor de la configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message);
          end;
        end;

        base.CloseDataSets;
        base.Close;

        q1.close;
      except
        on e: exception do
        begin
          AddLogMain('Error al obtener configuraciones: ' + registro + ' ' + #13 + e.Message);
        end;
      end;
    end
    else
    begin
      if Assigned(tnsnames) then
        AddLogMain('No se puede conectar a la base JARMICH: ' + tnsnames.error)
      else
        AddLogMain('No se puede conectar a la base JARMICH');
    end;
  finally
    if assigned(base) then
      FreeAndNil(base);

    if Assigned(q1) then
      FreeAndNil(q1);
  end;

end;

function StreamWrite(var Buffer; Size, NItems: NativeUInt; OutStream: pointer): NativeUInt; cdecl;
begin
  Result := TStream(OutStream).Write(Buffer, Size * NItems);
end;

// Función auxiliar para calcular MD5 de una cadena
function CalcularMD5(const texto: string): string;
var
  md5: TIdHashMessageDigest5;
begin
  md5 := TIdHashMessageDigest5.Create;
  try
    Result := LowerCase(md5.HashStringAsHex(texto));
  finally
    md5.Free;
  end;
end;

// Función auxiliar para construir checksum de datos de cámara
function GenerarChecksumCamara(const MatchElement: IXMLNode): string;
var
  datos: string;
  i: integer;
begin
  datos := '';

  // Datos de conteo básicos
  datos := datos + MatchElement.ChildNodes['enterCount'].Text + '|';
  datos := datos + MatchElement.ChildNodes['exitCount'].Text + '|';
  datos := datos + MatchElement.ChildNodes['duplicatePeopleCount'].Text + '|';
  datos := datos + MatchElement.ChildNodes['peoplePassingCount'].Text + '|';

  // Género
  for i := 0 to 2 do
    datos := datos + MatchElement.ChildNodes['GenderList'].ChildNodes[i].ChildNodes[1].Text + '|';

  // Mascarilla
  for i := 0 to 2 do
    datos := datos + MatchElement.ChildNodes['MaskList'].ChildNodes[i].ChildNodes[1].Text + '|';

  // Grupos de edad
  for i := 0 to 8 do
    datos := datos + MatchElement.ChildNodes['AgeGroupList'].ChildNodes[i].ChildNodes[1].Text + '|';

  // Lentes
  for i := 0 to 2 do
    datos := datos + MatchElement.ChildNodes['GlassList'].ChildNodes[i].ChildNodes[1].Text + '|';

  // Tasa de entrada
  datos := datos + MatchElement.ChildNodes['enterRate'].Text;

  Result := CalcularMD5(datos);
end;

// Función auxiliar para construir checksum de datos de ventas
function GenerarChecksumVentas(venta, tickets, prom, articulos, piezas: string): string;
var
  datos: string;
begin
  datos := venta + '|' + tickets + '|' + prom + '|' + articulos + '|' + piezas;
  Result := CalcularMD5(datos);
end;

function TFmain.conteopordia(fecha, url, usuario, password, sitio, dominio: string; primercamara:boolean): boolean;
var
  curl: HCurl;
  body: Pansichar;
  res: TCurlCode;
  stream: TRawByteStream;
  XmlFile: TXMLDocument;
  MainNode, MatchElements, GenderNode, AgreGroup, MaskList: IXMLNode;
  i, j: Integer;
  XMLPath: string;
  XML: string;
  seguir: boolean;
  q, q2, qCache: TsqlQuery;
  laHora: string;
  aux: string;
  base, base2, base3: TsqlConnection;
  guardar: TStringlist;
  authString: string;
  // Variables para detección de cambios
  checksumCamara, checksumVentas: string;
  checksumCamaraAnterior, checksumVentasAnterior: string;
  haycambiosCamara, hayCambiosVentas: boolean;
  registrosActualizados, registrosOmitidos: integer;
begin
     try
          seguir := true;
          registrosActualizados := 0;
          registrosOmitidos := 0;
          stream := TRawByteStream.Create;
          guardar := Tstringlist.Create;
          XmlFile := TXMLDocument.Create(application);

          q := TsqlQuery.Create(nil);

          if tnsNames.obteneryconectar('JARMICH', base) then
               q.SQLConnection := base
          else begin
               addlogmain('No se pudo conectar a JARMICH: ' + tnsnames.error);
               exit;
          end;

          q2 := TsqlQuery.Create(nil);
          if tnsNames.obteneryconectar('SISTEMA', base2) then
               q2.SQLConnection := base2
          else begin
               addlogmain('No se pudo conectar a SISTEMA: ' + tnsnames.error);
               exit;
          end;

          // Inicializar query para tabla de cache
          qCache := TsqlQuery.Create(nil);
          qCache.SQLConnection := base;

          aux := '<?xml version: "1.0" encoding="UTF-8"?><CountingStatisticsDescription><statisticType>enterExitDuplicate</statisticType><reportType>daily</reportType><timeSpanList><timeSpan><startTime>' + fecha + 'T00:00:00</startTime>' + '<endTime>' + fecha + 'T23:59:59</endTime></timeSpan></timeSpanList><regionID/></CountingStatisticsDescription>';

          body := Pansichar(utf8Encode(aux));
          guardar.Text := body;

          curl := curl_easy_init;
          curl_easy_setopt(curl, CURLOPT_URL, UTF8Encode(url));
          authString := usuario + ':' + password;
          curl_easy_setopt(curl, CURLOPT_POST, 1);
          curl_easy_setopt(curl, CURLOPT_USERPWD, PChar(authString));
          curl_easy_setopt(curl, CURLOPT_HTTPAUTH, CURLAUTH_DIGEST);
          curl_easy_setopt(curl, CURLOPT_WRITEDATA, stream);
          curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, @StreamWrite);
          curl_easy_setopt(curl, CURLOPT_POSTFIELDS, body);

          res := curl_easy_perform(curl);

          if (res = CURLE_OK) then begin
               XML := string(stream.Data);
          end
          else begin
               seguir := false;
          end;

          curl_easy_cleanup(curl);

          if seguir then begin
               try
                    XmlFile.LoadFromXML(XML);
                    XmlFile.Active := True;
                    MainNode := XmlFile.DocumentElement;

                    for i := 0 to MainNode.ChildNodes['matchList'].ChildNodes.Count - 1 do  begin
                         MatchElements := MainNode.ChildNodes['matchList'].ChildNodes[i];
                         laHora := formatDateTime('hh:00', strTotime(copy(MatchElements.ChildNodes['timeSpan'].ChildNodes['startTime'].Text, pos('T', MatchElements.ChildNodes['timeSpan'].ChildNodes['startTime'].Text) + 1, 15)));

                         // Calcular checksum de datos actuales de la cámara
                         checksumCamara := GenerarChecksumCamara(MatchElements);

                         // Obtener checksum anterior de la base de datos
                         try
                              qCache.Close;
                              qCache.SQL.Clear;
                              qCache.SQL.Add('SELECT CTCA_CHECKSUM_CAMARA FROM TCONTEO_CACHE');
                              qCache.SQL.Add('WHERE CTCA_DOMINIO = ''' + dominio + '''');
                              qCache.SQL.Add('AND CTCA_SITIO = ''' + sitio + '''');
                              qCache.SQL.Add('AND CTCA_FECHA = ''' + fecha + '''');
                              qCache.SQL.Add('AND CTCA_HORA = ''' + laHora + '''');
                              qCache.Open;

                              if not qCache.Eof then
                                   checksumCamaraAnterior := qCache.FieldByName('CTCA_CHECKSUM_CAMARA').AsString
                              else
                                   checksumCamaraAnterior := '';
                              qCache.Close;
                         except
                              on e: Exception do begin
                                   // Si la tabla no existe o hay error, asumimos que hay cambios
                                   checksumCamaraAnterior := '';
                                   addlogmain('Info: No se pudo leer cache (primera vez?): ' + e.Message);
                              end;
                         end;

                         // Determinar si hay cambios
                         haycambiosCamara := (checksumCamara <> checksumCamaraAnterior) or (checksumCamaraAnterior = '');

                         q.Close;
                         q.SQL.Clear;

                         // Solo actualizar si hay cambios en los datos de la cámara
                         if haycambiosCamara then begin

                         if primerCamara then begin
                              q.Close;
                              q.SQL.Clear;
                              q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA (' + 'CTDT_DOMINIO,' + 'CTDT_SITIO,' + 'CTDT_FECHA,' + 'CTDT_HORA,' + 'CTDT_ENTRAN_TOTAL,' + 'CTDT_SALEN_TOTAL,' + 'CTDT_DUPLICADOS,' + 'CTDT_PASSING,' + 'CTDT_GENDER_UNKNOW,' + 'CTDT_GENDER_MALE,' + 'CTDT_GENDER_FEMALE,' + 'CTDT_MASK_UNKNOW,' + 'CTDT_MASK_YES,' + 'CTDT_MASK_NO,' + 'CTDT_AGE_UNKNOW,' + 'CTDT_AGE_KID,' + 'CTDT_AGE_CHILD,' + 'CTDT_AGE_TEENANGER,' + 'CTDT_AGE_YOUNG,' + 'CTDT_AGE_PRIME,' + 'CTDT_AGE_MIDDLE,' + 'CTDT_AGE_MIDDLEAGED,' + 'CTDT_AGE_OLD,' + 'CTDT_GLASS_UNKNOW,' + 'CTDT_GLASS_YES,' + 'CTDT_GLASS_NO,' + 'CTDT_PROMEDIO_ENTRADA)');
                              q.SQL.Add('VALUES (' + '''' + dominio + ''',' + '''' + sitio + ''',' + '''' + fecha + ''',' + '''' + laHora + ''',' + MatchElements.ChildNodes['enterCount'].Text + ',' + MatchElements.ChildNodes['exitCount'].Text + ',' + MatchElements.ChildNodes['duplicatePeopleCount'].Text + ',' + MatchElements.ChildNodes['peoplePassingCount'].Text + ',' + MatchElements.ChildNodes['GenderList'].ChildNodes[0].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['GenderList'].ChildNodes[1].ChildNodes[1].Text + ',' +
                                          MatchElements.ChildNodes['GenderList'].ChildNodes[2].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['MaskList'].ChildNodes[0].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['MaskList'].ChildNodes[1].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['MaskList'].ChildNodes[2].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[0].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[1].ChildNodes[1].Text + ',' + MatchElements.ChildNodes
                                          ['AgeGroupList'].ChildNodes[2].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[3].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[4].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[5].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[6].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[7].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes
                                          [8].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['GlassList'].ChildNodes[0].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['GlassList'].ChildNodes[1].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['GlassList'].ChildNodes[2].ChildNodes[1].Text + ',' + MatchElements.ChildNodes['enterRate'].Text + ')');
                              q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                              q.ExecSQL;
                         end
                         else begin
                              // Primero intentamos actualizar el registro existente
                              q.SQL.Add('UPDATE TCONTEO_DATA SET');
                              q.SQL.Add('CTDT_ENTRAN_TOTAL = CTDT_ENTRAN_TOTAL + ' + MatchElements.ChildNodes['enterCount'].Text + ',');
                              q.SQL.Add('CTDT_SALEN_TOTAL = CTDT_SALEN_TOTAL + ' + MatchElements.ChildNodes['exitCount'].Text + ',');
                              q.SQL.Add('CTDT_DUPLICADOS = CTDT_DUPLICADOS + ' + MatchElements.ChildNodes['duplicatePeopleCount'].Text + ',');
                              q.SQL.Add('CTDT_PASSING = CTDT_PASSING + ' + MatchElements.ChildNodes['peoplePassingCount'].Text + ',');
                              q.SQL.Add('CTDT_GENDER_UNKNOW = CTDT_GENDER_UNKNOW + ' + MatchElements.ChildNodes['GenderList'].ChildNodes[0].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_GENDER_MALE = CTDT_GENDER_MALE + ' + MatchElements.ChildNodes['GenderList'].ChildNodes[1].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_GENDER_FEMALE = CTDT_GENDER_FEMALE + ' + MatchElements.ChildNodes['GenderList'].ChildNodes[2].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_MASK_UNKNOW = CTDT_MASK_UNKNOW + ' + MatchElements.ChildNodes['MaskList'].ChildNodes[0].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_MASK_YES = CTDT_MASK_YES + ' + MatchElements.ChildNodes['MaskList'].ChildNodes[1].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_MASK_NO = CTDT_MASK_NO + ' + MatchElements.ChildNodes['MaskList'].ChildNodes[2].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_UNKNOW = CTDT_AGE_UNKNOW + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[0].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_KID = CTDT_AGE_KID + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[1].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_CHILD = CTDT_AGE_CHILD + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[2].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_TEENANGER = CTDT_AGE_TEENANGER + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[3].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_YOUNG = CTDT_AGE_YOUNG + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[4].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_PRIME = CTDT_AGE_PRIME + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[5].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_MIDDLE = CTDT_AGE_MIDDLE + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[6].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_MIDDLEAGED = CTDT_AGE_MIDDLEAGED + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[7].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_AGE_OLD = CTDT_AGE_OLD + ' + MatchElements.ChildNodes['AgeGroupList'].ChildNodes[8].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_GLASS_UNKNOW = CTDT_GLASS_UNKNOW + ' + MatchElements.ChildNodes['GlassList'].ChildNodes[0].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_GLASS_YES = CTDT_GLASS_YES + ' + MatchElements.ChildNodes['GlassList'].ChildNodes[1].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_GLASS_NO = CTDT_GLASS_NO + ' + MatchElements.ChildNodes['GlassList'].ChildNodes[2].ChildNodes[1].Text + ',');
                              q.SQL.Add('CTDT_PROMEDIO_ENTRADA = CTDT_PROMEDIO_ENTRADA + ' + MatchElements.ChildNodes['enterRate'].Text);
                              q.SQL.Add('WHERE CTDT_DOMINIO = ''' + dominio + '''');
                              q.SQL.Add('AND CTDT_SITIO = ''' + sitio + '''');
                              q.SQL.Add('AND CTDT_FECHA = ''' + fecha + '''');
                              q.SQL.Add('AND CTDT_HORA = ''' + laHora + '''');

                              q.ExecSQL;

                              // Si no se actualizó ningún registro (es nuevo), insertamos
                              if q.RowsAffected = 0 then begin
                                   q.Close;
                                   q.SQL.Clear;
                                   q.SQL.Add('INSERT INTO TCONTEO_DATA (');
                                   q.SQL.Add('CTDT_DOMINIO, CTDT_SITIO, CTDT_FECHA, CTDT_HORA,');
                                   q.SQL.Add('CTDT_ENTRAN_TOTAL, CTDT_SALEN_TOTAL, CTDT_DUPLICADOS, CTDT_PASSING,');
                                   q.SQL.Add('CTDT_GENDER_UNKNOW, CTDT_GENDER_MALE, CTDT_GENDER_FEMALE,');
                                   q.SQL.Add('CTDT_MASK_UNKNOW, CTDT_MASK_YES, CTDT_MASK_NO,');
                                   q.SQL.Add('CTDT_AGE_UNKNOW, CTDT_AGE_KID, CTDT_AGE_CHILD, CTDT_AGE_TEENANGER,');
                                   q.SQL.Add('CTDT_AGE_YOUNG, CTDT_AGE_PRIME, CTDT_AGE_MIDDLE, CTDT_AGE_MIDDLEAGED, CTDT_AGE_OLD,');
                                   q.SQL.Add('CTDT_GLASS_UNKNOW, CTDT_GLASS_YES, CTDT_GLASS_NO, CTDT_PROMEDIO_ENTRADA)');
                                   q.SQL.Add('VALUES (');
                                   q.SQL.Add('''' + dominio + ''', ''' + sitio + ''', ''' + fecha + ''', ''' + laHora + ''',');
                                   q.SQL.Add(MatchElements.ChildNodes['enterCount'].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['exitCount'].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['duplicatePeopleCount'].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['peoplePassingCount'].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GenderList'].ChildNodes[0].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GenderList'].ChildNodes[1].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GenderList'].ChildNodes[2].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['MaskList'].ChildNodes[0].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['MaskList'].ChildNodes[1].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['MaskList'].ChildNodes[2].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[0].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[1].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[2].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[3].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[4].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[5].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[6].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[7].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['AgeGroupList'].ChildNodes[8].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GlassList'].ChildNodes[0].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GlassList'].ChildNodes[1].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['GlassList'].ChildNodes[2].ChildNodes[1].Text + ',');
                                   q.SQL.Add(MatchElements.ChildNodes['enterRate'].Text + ')');


                                   try
                                        q.ExecSQL;
                                   except
                                        on e:exception do begin
                                             addlogMain('Error al actualizar la informacion de conteo: '+e.Message+#13+q.sql.text);
                                        end;
                                   end;
                              end;
                         end;

                              // Actualizar cache con el nuevo checksum
                              try
                                   qCache.Close;
                                   qCache.SQL.Clear;
                                   qCache.SQL.Add('UPDATE OR INSERT INTO TCONTEO_CACHE (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA, CTCA_CHECKSUM_CAMARA, CTCA_ULTIMA_ACTUALIZACION)');
                                   qCache.SQL.Add('VALUES (''' + dominio + ''', ''' + sitio + ''', ''' + fecha + ''', ''' + laHora + ''', ''' + checksumCamara + ''', CURRENT_TIMESTAMP)');
                                   qCache.SQL.Add('MATCHING (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA)');
                                   qCache.ExecSQL;
                              except
                                   on e: Exception do begin
                                        addlogmain('Advertencia: No se pudo actualizar cache: ' + e.Message);
                                   end;
                              end;

                              Inc(registrosActualizados);
                         end
                         else begin
                              // No hay cambios, omitir actualización
                              Inc(registrosOmitidos);
                         end;
                    end;

                    // Log de resumen
                    if registrosOmitidos > 0 then
                         addlogmain('Conteo cámara: ' + IntToStr(registrosActualizados) + ' registros actualizados, ' + IntToStr(registrosOmitidos) + ' omitidos (sin cambios)');

                    q2.Close;
                    q2.SQL.Clear;
                    q2.SQL.Add('select extract(hour from vent_fecha) CTDT_HORA,sum(vent_totalventa) CTDT_VENTA,COUNT(*) CTDT_TICKETS,sum(vent_totalventa)/COUNT(*) CTDT_PROM');
                    q2.SQL.Add('from tventas where cast(vent_fecha as date)=''' + fecha + '''');
                    q2.SQL.Add('group by extract(hour from vent_fecha)');

                    try
                         q2.Open;
                    except
                         on e: exception do  begin
                              addlogmain('Error en consulta ' + e.Message + ' ' + q2.SQL.Text);
                         end;
                    end;

                    while not q2.Eof do  begin
                         laHora := q2.fieldbyname('CTDT_HORA').AsString + ':00:00';

                         // Calcular checksum de datos de ventas actuales (primera parte: financiero)
                         checksumVentas := GenerarChecksumVentas(
                              q2.fieldbyname('CTDT_VENTA').AsString,
                              q2.FieldByName('CTDT_TICKETS').AsString,
                              q2.fieldbyname('CTDT_PROM').asstring,
                              '0', '0' // Artículos y piezas se agregan después
                         );

                         // Obtener checksum anterior
                         try
                              qCache.Close;
                              qCache.SQL.Clear;
                              qCache.SQL.Add('SELECT CTCA_CHECKSUM_VENTAS FROM TCONTEO_CACHE');
                              qCache.SQL.Add('WHERE CTCA_DOMINIO = ''MICHELLE''');
                              qCache.SQL.Add('AND CTCA_SITIO = ''' + sitio + '''');
                              qCache.SQL.Add('AND CTCA_FECHA = ''' + fecha + '''');
                              qCache.SQL.Add('AND CTCA_HORA = ''' + laHora + '''');
                              qCache.Open;

                              if not qCache.Eof then
                                   checksumVentasAnterior := qCache.FieldByName('CTCA_CHECKSUM_VENTAS').AsString
                              else
                                   checksumVentasAnterior := '';
                              qCache.Close;
                         except
                              checksumVentasAnterior := '';
                         end;

                         // Determinar si hay cambios
                         hayCambiosVentas := (checksumVentas <> checksumVentasAnterior) or (checksumVentasAnterior = '');

                         // Solo actualizar si hay cambios
                         if hayCambiosVentas then begin
                              q.Close;
                              q.SQL.Clear;
                              q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA,CTDT_VENTA,CTDT_TICKETS,CTDT_TC_PROMEDIO)');
                              q.SQL.Add('values (''MICHELLE'',''' + sitio + ''',''' + fecha + ''',''' + laHora + ''',''' + q2.fieldbyname('CTDT_VENTA').AsString + ''',''' + q2.FieldByName('CTDT_TICKETS').AsString + ''',''' + q2.fieldbyname('CTDT_PROM').asstring + ''')');
                              q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                              try
                                   q.ExecSQL;

                                   // Actualizar cache
                                   qCache.Close;
                                   qCache.SQL.Clear;
                                   qCache.SQL.Add('UPDATE OR INSERT INTO TCONTEO_CACHE (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA, CTCA_CHECKSUM_VENTAS, CTCA_ULTIMA_ACTUALIZACION)');
                                   qCache.SQL.Add('VALUES (''MICHELLE'', ''' + sitio + ''', ''' + fecha + ''', ''' + laHora + ''', ''' + checksumVentas + ''', CURRENT_TIMESTAMP)');
                                   qCache.SQL.Add('MATCHING (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA)');
                                   qCache.ExecSQL;
                              except
                                   on e: exception do  begin
                                        addlogmain('Error en consulta ' + e.Message + ' ' + q.SQL.Text);
                                   end;
                              end;
                         end;

                         q2.Next;
                    end;

                    q2.Close;
                    q2.SQL.Clear;
                    q2.SQL.Add(' select extract(hour from vent_fecha) CTDT_HORA, coalesce(count(*),0) CTDT_MODELOS,  coalesce(sum(detv_cantidad),0) CTDT_PIEZAS');
                    q2.sql.add('from tventas A left outer join tdetventas on vent_Sitio=detv_sitio and vent_bodega=detv_bodega and vent_tmov=detv_tmov and vent_nventa=Detv_nventas');
                    q2.sql.add('where vent_cancel=''N'' and cast(vent_fecha as date)=''' + fecha + ''' group by extract(hour from vent_fecha)');

                    try
                         q2.Open;
                    except
                         on e: exception do   begin
                              addlogmain('Error en consulta ' + e.Message + ' ' + q2.SQL.Text);
                         end;
                    end;

                    while not q2.Eof do begin
                         laHora := q2.fieldbyname('CTDT_HORA').AsString + ':00:00';

                         // Calcular checksum de datos de productos
                         checksumVentas := GenerarChecksumVentas(
                              '0', '0', '0', // Venta, tickets, prom se manejaron antes
                              q2.fieldbyname('CTDT_MODELOS').AsString,
                              q2.FieldByName('CTDT_PIEZAS').AsString
                         );

                         // Obtener checksum anterior
                         try
                              qCache.Close;
                              qCache.SQL.Clear;
                              qCache.SQL.Add('SELECT CTCA_CHECKSUM_VENTAS FROM TCONTEO_CACHE');
                              qCache.SQL.Add('WHERE CTCA_DOMINIO = ''MICHELLE''');
                              qCache.SQL.Add('AND CTCA_SITIO = ''' + sitio + '''');
                              qCache.SQL.Add('AND CTCA_FECHA = ''' + fecha + '''');
                              qCache.SQL.Add('AND CTCA_HORA = ''' + laHora + '''');
                              qCache.Open;

                              if not qCache.Eof then
                                   checksumVentasAnterior := qCache.FieldByName('CTCA_CHECKSUM_VENTAS').AsString
                              else
                                   checksumVentasAnterior := '';
                              qCache.Close;
                         except
                              checksumVentasAnterior := '';
                         end;

                         // Determinar si hay cambios
                         hayCambiosVentas := (checksumVentas <> checksumVentasAnterior) or (checksumVentasAnterior = '');

                         // Solo actualizar si hay cambios
                         if hayCambiosVentas then begin
                              q.Close;
                              q.SQL.Clear;
                              q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA,CTDT_ARTICULOS,CTDT_PIEZAS)');
                              q.SQL.Add('values (''MICHELLE'',''' + sitio + ''',''' + fecha + ''',''' + laHora + ''',''' + q2.fieldbyname('CTDT_MODELOS').AsString + ''',''' + q2.FieldByName('CTDT_PIEZAS').AsString + ''')');
                              q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                              try
                                   q.ExecSQL;

                                   // Actualizar cache
                                   qCache.Close;
                                   qCache.SQL.Clear;
                                   qCache.SQL.Add('UPDATE OR INSERT INTO TCONTEO_CACHE (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA, CTCA_CHECKSUM_VENTAS, CTCA_ULTIMA_ACTUALIZACION)');
                                   qCache.SQL.Add('VALUES (''MICHELLE'', ''' + sitio + ''', ''' + fecha + ''', ''' + laHora + ''', ''' + checksumVentas + ''', CURRENT_TIMESTAMP)');
                                   qCache.SQL.Add('MATCHING (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA)');
                                   qCache.ExecSQL;
                              except
                                   on e: exception do  begin
                                        addlogmain('Error en consulta ' + e.Message + ' ' + q.SQL.Text);
                                   end;
                              end;
                         end;

                         q2.Next;
                    end;

               except
                    on e: Exception do  begin
                         addlogmain('Error en parser XML posible error al conectar con la camara ' + e.Message);
                    end;
               end;
          end;
     finally
          if assigned(stream) then begin
               freeAndNil(stream);
          end;

          if assigned(q) then begin
               q.Close;
               freeAndNil(q);
          end;

          if assigned(q2) then begin
               q2.Close;
               freeAndNil(q2);
          end;

          if assigned(qCache) then begin
               qCache.Close;
               freeAndNil(qCache);
          end;

          // NO liberar base y base2 - son gestionadas por tnsNames
          // Solo cerrar datasets abiertos
          if assigned(base) then begin
               base.CloseDataSets;
          end;

          if assigned(base2) then  begin
               base2.CloseDataSets;
          end;

          if assigned(guardar) then
               freeAndNil(guardar);

          if assigned(XmlFile) then
               freeAndNil(XmlFile);
     end;
     result := seguir;

end;

// Función para crear tabla TCONTEO_CACHE si no existe
function TFmain.crearTablaCacheConteo: Boolean;
var
  qVerificar, qCrear: TSQLQuery;
  base: TSQLConnection;
  tablaExiste: Boolean;
begin
  Result := True;
  tablaExiste := False;
  base := nil;
  qVerificar := nil;
  qCrear := nil;

  try
    // Conectar a JARMICH
    if not tnsNames.obteneryconectar('JARMICH', base) then
    begin
      addlogmain('Error al conectar a JARMICH para verificar tabla cache: ' + tnsnames.error);
      Result := False;
      Exit;
    end;

    if not Assigned(base) then
    begin
      addlogmain('Error: conexión base no asignada después de obteneryconectar');
      Result := False;
      Exit;
    end;

    try
      qVerificar := TSQLQuery.Create(nil);
      qVerificar.SQLConnection := base;

      // Verificar si la tabla existe consultando el catálogo del sistema
      try
        qVerificar.SQL.Clear;
        qVerificar.SQL.Add('SELECT COUNT(*) AS CUENTA FROM RDB$RELATIONS');
        qVerificar.SQL.Add('WHERE RDB$RELATION_NAME = ''TCONTEO_CACHE''');
        qVerificar.SQL.Add('AND RDB$SYSTEM_FLAG = 0');
        qVerificar.Open;

        tablaExiste := (qVerificar.FieldByName('CUENTA').AsInteger > 0);
        qVerificar.Close;

        if tablaExiste then
        begin
          addlogmain('Tabla TCONTEO_CACHE ya existe');
        end
        else
        begin
          addlogmain('Tabla TCONTEO_CACHE no existe, creando...');

          // Crear la tabla
          qCrear := TSQLQuery.Create(nil);
          qCrear.SQLConnection := base;

          // Crear tabla principal
          qCrear.SQL.Clear;
          qCrear.SQL.Add('CREATE TABLE TCONTEO_CACHE (');
          qCrear.SQL.Add('  CTCA_DOMINIO VARCHAR(20) NOT NULL,');
          qCrear.SQL.Add('  CTCA_SITIO VARCHAR(10) NOT NULL,');
          qCrear.SQL.Add('  CTCA_FECHA DATE NOT NULL,');
          qCrear.SQL.Add('  CTCA_HORA VARCHAR(10) NOT NULL,');
          qCrear.SQL.Add('  CTCA_CHECKSUM_CAMARA VARCHAR(32),');
          qCrear.SQL.Add('  CTCA_CHECKSUM_VENTAS VARCHAR(32),');
          qCrear.SQL.Add('  CTCA_ULTIMA_ACTUALIZACION TIMESTAMP,');
          qCrear.SQL.Add('  PRIMARY KEY (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA)');
          qCrear.SQL.Add(')');
          qCrear.ExecSQL;

          addlogmain('Tabla TCONTEO_CACHE creada exitosamente');

          // Crear índices
          try
            qCrear.SQL.Clear;
            qCrear.SQL.Add('CREATE INDEX IDX_CTCA_FECHA ON TCONTEO_CACHE (CTCA_FECHA)');
            qCrear.ExecSQL;

            qCrear.SQL.Clear;
            qCrear.SQL.Add('CREATE INDEX IDX_CTCA_SITIO_FECHA ON TCONTEO_CACHE (CTCA_SITIO, CTCA_FECHA)');
            qCrear.ExecSQL;

            addlogmain('Índices de TCONTEO_CACHE creados exitosamente');
          except
            on e: Exception do
              addlogmain('Advertencia al crear índices de TCONTEO_CACHE: ' + e.Message);
          end;

          // Los comandos DDL se ejecutan en auto-commit, no necesitan commit explícito
          Result := True;
        end;

      except
        on e: Exception do
        begin
          addlogmain('Error al verificar/crear tabla TCONTEO_CACHE: ' + e.Message);
          Result := False;
          // No hacer rollback - los DDL se confirman automáticamente
        end;
      end;

    finally
      // Liberar solo los queries, NO la conexión (es gestionada por tnsNames)
      if Assigned(qVerificar) then
        FreeAndNil(qVerificar);

      if Assigned(qCrear) then
        FreeAndNil(qCrear);

      // NO liberar base - es gestionada por tnsNames
      // Solo cerrar datasets si están abiertos
      if Assigned(base) then
        base.CloseDataSets;
    end;

  except
    on e: Exception do
    begin
      addlogmain('Error general en crearTablaCacheConteo: ' + e.Message);
      Result := False;
    end;
  end;
end;

function TFmain.crearConexiones: Boolean;
var
  continuar: Boolean;
begin
  Result := true;
  continuar := True;
  AddLogMain('Creando conexiones');

  try
    try
      tnsnames := TTnsNames.create(configuracion.directorio, archivo_conexiones);
    except
      on e: Exception do
      begin
        AddLogMain('Error al crear el objeto de conexiones ' + e.Message);
        continuar := false;
      end;
    end;

    if not Assigned(tnsnames) then
    begin
      AddLogMain('Error al crear TNSNAMES');
      continuar := False;
    end;

    if continuar then
    begin
      if not tnsnames.validar('DEFAULT', 'DEFAULT') then
      begin
        AddLogMain('Error al validar el archivo de conexion', tnsnames.error);
        continuar := False;
      end;
    end;
  except
    on e: Exception do
    begin
      AddLogMain('Error en el proceso de creacion de conexiones: ' + e.message);
      continuar := false;
    end;
  end;
  Result := continuar;

end;

procedure RemoveTrayIcon;
begin
  fmain.TrayIcon1.Visible := False; // Asegúrate de ocultar el ícono
end;

procedure TFmain.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  RemoveTrayIcon;

  // LIBERAR Critical Section
  if Assigned(LogCS) then
    FreeAndNil(LogCS);
end;

procedure TFmain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := false;
  application.minimize;
end;

procedure TFmain.FormCreate(Sender: TObject);
begin
  // INICIALIZAR Critical Section para proteccion thread-safe de logs
  LogCS := TCriticalSection.Create;

  // INICIALIZAR estado de habilitación (por defecto habilitado)
  estadoAnteriorHabilitado := True;

  logControl('********** INICIA APLICACION **********');
  try
    try
      logControl('A1');
      addLogmain('Esperando para iniciar ' + inttostr(tiniciar.Interval div 1000) + ' segundos');
      logControl('A2');
      Application.ShowMainForm := false;
      logControl('A3');
      Application.Minimize;
      logControl('A4');
    except
      on e: Exception do
      begin
        logControl('E1');
        tiniciar.Enabled := True;
        logControl('E2');
        application.MessageBox(Pchar('Ocurrio un error al inicar la aplicacion' + #13 + 'Mensaje del Sistema: ' + #13 + e.Message), 'Jarmich', mb_ok + mb_iconError);
        logControl('E Fin');
      end;
    end;
  finally
    logControl('T1');
    tiniciar.Enabled := True;
    logControl('T2');
  end;
  logControl('A FIN');

end;

function TFmain.getConfigNumber(master, registro: string; crear: boolean; default: integer; comentario: string): Integer;
var
  numeroStr: integer;
  cadena: string;
begin
  cadena := configuracionJarmich(master, registro, true, inttostr(default), comentario);

  result := 0;

  if trystrtoint(cadena, numeroStr) then
    result := numeroStr
  else
  begin
    addLogMain('Configuracion de intervalo incorrecta, se usa default');
    result := default;
  end;

end;

function TFmain.hiloTerminado(clase: string; siguienteEjecion: TdateTime; TimeOut: integer): boolean;
var
  i: integer;
  hilo: Ttarea;
begin
  for i := 0 to hilos.Count - 1 do
  begin
    if hilos[i].clase = clase then
    begin
      hilo := hilos[i];
      addlogHilos('Marcando hilo ' + hilo.clase + ' como terminado');
      hilo.EnEjecucion := false;
      hilo.ProximaEjecucion := incSecond(now, hilo.intervalo);
      hilo.ProximoTimeOut := incMinute(now, hilo.TimeOut);
      hilos[i] := hilo;
      TInterlocked.Decrement(control.hilosActivos);
      break;
    end;
  end;
  monitorearHilos;
  Result := True;
end;

procedure TFmain.monitorearHilos;
var
  i: integer;
begin
  try
    lblActivos.Caption := intTostr(TInterlocked.Add(control.hilosActivos, 0));
    lblmax.caption := intTostr(control.maxHilos);

    for i := 1 to strHilos.RowCount - 1 do
    begin
      strhilos.Rows[i].Clear;
    end;
    strhilos.RowCount := 2;

    for i := 0 to hilos.Count - 1 do
    begin
      strhilos.Cells[0, strHilos.RowCount - 1] := hilos[i].clase;
      strhilos.Cells[1, strHilos.RowCount - 1] := hilos[i].nombre;
      strhilos.Cells[2, strHilos.RowCount - 1] := inttostr(hilos[i].intervalo);
      strhilos.Cells[3, strHilos.RowCount - 1] := inttostr(hilos[i].TimeOut);

      if hilos[i].EnEjecucion then
      begin
        strhilos.Cells[4, strHilos.RowCount - 1] := 'SI';
        strhilos.Cells[5, strHilos.RowCount - 1] := '-';
        strhilos.Cells[6, strHilos.RowCount - 1] := '-';
      end
      else
      begin
        strhilos.Cells[4, strHilos.RowCount - 1] := 'NO';
        strhilos.Cells[5, strHilos.RowCount - 1] := formatDateTime('hh:nn:ss', hilos[i].ProximaEjecucion);
        strhilos.Cells[6, strHilos.RowCount - 1] := formatDateTime('hh:nn:ss', hilos[i].ProximoTimeout);
      end;

      if hilos[i].activo then
        strhilos.Cells[7, strHilos.RowCount - 1] := 'SI'
      else
        strhilos.Cells[7, strHilos.RowCount - 1] := 'NO';

      strhilos.RowCount := strhilos.RowCount + 1;

    end;
  except
    on e: exception do
    begin
      addlogmain('Ocurrio un error en el proceso de monitoreo de hilos: ' + e.Message);
    end;
  end;

end;

procedure TFmain.detenerTodosLosHilos;
var
  i: integer;
  Hilo: TTarea;
begin
  AddLogMain('JARMICH DESHABILITADO - Deteniendo todos los hilos...');

  // Marcar todos los hilos como no activos y en espera
  for i := 0 to hilos.Count - 1 do
  begin
    Hilo := hilos[i];

    // Si el hilo está en ejecución, lo dejamos terminar naturalmente
    // pero no programamos nueva ejecución
    if not Hilo.EnEjecucion then
    begin
      // Resetear próxima ejecución a una fecha muy lejana
      Hilo.ProximaEjecucion := IncYear(Now, 10);
      Hilo.ProximoTimeOut := IncYear(Now, 10);
      hilos[i] := Hilo;
    end;
  end;

  AddLogMain('Hilos en espera. Jarmich deshabilitado correctamente.');
  LogControl('JARMICH DESHABILITADO - Hilos detenidos');
end;

procedure TFmain.reiniciarHilos;
var
  i: integer;
  Hilo: TTarea;
begin
  AddLogMain('JARMICH HABILITADO - Reiniciando todos los hilos...');

  // Reiniciar todos los hilos para ejecución inmediata
  for i := 0 to hilos.Count - 1 do
  begin
    Hilo := hilos[i];

    // Resetear estado de ejecución
    Hilo.EnEjecucion := False;
    Hilo.vecesEspera := 0;

    // Programar para ejecución inmediata (5 segundos)
    Hilo.ProximaEjecucion := IncSecond(Now, 5);
    Hilo.ProximoTimeOut := IncMinute(Now, Hilo.timeout);

    hilos[i] := Hilo;
  end;

  // Resetear contador de hilos activos
  TInterlocked.Exchange(control.hilosActivos, 0);

  AddLogMain('Hilos reiniciados. Jarmich habilitado y listo para operar.');
  LogControl('JARMICH HABILITADO - Hilos reiniciados');
end;

procedure TFmain.notificarActividadJ(estado, mensaje, version: string);
var
  mh: TThread;
begin
  mh := TThread.CreateAnonymousThread(
    procedure
    var
      Estado: string;
      servr: TIdHTTP;
      url, puerto, carpeta: string;
      parametros: Tstringlist;
      readserver: string;

    begin
      servr := nil;
      parametros := nil;
      try
        parametros := TStringList.Create;
        servr := TIdHTTP.Create(nil);

        servr.ReadTimeout := 15000;
        if not  configuracion.habilitado then estado:='DESHABILITADO';
        

        try
          parametros.add('SITIO=' + configuracion.sitio);
          parametros.Add('ESTADO=' + Estado);
          parametros.Add('MENSAJE=' + mensaje);
          parametros.Add('VERSION=' + GetBuildInfoAsString);

          url := configuracion.EstadoJArmich.url;
          puerto := configuracion.EstadoJArmich.port;
          carpeta := configuracion.EstadoJArmich.folder;

          url := 'http://' + url + ':' + puerto + '/' + carpeta + '/jarmichestado.php';

          readserver := servr.Post(url, parametros);

        except
          on e: Exception do
          begin
            Estado := 'Ocurrio un error al enviar la notificacion jarmich: ' + e.Message;
            TThread.Synchronize(nil,
              procedure
              begin
                fmain.AddLogMain(Estado);
              end);
            logControl('Ocurrio un error al enviar la notificacion jarmich: ' + e.Message);
          end;
        end;
      finally
        if Assigned(servr) then
          FreeAndnil(servr);
        if Assigned(parametros) then
          FreeAndNil(parametros);
      end;
    end);
  mh.FreeOnTerminate := true;
  mh.Start;
end;

function TFmain.setConfiguracionJarmich(master, registro: string; crear: Boolean; valor, comentario: string): string;
var
  base: TSQLConnection;
  q1: TSQLQuery;
begin
  try
    q1 := TSQLQuery.Create(self);

    if tnsNames.obteneryconectar('JARMICH', base) then
    begin
      q1.SQLConnection := base;
    end
    else
    begin
      AddLogMain('No se puede conectar a la base JARMICH: ' + tnsnames.error);
      exit;
    end;

    try
      Result := '';

      q1.close;
      q1.sql.Clear;
      q1.sql.Add('Select conf_valor from tconfiguracionv2 where conf_master=''' + master + ''' and conf_registro=''' + registro + '''');

      try
        q1.Open;

        if q1.IsEmpty then
        begin
          if crear then
          begin
            q1.close;
            q1.SQL.Clear;
            q1.sql.add('INSERT INTO TCONFIGURACIONV2 (conf_master,conf_registro,conf_comentario,conf_valor)');
            q1.sql.add('VALUES(''' + master + ''',''' + registro + ''',''' + comentario + ''',''' + valor + ''')');

            try
              q1.ExecSQL;
            except
              on e: Exception do
              begin
                AddLogMain('Error al crear el registro de configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message);
              end;
            end;
            Result := valor;
          end;
        end
        else
        begin
          q1.close;
          q1.SQL.Clear;
          q1.sql.add('UPDATE TCONFIGURACIONV2 SET CONF_VALOR=''' + valor + ''' where conf_master=''' + master + ''' and conf_registro=''' + registro + '''');

          try
            q1.ExecSQL;
          except
            on e: Exception do
            begin
              AddLogMain('Error al actualizar el registro de configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message);
            end;
          end;
          Result := valor;
        end;

      except
        on e: exception do
        begin
          AddLogMain('Error al buscar el valor de la configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message);
        end;
      end;

      base.CloseDataSets;
      base.Close;
      q1.close;
    except
      on e: exception do
      begin
        AddLogMain('Error al obtener configuraciones: ' + registro + ' ' + #13 + e.Message);
      end;
    end;

  finally
    if assigned(base) then
      FreeAndNil(base);

    FreeAndNil(q1);
  end;

end;

function TFmain.sincronizarKevento: boolean;
var
  mh: TThread;
begin
  mh := TThread.CreateAnonymousThread(
    procedure
    var
      SQLQuery: TSQLQuery;
      JSONArr: TJSONArray;
      JSONObj: TJSONObject;
      base: Tsqlconnection;
      host: string;
      parametros: TStringList;
      conex: Tidhttp;
      respuesta: string;
      error: string;

      JSONArray: TJSONArray;
      Estado, Valor: string;
      fechapivote: string;

      FechaDT: TDateTime;
      FS: TFormatSettings;

    begin
      SQLQuery := nil;
      JSONArr := nil;
      parametros := nil;
      conex := nil;
      base := nil;
               // Preparar consulta (solo ejemplo, podrías filtrar por fecha o estatus)
      try
        SQLQuery := TSQLQuery.Create(nil);

        try
          fmain.tnsnames.obteneryconectar('KEY', base);
          SQLQuery.SQLConnection := base;

          fechapivote := fmain.configuracionJarmich('KEVENTO', 'ULTIMA_FECHA', true, '''', 'Ultima fecha sincronizada');

          FS := TFormatSettings.Create;
          FS.DateSeparator := '-';
          FS.TimeSeparator := ':';
          FS.ShortDateFormat := 'yyyy-mm-dd';
          FS.LongTimeFormat := 'hh:nn:ss';

          FechaDT := StrToDateTimeDef(fechapivote, Now - 1, FS);

          if fechapivote = '' then
            SQLQuery.SQL.Text := 'SELECT first 50 * FROM KEVENTO order by KEV_FECHA'
          else
          begin
            SQLQuery.SQL.Text := Format('SELECT first 50 * FROM KEVENTO where KEV_FECHA > ''%s'' order by KEV_FECHA', [FormatDateTime('yyyy-mm-dd hh:nn:ss', FechaDT)]);
          end;

          fmain.AddLogMain(SQLQuery.SQL.Text);
          try
            SQLQuery.Open;
          except
            on e: exception do
            begin
              fmain.AddLogMain('Error al buscar los eventos para sincronizar: ' + SQLQuery.SQL.text + ' Mensaje del Sistema: ' + e.Message);
            end;
          end;

                         //Crear JSON
          JSONArr := TJSONArray.Create;

          try
            while not SQLQuery.Eof do
            begin
              JSONObj := TJSONObject.Create;
              JSONObj.AddPair('KEV_FECHA', formatdatetime('yyyy-mm-dd hh:nn:ss', SQLQuery.FieldByName('KEV_FECHA').AsDateTime));
              fechapivote := formatdatetime('yyyy-mm-dd hh:nn:ss', SQLQuery.FieldByName('KEV_FECHA').AsDateTime);
              JSONObj.AddPair('KEV_REGISTRO', SQLQuery.FieldByName('KEV_REGISTRO').AsString);
              JSONObj.AddPair('KEV_USUARIO', SQLQuery.FieldByName('KEV_USUARIO').AsString);
              JSONObj.AddPair('KEV_MODULO', SQLQuery.FieldByName('KEV_MODULO').AsString);
              JSONObj.AddPair('KEV_TIPO', SQLQuery.FieldByName('KEV_TIPO').AsString);
              JSONObj.AddPair('KEV_DETALLE', SQLQuery.FieldByName('KEV_DETALLE').AsString);
              JSONObj.AddPair('KEV_DATO', SQLQuery.FieldByName('KEV_DATO').AsString);
              JSONArr.AddElement(JSONObj);
              SQLQuery.Next;
            end;

            if Assigned(JSONArr) and (JSONArr.Count > 0) then
            begin
              host := 'http://ramomichelle.com:97/gastos/kevento/sincrokevento.php';
              parametros := TStringList.create;
              conex := TIdHTTP.Create(nil);

              try
                parametros.Add('SITIO=' + fmain.configuracion.sitio);
                parametros.Add('JSON=' + JSONArr.ToJson);

                respuesta := conex.Post(host, parametros);

                JSONArray := TJSONObject.ParseJSONValue(respuesta) as TJSONArray;

                try
                  if (JSONArray <> nil) and (JSONArray.Count > 0) then
                  begin
                    JSONObj := JSONArray.Items[0] as TJSONObject;
                    Estado := JSONObj.GetValue<string>('ESTADO');
                    Valor := JSONObj.GetValue<string>('VALOR');

                    if Estado = 'ERROR' then
                      fmain.addlogmain('Estado: ' + Estado + sLineBreak + 'Mensaje: ' + Valor)
                    else
                    begin
                      fmain.setConfiguracionJarmich('KEVENTO', 'ULTIMA_FECHA', false, fechapivote, '');
                    end;
                  end
                  else
                    fmain.AddLogMain('JSON vacío o mal formado.');
                finally
                  JSONArray.Free;
                end;
              except
                on e: exception do
                begin
                  error := 'Ocurrio un error al conectar con el servidor: ' + e.message;
                  fmain.addLogmain(error);
                end;
              end;
            end;

          except
            on e: exception do
            begin
              error := 'Error al sincronizar KEVENTO ' + e.Message;
              addlogmain(error);
            end;
          end;
        finally
          if Assigned(parametros) then
            FreeAndNil(parametros);
          if Assigned(conex) then
            FreeAndNil(conex);
          if Assigned(base) then
          begin
            base.CloseDataSets;
            base.Close;
            FreeAndNil(base);
          end;
          if Assigned(SQLQuery) then
          begin
            SQLQuery.Close;
            FreeAndNil(SQLQuery);
          end;

        end;

      finally

        if Assigned(JSONArr) then
          JSONArr.Free;
      end;

      TThread.Synchronize(nil,
        procedure
        begin
          fmain.AddLogHilos('Terminando hilo ' + 'THKEVENTO');
          fmain.hiloTerminado('THKEVENTO', incSecond(now, 40), 10);
        end);

    end);
  mh.FreeOnTerminate := true;
  mh.Start;

end;

procedure TFmain.slog(proceso, evento: string);
var
  base: TSQLConnection;
  q1: TSQLQuery;
  seguir: Boolean;
begin
  base := nil;
  q1 := nil;
  try
    q1 := TSQLQuery.Create(self);

    if tnsNames.obteneryconectar('JARMICH', base) then
    begin
      q1.SQLConnection := base;
    end
    else
    begin
      addlogmain('Error al conectar con JARMICH: ' + tnsnames.error);
      exit;
    end;

    try
      q1.close;
      q1.sql.Clear;
      q1.sql.Add('INSERT INTO TLOG (LOG_ID,LOG_PROCESO,LOG_EVENTO)');
      q1.SQL.Add('VALUES ((SELECT NEXT VALUE FOR TLOG_LOG_ID_GEN FROM RDB$DATABASE),''' + proceso + ''',''' + evento + ''')');
      q1.ExecSQL;
    except
      on e: exception do
      begin
        addLogMain('Error al insertar en log: ' + e.Message);
      end;
    end;
  finally
    // NO liberar base - es gestionada por tnsNames
    if assigned(base) then
      base.CloseDataSets;

    if Assigned(q1) then
      freeAndNil(q1);

  end;
end;

procedure TFmain.tablaAbasto;
var
  base: TSQLConnection;
  q1: TSQLQuery;
begin
  base := nil;
  q1 := nil;
  try
    q1 := TSQLQuery.Create(self);

    if tnsNames.obteneryconectar('JARMICH', base) then
    begin
      q1.SQLConnection := base;
    end
    else
    begin
      addlogmain('Error al obtener la conexion con jarmich: ' + tnsnames.error);
      exit;
    end;

    q1.Close;
    q1.SQL.Clear;
    q1.SQL.Add('SELECT RDB$RELATION_NAME FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = ''TJM_JSON_TEMP'' AND RDB$SYSTEM_FLAG = 0');

    try
      q1.Open;

      if q1.IsEmpty then
      begin
        q1.Close;
        q1.SQL.Clear;
        q1.SQL.Add('CREATE TABLE TJM_JSON_TEMP (' + 'JMJT_ID INTEGER NOT NULL,' + 'JMJT_FECHAHORA TIMESTAMP DEFAULT CURRENT_TIMESTAMP,' + 'JMJT_JSON BLOB SUB_TYPE 1 SEGMENT SIZE 30,' + 'JMJT_ESTADO VARCHAR(1) CHARACTER SET NONE DEFAULT ''P'',' + 'JMJT_JSON_ERRORES BLOB SUB_TYPE 1 SEGMENT SIZE 30,' + 'PRIMARY KEY (JMJT_ID))');
        try
          q1.ExecSQL;

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('CREATE INDEX IDX_JMJT_ESTADO ON TJM_JSON_TEMP (JMJT_ESTADO)');
          q1.ExecSQL;

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('CREATE INDEX IDX_JMJT_FECHAHORA ON TJM_JSON_TEMP (JMJT_FECHAHORA)');
          q1.ExecSQL;

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('CREATE INDEX IDX_JMJT_EDO_FCH ON TJM_JSON_TEMP (JMJT_ESTADO,JMJT_FECHAHORA)');
          q1.ExecSQL;

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('CREATE INDEX IDX_JMJT_ESTADO_ID ON TJM_JSON_TEMP (JMJT_ESTADO,JMJT_ID)');
          q1.ExecSQL;

        except
          on e: exception do
          begin
            addLogMain('Error al crerar la tabla TJM_JSON_TEMP: ' + e.Message);
          end;
        end;
      end
      else
      begin
        addLogMain('La tabla TJM_JSON_TEMP ya existe');
      end;
    except
      on e: exception do
      begin
      end;
    end;

    if Assigned(base) then
    begin
      base.CloseDataSets;
      base.Close;
    end;
    if Assigned(q1) then
      q1.close;
  finally
    if assigned(base) then
      freeAndnil(base);

    if Assigned(q1) then
      freeAndNil(q1);
  end;

end;

procedure TFmain.tablaConfiguracion;
var
  base: TSQLConnection;
  q1: TSQLQuery;
begin
  try
    q1 := TSQLQuery.Create(self);
    if tnsNames.obteneryconectar('JARMICH', base) then
    begin
      q1.SQLConnection := base;
    end
    else
    begin
      addlogmain('Error al obtener la conexion con jarmich: ' + tnsnames.error);
      exit;
    end;

    q1.close;
    q1.sql.Clear;
    q1.sql.Add('CREATE TABLE TCONFIGURACIONV2 (');
    q1.sql.Add('    CONF_MASTER VARCHAR (20) CHARACTER SET NONE NOT NULL COLLATE NONE,');
    q1.sql.Add('    CONF_REGISTRO VARCHAR (30) CHARACTER SET NONE NOT NULL COLLATE NONE,');
    q1.sql.Add('    CONF_COMENTARIO VARCHAR (50) CHARACTER SET NONE NOT NULL COLLATE NONE,');
    q1.sql.Add('    CONF_VALOR VARCHAR (100) CHARACTER SET NONE NOT NULL COLLATE NONE,');
    q1.sql.Add('    CONF_BLOB BLOB sub_type 0 segment size 512);');

    try
      q1.ExecSQL;

      q1.Close;
      q1.SQL.Clear;
      q1.SQL.Add('ALTER TABLE TCONFIGURACIONV2 ADD CONSTRAINT PK_TCONFIGURACIONV2 PRIMARY KEY (CONF_MASTER, CONF_REGISTRO)');
      try
        q1.ExecSQL;
      except
        on e: exception do
        begin
          addlogmain('Error creando llave primaria ' + e.Message);
        end;
      end
    except
      on e: exception do
      begin
        addlogmain('Error creando tabla tconfiguracion: ' + e.Message);
      end;
    end;

    base.CloseDataSets;
    base.Close;
    q1.close;

  finally
    if assigned(base) then
      FreeAndNil(base);

    FreeAndNil(q1);
  end;
end;

procedure TFmain.THilosTimer(Sender: TObject);
var
  i: integer;
  Hilo: Ttarea;
  actividad: string;
  cambioEstado: boolean;
begin
  logcontrol('Inicia proceso gestion de hilos');

  configuracion.habilitado := ConfiguracionJarmich('JARMICH', 'HABILITAR_JARMICH', true, 'SI', 'El jarmich esta operativo') = 'SI';

  // DETECTAR CAMBIO DE ESTADO
  cambioEstado := (configuracion.habilitado <> estadoAnteriorHabilitado);

  try
    thilos.Enabled := false;

    // Si cambió de habilitado a deshabilitado
    if cambioEstado and not configuracion.habilitado then
    begin
      detenerTodosLosHilos;
      estadoAnteriorHabilitado := False;
    end;

    // Si cambió de deshabilitado a habilitado
    if cambioEstado and configuracion.habilitado then
    begin
      reiniciarHilos;
      estadoAnteriorHabilitado := True;
    end;

    if not configuracion.habilitado then begin
         notificarActividadj('OK', 'Hilos Deternidos', version);
    end
    else begin
         try

           addLogHilos('Ciclo Hilos');
           monitorearHilos;
           logcontrol('Monitoreo de hilos');

           setConfiguracionJarmich('JARMICH', 'ULTIMA_INTERACCION', true, formatDateTime('dd/mm/yyyy hh:nn:ss', now), '');
           logcontrol('Ultima interaccion actualizada');

           actividad := 'Inicnando';

                          //Buscar hilos bloqueados
                          {addLogHilos('Buscando hilos colgados');
                          for i := 0 to hilos.Count - 1 do begin
                               hilo:=hilos[i];
                               if hilo.EnEjecucion then begin
                                    if now >=hilo.TimeOut then begin
                                         addLogHilos(hilo.clase+' ha superado el tiempo de espera, Terminando');
                                         hilo.Hilo.Terminate;
                                         addLogHilos('Esperando finalizacion');
                                         hilo.Hilo.WaitFor;
                                         addLogHilos('Finalizado');
                                         TInterlocked.Decrement(control.hilosActivos);
                                    end;
                               end;
                          end;
                          }

           addLogHilos('Cargando configuracion de hilos ');
           logcontrol('Cargando configuracion actual de cada hilos');

           for i := 0 to hilos.Count - 1 do
           begin
             Hilo := hilos[i];
             Hilo.activo := configuracionJArmich(Hilo.nombre, 'ACTIVO', true, 'SI', 'El hilo se puede ejecutar') = 'SI';
             Hilo.intervalo := getConfigNumber(Hilo.nombre, 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
             Hilo.timeout := getConfigNumber(Hilo.nombre, 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');
             hilos[i] := Hilo;
           end;
           logcontrol('Termina carga de configuracion de cada hilo');

           actividad := 'Cargando configuracion hilos';

                    //Buscar hilo para ejecucion
           logcontrol('Inicia ciclo procesamiento de cada hilo');
           for i := 0 to hilos.Count - 1 do
           begin
             Hilo := hilos[i];

             actividad := 'Alertas';
             try
               if (Hilo.clase = 'THAlertas') and (Hilo.activo) then
               begin
                 logcontrol('Hilo Alertas');

                 if not Hilo.EnEjecucion then
                 begin
                   if now >= Hilo.ProximaEjecucion then
                   begin
                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloalerta := THAlertas.Create(true);
                       hiloalerta.FreeOnTerminate := true;
                       hiloAlerta.url_notifica := configuracion.EstadoJArmich.url;
                       hiloAlerta.puerto_notifica := configuracion.EstadoJArmich.port;
                       hiloAlerta.carpeta_notifica := configuracion.EstadoJArmich.folder;
                       hiloalerta.conexiones := Tnsnames;
                       hiloalerta.sitio := configuracion.sitio;
                       hiloalerta.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
                 addLogHilos('Hilo de Alertas Creado');
               end;
             except
               on e: exception do
               begin
                 addLogHilos('Error al crear el hilo de ALERTAS');
                 logcontrol('Error en hilo alertas: ' + e.Message);
               end;
             end;
             actividad := 'Fin Alertas';

             try
               if (Hilo.clase = 'THKEVENTO') and (Hilo.activo) then
               begin
                 logcontrol('Hilo Eventos');

                 if not Hilo.EnEjecucion then
                 begin
                   if now >= Hilo.ProximaEjecucion then
                   begin
                     if control.hilosActivos <= control.maxHilos then
                     begin

                       sincronizarKevento;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
                 addLogHilos('Hilo de Alertas Creado');
               end;
             except
               on e: exception do
               begin
                 addLogHilos('Error al crear el hilo de ALERTAS');
                 logcontrol('Error en hilo alertas: ' + e.Message);
               end;
             end;

             try
               if (Hilo.clase = 'THTickets') and (Hilo.activo) then
               begin
                 logcontrol('Hillo Tickets');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloTickets := THTickets.Create(true);
                       hiloTickets.FreeOnTerminate := true;
                       hiloTickets.url_notifica := configuracion.EstadoJArmich.url;
                       hiloTickets.puerto_notifica := configuracion.EstadoJArmich.port;
                       hiloTickets.carpeta_notifica := configuracion.EstadoJArmich.folder;
                       hiloTickets.noti_sitio := configuracion.sitio;
                       hilotickets.noti_dominio := 'MICHELLE';

                       hiloTickets.conexionestk := Tnsnames;
                       hiloTickets.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: Exception do
               begin
                 logcontrol('Error en la gestion de hilo de Tickets: ' + e.Message);
               end;
             end;

             actividad := 'Fin Tickets';

             try
               if (Hilo.clase = 'THRankingHoy') and (Hilo.activo) then
               begin

                 logControl('Hilo Posciones hoy');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloRankingHoy := THRankingHoy.Create(true);
                       hiloRankingHoy.FreeOnTerminate := true;
                       hiloRankingHoy.conexiones := Tnsnames;
                       hiloRankingHoy.sitio := configuracion.sitio;
                       hiloRankingHoy.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Posiciones hoy: ' + e.Message);
               end;
             end;
             actividad := 'Fin actividades hoy';

             try
               if (Hilo.clase = 'THRanking') and (Hilo.activo) then
               begin

                 logControl('Hilo Olimpiadas');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloRanking := THRanking.Create(true);
                       hiloRanking.FreeOnTerminate := true;
                       hiloRanking.conexiones := Tnsnames;
                       hiloRanking.sitio := configuracion.sitio;
                       hiloRanking.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Olimpiadas: ' + e.Message);
               end;
             end;

             actividad := 'Fin Olimpiadas';

             try
               if (Hilo.clase = 'TTAcumulados') and (Hilo.activo) then
               begin

                 logControl('Hilo Acumulados');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloAcumulado := TTAcumulados.Create(true);
                       hiloAcumulado.FreeOnTerminate := true;
                       hiloAcumulado.conexiones := Tnsnames;
                       hiloacumulado.noti_sitio := configuracion.sitio;
                       hiloAcumulado.url_actividad := configuracion.EstadoJArmich.url;
                       hiloAcumulado.puerto_actividad := configuracion.EstadoJArmich.port;
                       hiloAcumulado.carpeta_actividad := configuracion.EstadoJArmich.folder;
                       hiloAcumulado.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de acumulados: ' + e.Message);
               end;
             end;
             actividad := 'Fin Acumlados';

                               //Sincronizaion de acumulados
             try
               if (Hilo.clase = 'TTSincronizacion') and (Hilo.activo) then
               begin

                 logControl('Hilo Sincronizacion');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloSincro := TTSincronizacion.Create(true);
                       hiloSincro.FreeOnTerminate := true;
                       hiloSincro.conexiones := Tnsnames;
                       hilosincro.urlActividad := configuracion.EstadoJArmich.url;
                       hilosincro.puertoActividad := configuracion.EstadoJArmich.port;
                       hiloSincro.carpetaActividad := configuracion.EstadoJArmich.folder;
                       hiloSincro.noti_sitio := configuracion.sitio;
                       hiloSincro.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Sincronizacion: ' + e.Message);
               end;
             end;

             try
               if (Hilo.clase = 'TTSincronizacionAcumEgr') and (Hilo.activo) then
               begin

                 logControl('Hilo Sincronizacion');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloSincroAcumEgr := TTSincronizacionAcumEgr.Create(true);
                       hiloSincroAcumEgr.FreeOnTerminate := true;
                       hiloSincroAcumEgr.conexionesEGR := Tnsnames;
                       hiloSincroAcumEgr.urlActividad := configuracion.EstadoJArmich.url;
                       hiloSincroAcumEgr.puertoActividad := configuracion.EstadoJArmich.port;
                       hiloSincroAcumEgr.carpetaActividad := configuracion.EstadoJArmich.folder;
                       hiloSincroAcumEgr.noti_sitio := configuracion.sitio;
                       hiloSincroAcumEgr.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Sincronizacion: ' + e.Message);
               end;
             end;

             actividad := 'Fin de Sincronizacion';

                               //Sincronizaion proceso de cierre
             try
               if (Hilo.clase = 'TTProcesosCierre') and (Hilo.activo) then
               begin

                 logControl('Hilo Cierres');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloCierres := TTProcesosCierre.Create(true);
                       hiloCierres.FreeOnTerminate := true;
                       hiloCierres.conexiones := Tnsnames;
                       hilocierres.realizarProspeccion := true;
                       hiloCierres.url := configuracion.EstadoJArmich.url;
                       hiloCierres.puerto := configuracion.EstadoJArmich.port;
                       hiloCierres.carpeta := configuracion.EstadoJArmich.folder;
                       hiloCierres.noti_sitio := configuracion.sitio;
                       hiloCierres.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Procesos de cierre: ' + e.Message);
               end;
             end;
             actividad := 'Fin Procesos de Cierre';

                               //Sincronizaion proceso de Resurtido
             try
               if (Hilo.clase = 'TTResurtido') and (Hilo.activo) then
               begin
                 logControl('Hilo Resurtido');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin

                       hiloDistribucion := TTResurtido.Create(true);
                       hiloDistribucion.FreeOnTerminate := true;
                       hiloDistribucion.conexiones := Tnsnames;
                       hiloDistribucion.urlactividad := configuracion.EstadoJArmich.url;
                       hiloDistribucion.puertoactividad := configuracion.EstadoJArmich.port;
                       hiloDistribucion.carpetaactividad := configuracion.EstadoJArmich.folder;
                       hiloDistribucion.noti_sitio := configuracion.sitio;
                       hiloDistribucion.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Resurtido: ' + e.Message);
               end;
             end;
             actividad := 'Fin Resurtido';

                               //Sincronizaion proceso de Egresos
             try
               if (Hilo.clase = 'TTSincronizacionEgresos') and (Hilo.activo) then
               begin

                 logControl('Hilo Egresos');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin

                       hiloEgresos := TTSincronizacionEgresos.Create(true);
                       hiloEgresos.FreeOnTerminate := true;
                       hiloEgresos.conexiones := Tnsnames;
                       hiloEgresos.noti_sitio := configuracion.sitio;
                       hiloEgresos.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Egresos: ' + e.Message);
               end;
             end;
             actividad := 'Fin Egresos';

                               //Camara de conteo
             try
               if (Hilo.clase = 'TCamaraConteo') and (Hilo.activo) then
               begin

                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin

                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Contgeo: ' + e.Message);
               end;
             end;
             actividad := 'Fin Camara';

                               //Pagos
             try
               if (Hilo.clase = 'THPagos') and (Hilo.activo) then
               begin
                 logControl('Hilo Documentosm de pago');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin

                       hiloPagos := THPagos.Create(true);
                       hiloPagos.FreeOnTerminate := true;
                       hiloPagos.conexiones := Tnsnames;
                       hiloPagos.sitio := configuracion.sitio;
                       hiloPagos.start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Documentos de pago: ' + e.Message);
               end;
             end;
             actividad := 'Fin Pagos';


                               //hiloCampania
             try
               if (Hilo.clase = 'THCampania') and (Hilo.activo) then
               begin

                 logControl('Hilo Campañas');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin

                       hiloCampania := THCampania.Create(true);
                       hiloCampania.FreeOnTerminate := true;
                       hiloCampania.conexiones := Tnsnames;
                       hiloCampania.sitio := configuracion.sitio;
                       hiloCampania.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de Campañas: ' + e.Message);
               end;
             end;
             actividad := 'Fin Campanias';

                               //Sincronizaion de  Abasto
             try
               if (Hilo.clase = 'TSincroAbasto') and (Hilo.activo) then
               begin

                 logControl('Hilo Abasto');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloAbasto := TSincroAbasto.Create(true);
                       hiloAbasto.FreeOnTerminate := true;
                       hiloAbasto.conexiones := Tnsnames;
                       hiloabasto.tipoSincro := configuracionJarmich('ABASTO', 'TIPO_SINCRO', true, 'PROCESAR', 'Tipo de Sincronizacion de abasto');
                       hiloAbasto.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de sincronizacion de Abasto: ' + e.Message);
               end;
             end;
             actividad := 'Fin Sincronizacion de Abasto';



                               //Sincronizaion de  Abasto
             try
               if (Hilo.clase = 'THAgente') and (Hilo.activo) then
               begin

                 logControl('Hilo Agente');
                 if not Hilo.EnEjecucion then
                 begin

                   if now >= Hilo.ProximaEjecucion then
                   begin

                     if control.hilosActivos <= control.maxHilos then
                     begin
                       hiloAgente := THAgente.Create(true);
                       hiloAgente.FreeOnTerminate := true;
                       hiloAgente.conexiones := Tnsnames;
                       hiloAgente.sitio:=configuracion.sitio;
                       hiloagente.ultimaCadenaCalculada:=cadenaLargaAgente;
                       hiloAgente.Start;

                       TInterlocked.Increment(control.hilosActivos);
                       Hilo.EnEjecucion := true;
                       Hilo.ProximaEjecucion := incSecond(now, Hilo.intervalo);
                       Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);

                       hilos[i] := Hilo;
                     end
                     else
                     begin
                       inc(Hilo.vecesEspera);
                       hilos[i] := Hilo;
                     end;
                   end;
                 end;
               end;
             except
               on e: exception do
               begin
                 logcontrol('Error en la gestion de hilo de sincronizacion de Agente: ' + e.Message);
               end;
             end;
             actividad := 'Fin Sincronizacion de Agente';




           end;
           logcontrol('Termina ciclo procesamiento de cada hilo');

           if now > configuracion.notificarActividad then
           begin
             notificarActividadj('OK', 'Proceso de Hilos Terminado', version);
             configuracion.notificarActividad := incMinute(now, 10);
           end;

           actividad := 'Notificar activiada';
           monitorearHilos;
         except
           on e: exception do
           begin
             addlogmain('Error en la gestion de hilos: Actividad: ' + actividad + ' - ' + e.Message);
           end;
         end;
    end;
  finally
    thilos.Enabled := true;
  end;
  logcontrol('Termina hilo gestion de hilos');

end;

function TFmain.sincronizarConteo(cadena: string): Boolean;
var
  conex: TIdHTTP;
  parametros: TStringList;
  host: string;
  respuesta: string;
  intentos: integer;

   //Revision de proceso para sincronizar los registros de conteo
begin
  Result := false;

  parametros := nil;
  conex := nil;
  try
    host := 'http://ramomichelle.com:97/gastos/sincroConteo.php';

    parametros := TStringList.create;
    conex := TIdHTTP.Create(nil);
    conex.ReadTimeout := 15000;

    try

      parametros.Add('JSON=' + cadena);

      intentos := 1;
      while intentos <= 15 do
      begin
        try
          respuesta := conex.Post(host, parametros);
          Break;
        except
          on e: exception do
          begin
            addLogmain('Error la subir sincronizacion de conteo: intento ' + IntToStr(intentos) + ' ' + e.Message);
            Inc(intentos);
          end;
        end;
      end;

      if intentos > 3 then
      begin
        addlogmain('Error al subir el tabla de conteo de datos');
      end;

      if respuesta <> 'OK' then
      begin
        Result := false;
        addlogmain(respuesta);
      end
      else
      begin
        Result := true;
      end;

    except
      on e: exception do
      begin
        Result := false;
        addlogmain('Error al sincronizar Conteo ' + e.Message);
      end;
    end;

  finally
    if Assigned(parametros) then
      FreeAndNil(parametros);
    if Assigned(conex) then
      FreeAndNil(conex);
  end;
end;

function TFmain.prepararSincroConteo: boolean;
var
  resp: string;
  q1, q2: TsqlQuery;
  seguir: Boolean;
  registro: tregconteo;
  sitio, serie, folio: string;
  database: TsqlConnection;
  pendientes: Boolean;
  JsonArticulos: TJSONArray;
  JsonElement: TjsonObject;
  mensaje: string;
begin
  q1 := nil;
  q2 := nil;
  database := nil;
  JsonArticulos := nil;
  try
    q1 := TsqlQuery.Create(nil);
    q2 := TsqlQuery.Create(nil);

    JsonArticulos := TJSONArray.Create;

    if tnsNames.obteneryconectar('JARMICH', database) then
    begin
      q1.SQLConnection := database;
      q2.SQLConnection := database;
    end
    else
    begin
      addLogMain('Error al conectar a la base SISTENA, esperando 30 segundos: ' + tnsNames.error);
      exit;
    end;

    try
      mensaje := 'INICIA SINCRONIZACION DE CONTEO';
      addLogMain(mensaje);

      seguir := true;

      pendientes := true;
      while pendientes do
      begin
        q1.Close;
        q1.SQL.Clear;
        q1.SQL.Add('SELECT first 500 * FROM TCONTEO_DATA WHERE CTDT_SINCRO=''NO''');

        try
          q1.open;
        except
          on e: exception do
          begin
            seguir := false;
            mensaje := 'Error al obtener la lista pendiente de conteo por sincronizar -' + e.Message;
            addLogmain(mensaje);
            break;
          end;
        end;

        while not q1.Eof and seguir do
        begin
          registro := default(TregConteo);
          registro.CTDT_DOMINIO := q1.fieldbyname('CTDT_DOMINIO').AsString;
          registro.CTDT_SITIO := q1.fieldbyname('CTDT_SITIO').AsString;
          registro.CTDT_HORA := formatdatetime('hh:00:00', q1.fieldbyname('CTDT_HORA').AsDateTime);
          registro.CTDT_FECHA := formatDateTime('yyyy-mm-dd', q1.fieldbyname('CTDT_FECHA').AsDateTime);
          registro.CTDT_ENTRAN_TOTAL := q1.fieldbyname('CTDT_ENTRAN_TOTAL').AsString;
          registro.CTDT_SALEN_TOTAL := q1.fieldbyname('CTDT_SALEN_TOTAL').AsString;
          registro.CTDT_DUPLICADOS := q1.fieldbyname('CTDT_DUPLICADOS').AsString;
          registro.CTDT_PASSING := q1.fieldbyname('CTDT_PASSING').AsString;
          registro.CTDT_GENDER_UNKNOW := q1.fieldbyname('CTDT_GENDER_UNKNOW').AsString;
          registro.CTDT_GENDER_MALE := q1.fieldbyname('CTDT_GENDER_MALE').AsString;
          registro.CTDT_GENDER_FEMALE := q1.fieldbyname('CTDT_GENDER_FEMALE').AsString;
          registro.CTDT_MASK_UNKNOW := q1.fieldbyname('CTDT_MASK_UNKNOW').AsString;
          registro.CTDT_MASK_YES := q1.fieldbyname('CTDT_MASK_YES').AsString;
          registro.CTDT_MASK_NO := q1.fieldbyname('CTDT_MASK_NO').AsString;
          registro.CTDT_AGE_UNKNOW := q1.fieldbyname('CTDT_AGE_UNKNOW').AsString;
          registro.CTDT_AGE_KID := q1.fieldbyname('CTDT_AGE_KID').AsString;
          registro.CTDT_AGE_CHILD := q1.fieldbyname('CTDT_AGE_CHILD').AsString;
          registro.CTDT_AGE_TEENANGER := q1.fieldbyname('CTDT_AGE_TEENANGER').AsString;
          registro.CTDT_AGE_YOUNG := q1.fieldbyname('CTDT_AGE_YOUNG').AsString;
          registro.CTDT_AGE_PRIME := q1.fieldbyname('CTDT_AGE_PRIME').AsString;
          registro.CTDT_AGE_MIDDLE := q1.fieldbyname('CTDT_AGE_MIDDLE').AsString;
          registro.CTDT_AGE_MIDDLEAGED := q1.fieldbyname('CTDT_AGE_MIDDLEAGED').AsString;
          registro.CTDT_AGE_OLD := q1.fieldbyname('CTDT_AGE_OLD').AsString;
          registro.CTDT_GLASS_UNKNOW := q1.fieldbyname('CTDT_GLASS_UNKNOW').AsString;
          registro.CTDT_GLASS_YES := q1.fieldbyname('CTDT_GLASS_YES').AsString;
          registro.CTDT_GLASS_NO := q1.fieldbyname('CTDT_GLASS_NO').AsString;
          registro.CTDT_PROMEDIO_ENTRADA := formatfloat('0.00', q1.fieldbyname('CTDT_PROMEDIO_ENTRADA').Asfloat);
          registro.CTDT_VENTA := formatfloat('0.00', q1.fieldbyname('CTDT_VENTA').Asfloat);
          registro.CTDT_TICKETS := q1.fieldbyname('CTDT_TICKETS').AsString;
          registro.CTDT_TC_PROMEDIO := formatfloat('0.00', q1.fieldbyname('CTDT_TC_PROMEDIO').Asfloat);
          registro.CTDT_ARTICULOS := q1.fieldbyname('CTDT_ARTICULOS').AsString;
          registro.CTDT_PIEZAS := q1.fieldbyname('CTDT_PIEZAS').AsString;

          with registro do
          begin
            JsonElement := nil;
            JsonElement := TJSONObject.Create;

            with JsonElement do
            begin
              addpair('CTDT_DOMINIO', CTDT_DOMINIO);
              addpair('CTDT_SITIO', CTDT_SITIO);
              addpair('CTDT_HORA', CTDT_HORA);
              addpair('CTDT_FECHA', CTDT_FECHA);
              addpair('CTDT_ENTRAN_TOTAL', CTDT_ENTRAN_TOTAL);
              addpair('CTDT_SALEN_TOTAL', CTDT_SALEN_TOTAL);
              addpair('CTDT_DUPLICADOS', CTDT_DUPLICADOS);
              addpair('CTDT_PASSING', CTDT_PASSING);
              addpair('CTDT_GENDER_UNKNOW', CTDT_GENDER_UNKNOW);
              addpair('CTDT_GENDER_MALE', CTDT_GENDER_MALE);
              addpair('CTDT_GENDER_FEMALE', CTDT_GENDER_FEMALE);
              addpair('CTDT_MASK_UNKNOW', CTDT_MASK_UNKNOW);
              addpair('CTDT_MASK_YES', CTDT_MASK_YES);
              addpair('CTDT_MASK_NO', CTDT_MASK_NO);
              addpair('CTDT_AGE_UNKNOW', CTDT_AGE_UNKNOW);
              addpair('CTDT_AGE_KID', CTDT_AGE_KID);
              addpair('CTDT_AGE_CHILD', CTDT_AGE_CHILD);
              addpair('CTDT_AGE_TEENANGER', CTDT_AGE_TEENANGER);
              addpair('CTDT_AGE_YOUNG', CTDT_AGE_YOUNG);
              addpair('CTDT_AGE_PRIME', CTDT_AGE_PRIME);
              addpair('CTDT_AGE_MIDDLE', CTDT_AGE_MIDDLE);
              addpair('CTDT_AGE_MIDDLEAGED', CTDT_AGE_MIDDLEAGED);
              addpair('CTDT_AGE_OLD', CTDT_AGE_OLD);
              addpair('CTDT_GLASS_UNKNOW', CTDT_GLASS_UNKNOW);
              addpair('CTDT_GLASS_YES', CTDT_GLASS_YES);
              addpair('CTDT_GLASS_NO', CTDT_GLASS_NO);
              addpair('CTDT_PROMEDIO_ENTRADA', CTDT_PROMEDIO_ENTRADA);
              addpair('CTDT_VENTA', CTDT_VENTA);
              addpair('CTDT_TICKETS', CTDT_TICKETS);
              addpair('CTDT_TC_PROMEDIO', CTDT_TC_PROMEDIO);
              addpair('CTDT_ARTICULOS', CTDT_ARTICULOS);
              addpair('CTDT_PIEZAS', CTDT_PIEZAS);
            end;
            JsonArticulos.AddElement(JsonElement);

          end;
          q1.Next;
        end;
        JsonElement := nil;

        if sincronizarConteo(JsonArticulos.ToString) then
        begin
          q1.Close;
          q1.Open;

          while not q1.Eof do
          begin
            q2.Close;
            q2.sql.Clear;
            q2.SQL.Add('update tconteo_data set ctdt_sincro=''SI''');
            q2.SQL.Add('where ctdt_dominio=''' + q1.FieldByName('ctdt_dominio').AsString + ''' and ctdt_sitio=''' + q1.FieldByName('ctdt_sitio').AsString + ''' and ctdt_fecha=''' + formatdatetime('yyyy-mm-dd', q1.FieldByName('ctdt_fecha').AsDatetime) + ''' and ctdt_hora=''' + formatdatetime('hh:nn', q1.FieldByName('ctdt_hora').AsDatetime) + '''');

            try
              q2.ExecSQL;
            except
              on e: exception do
              begin
                mensaje := 'Error en al marcar los registros como sincronizados -' + e.Message;
                addLogmain(mensaje);
                break;
              end;
            end;
            q1.next;
          end;
        end;

        q1.Close;
        q1.SQL.Clear;
        q1.SQL.Add('SELECT * FROM TCONTEO_DATA WHERE CTDT_SINCRO=''NO''');

        try
          q1.open;
          if q1.IsEmpty then
            pendientes := false
          else
            pendientes := true

        except
          on e: exception do
          begin
            seguir := false;
            mensaje := 'Error al obtener la lista pendiente de conteo por sincronizar -' + e.Message;
            addLogmain(mensaje);
            break;
          end;
        end;

      end;

    except
      on e: exception do
      begin
        mensaje := 'Error en el proceso de sincronizacion de vonteo de datos -' + e.Message;
        addlogmain(mensaje);
      end;
    end;

    mensaje := 'TERMINAL SINCRONIZACION DE CONTEO';
    addlogmain(mensaje);
    if Assigned(q1) then
      q1.Close;
    if Assigned(q2) then
      q2.Close;
    if Assigned(database) then
    begin
      database.Close;
      database.CloseDataSets;
    end;

  finally

    if Assigned(q1) then
      freeandnil(q1);
    if Assigned(q2) then
      freeandnil(q2);

    if assigned(database) then
      freeandnil(database);
    if Assigned(JsonArticulos) then
      FreeAndNil(JsonArticulos);
  end;
end;

procedure TFmain.timerCamaraTimer(Sender: TObject);
begin
  configuracion.habilitado := ConfiguracionJarmich('JARMICH', 'HABILITAR_JARMICH', true, 'SI', 'El jarmich esta operativo') = 'SI';

  timerCamara.Enabled := false;

  if configuracion.habilitado then begin
       actualizarConteo;

       // Ejecutar en hilo anónimo para no bloquear la interfaz
       // FreeOnTerminate para que se libere automáticamente al terminar
       TThread.CreateAnonymousThread(procedure
       begin
         try
           prepararSincroConteo;
         except
           on E: Exception do
           begin
             // Sincronizar el log de errores con el thread principal
             TThread.Synchronize(nil, procedure
             begin
               addLogMain('Error en sincronización de conteo en hilo: ' + E.Message);
             end);
           end;
         end;
       end).Start;

       timerCamara.Interval := 180000;
  end;

  timerCamara.Enabled := true;

end;

procedure TFmain.TIniciarTimer(Sender: TObject);
var
  numeroStr: Integer;
  continuar: Boolean;
  Hilo: TTarea;
begin
  try
    cadenaLargaAgente:='';

    logControl('B1');
    tiniciar.Enabled := false;

    strHilos.Cells[0, 0] := 'Clase';
    strHilos.Cells[1, 0] := 'Nombre';
    strHilos.Cells[2, 0] := 'Intervalo (Seg.)';
    strHilos.Cells[3, 0] := 'TimeOut (Min.)';
    strHilos.Cells[4, 0] := 'Ejecucion';
    strHilos.Cells[5, 0] := 'Prox. Ejec.';
    strHilos.Cells[6, 0] := 'Prox. T.O.';
    strHilos.Cells[7, 0] := 'Activo';

    logControl('B2');

    Control := default(ThiloControl);

    addLogMain('Creando hilos');
    Hilos := nil;
    Hilos := TList<TTarea>.Create;

    Self.Caption := Self.Caption + ' - ' + GetBuildInfoAsString;
    addLogmain('Inicializando la configuracion');
    continuar := true;

    configuracion := default(Tconfiguracion);
    configuracion.EstadoJArmich := default(TEstadoJArmich);
    configuracion.directorio := ExtractFilePath(application.exename);

          //Armarconexiones TNSNMAES
    addLogMain('Validar el archivo de conexion TNSNAMES');
    continuar := crearConexiones;

    if continuar then
    begin

      tablaConfiguracion;
      tablaAbasto;

      // Crear tabla de cache para optimización de conteo si no existe
      addLogMain('Verificando tabla TCONTEO_CACHE');
      crearTablaCacheConteo;

      configuracion.EstadoJArmich.url := ConfiguracionJarmich('JARMICH', 'URL_ACTIVIDAD', true, 'ramomichelle.com', 'Url para informar el estado de jarmich');
      configuracion.EstadoJArmich.port := ConfiguracionJarmich('JARMICH', 'PUERTO_ACTIVIDAD', true, '93', 'Puerto para informar el estado de jarmich');
      configuracion.EstadoJArmich.folder := ConfiguracionJarmich('JARMICH', 'CARPETA_ACTIVIDAD', true, 'jarmich', 'Carpeta para informar el estado de jarmich');
      configuracion.activar_Guardian := ConfiguracionJarmich('JARMICH', 'ACTIVAR_GUARDIAN', true, 'SI', 'Activar el guardian de jarmich') = 'SI';
      configuracion.habilitado := ConfiguracionJarmich('JARMICH', 'HABILITAR_JARMICH', true, 'SI', 'El jarmich esta operativo') = 'SI';

      notificarActividadJ('OK', 'Conexiones creadas', GetBuildInfoAsString);

               //tablaConfiguracion;
      descargarguardian;

      configuracion.notificarActividad := now;

      AutoUpdate := TAutoActualizar.create(configuracion.directorio, archivo_conexiones, 'JARMICH');
      if not AutoUpdate.iniciar then
      begin
        AddLogMain('Error al iniciar el proceso de autoactualizacion: ' + #13 + autoUpdate.error);
        notificarActividadJ('ERROR', 'Error al crear el proceso de autoactualizacion', GetBuildInfoAsString);
      end
      else
      begin
        AddLogMain('AutoActualizador iniciado');
        tmrversion.Enabled := True;
      end;

      addlogmain('Conexiones creadas');

      timercamara.Enabled := true;

               //Creando configuraciones iniciales ******************************

      configuracion.sitio := buscarConfiguracion('PRINCIPAL', 'SITIO_LOCAL', false, '', '');

      notificarActividadJ('OK', 'Configuracion cargada', GetBuildInfoAsString);

      if configuracion.sitio = '' then
      begin
        addlogmain('Id de sitio no disponible');
        continuar := false;
      end;

               //Cargar configuracion de hilos
      if continuar and TryStrToInt(ConfiguracionJarmich('JARMICH', 'INTERVALO_HILOS', true, '20', 'Ciclo de validacion de hilos'), numeroStr) then
      begin
        control.intervalo := numeroStr;
      end
      else
      begin
        continuar := false;
        addLogMain('El valor de la configuracion de intervalo de hilos no es valida');
      end;

      if continuar and TryStrToInt(ConfiguracionJarmich('JARMICH', 'MAX_HILOS', true, '15', 'Numero maximo de hilos'), numeroStr) then
      begin
        control.maxHilos := numeroStr;
      end
      else
      begin
        continuar := false;
        addLogMain('El valor del numero maximo de hilos no es valida');
      end;

               //**********************************************************

      if continuar then
      begin
        addlogmain('Configuraciones iniciales cargadas');

                    //Creacion de los hilos
        addlogmain('Creando Hilos');

                    //Alertas
        try

          Hilo.clase := 'THAlertas';
          Hilo.nombre := 'ALERTAS';

          Hilo.intervalo := getConfigNumber('ALERTAS', 'INTERVALO', true, 20, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('ALERTAS', 'TIMEOUT', true, 10, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.activo := true;
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Alertas Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

        try
          Hilo := default(Ttarea);
          Hilo.clase := 'THKEVENTO';
          Hilo.nombre := 'KEVENTO';

          Hilo.intervalo := getConfigNumber('KEVENTO', 'INTERVALO', true, 20, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('KEVENTO', 'TIMEOUT', true, 10, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.activo := true;
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');
          addlogmain('Hilo de Alertas Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo de Eventos1' + e.Message);
          end;
        end;




                    //Tickets
        try
          Hilo.clase := 'THTickets';
          Hilo.nombre := 'TICKETS';

          Hilo.intervalo := getConfigNumber('ALERTAS', 'INTERVALO', true, 20, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('ALERTAS', 'TIMEOUT', true, 10, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.activo := true;
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Tickets Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Acumulados
        try
          Hilo.clase := 'TTAcumulados';
          Hilo.nombre := 'ACUMULADOS';

          Hilo.intervalo := getConfigNumber('ACUMULADOS', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('ACUMULADOS', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Sincronizacion
        try
          Hilo.clase := 'TTSincronizacion';
          Hilo.nombre := 'SINCRO';

          Hilo.intervalo := getConfigNumber('SINCRO', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('SINCRO', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');
          setConfiguracionJarmich(Hilo.nombre, 'ACTIVO', true, 'NO', 'El hilo puede ejecutarse');

          Hilo.EnEjecucion := false;
          Hilo.activo := false;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Sincronizacion Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Sincronizacion Acumulado Egresos
        try
          Hilo.clase := 'TTSincronizacionAcumEgr';
          Hilo.nombre := 'SINCROACUMEGR';

          Hilo.intervalo := getConfigNumber('SINCROACUMEGR', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('SINCROACUMEGR', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');
          setConfiguracionJarmich('SINCROACUMEGR', 'ACTIVO', true, 'NO', 'El hilo puede ejecutarse');

          Hilo.EnEjecucion := false;
          Hilo.activo := false;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Sincronizacion Acum CreadoCreado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo de sincronizacion de acumulados de egresos' + e.Message);
          end;
        end;


                           //Procesos de cierre
        try
          Hilo.clase := 'TTProcesosCierre';
          Hilo.nombre := 'CIERRE';

          Hilo.intervalo := getConfigNumber('CIERRE', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('CIERRE', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Cierre de Periodo
        try
          Hilo.clase := 'TTHilocierrePeriodo';
          Hilo.nombre := 'CIERREPERIODO';

          Hilo.intervalo := getConfigNumber('CIERREPERIODO', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('CIERREPERIODO', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Campanias
        try
          Hilo.clase := 'THCampania';
          Hilo.nombre := 'CAMPANIAS';

          Hilo.intervalo := getConfigNumber('CAMPANIAS', 'INTERVALO', true, 7200, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('CAMPANIAS', 'TIMEOUT', true, 10, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Documentos de Pago
        try
          Hilo.clase := 'THPagos';
          Hilo.nombre := 'PAGOS';

          Hilo.intervalo := getConfigNumber('PAGOS', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('PAGOS', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Ranking Hoy
        try
          Hilo.clase := 'THRankingHoy';
          Hilo.nombre := 'POSICIONESHOY';

          Hilo.intervalo := getConfigNumber('POSICIONESHOY', 'INTERVALO', true, 1800, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('POSICIONESHOY', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Ranking
        try
          Hilo.clase := 'THRanking';
          Hilo.nombre := 'OLIMPIADAS';

          Hilo.intervalo := getConfigNumber('OLIMPIADAS', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('OLIMPIADAS', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Egresos
        try
          Hilo.clase := 'TTSincronizacionEgresos';
          Hilo.nombre := 'EGRESOS';

          Hilo.intervalo := getConfigNumber('EGRESOS', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('EGRESOS', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Camara
        try
          Hilo.clase := 'TCamaraConteo';
          Hilo.nombre := 'CONTEO';

          Hilo.intervalo := getConfigNumber('CONTEO', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('CONTEO', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Distribucion
        try
          Hilo.clase := 'TTResurtido';
          Hilo.nombre := 'RESURTIDO';

          Hilo.intervalo := getConfigNumber('RESURTTIDO', 'INTERVALO', true, 7200, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('RESURTIDO', 'TIMEOUT', true, 30, 'Minutos de Espera si se ha bloqueado');

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo de Resurtido Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;

                           //Abasto
        try
          Hilo.clase := 'TSincroAbasto';
          Hilo.nombre := 'ABASTO';

          Hilo.intervalo := getConfigNumber('ABASTO', 'INTERVALO', true, 3600, 'Segundos entre ejecucion');
          Hilo.timeout := getConfigNumber('ABASTO', 'TIMEOUT', true, 20, 'Minutos de Espera si se ha bloqueado');
          Hilo.activo := configuracionJArmich(Hilo.nombre, 'ACTIVO', true, 'NO', 'El hilo se puede ejecutar') = 'ISI';

          Hilo.EnEjecucion := false;
          Hilo.activo := true;
          Hilo.ProximaEjecucion := now;
          Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
          Hilo.vecesEspera := 0;

          hilos.Add(Hilo);
          addlogmain('Hilo en cola');

          addlogmain('Hilo de Acumulados Creado');
        except
          on e: Exception do
          begin
            addLogmain('Error en la creacion del hilo Alertas' + e.Message);
          end;
        end;



        try
             Hilo := default(Ttarea);
             Hilo.clase := 'THAgente';
             Hilo.nombre := 'AGENTE';
             Hilo.intervalo := getConfigNumber('AGENTE', 'INTERVALO', true, 180, 'Segundos entre ejecucion');
             Hilo.timeout := getConfigNumber('AGENTE', 'TIMEOUT', true, 10, 'Minutos de Espera si se ha bloqueado');

             Hilo.EnEjecucion := false;
             Hilo.ProximaEjecucion := now;
             Hilo.ProximoTimeOut := incMinute(now, Hilo.timeout);
             Hilo.activo := true;
             Hilo.vecesEspera := 0;
             hilos.Add(Hilo);

             addlogmain('Hilo en cola');
             addlogmain('Hilo de Alertas Creado');
        except
             on e: Exception do begin
                  addLogmain('Error en la creacion del hilo de Agente' + e.Message);
             end;
        end;

      end;

      thilos.Interval := control.intervalo * 1000;
      thilos.Enabled := true;
    end
    else
    begin
      addlogMain('Error en el proceso de creacion de conexiones');
      notificarActividadJ('ERROR', 'No se pudo cargar Conexiones', GetBuildInfoAsString);
      tiniciar.Enabled := true;
    end;
    addLogmain('Termina Timer Inicial');
  except
    on e: Exception do
    begin
      tiniciar.Enabled := true;
      addLogmain('Error en el timer inicial: ' + e.Message);
    end;
  end;
  logControl('B FIN');

end;

procedure TFmain.tmrVersionTimer(Sender: TObject);
begin
  tmrVersion.Enabled := false;
  addlogmain('Validacion de version');

  if autoupdate <> nil then
  begin
    if AutoUpdate.versiondisponible then
    begin
      addlogmain('Actualizando...');
      shellExecute(0, nil, pchar(application.ExeName), '', nil, SW_SHOWNORMAL);
      application.Terminate;
    end
    else
      addlogmain('No hay versiones nuevas');
  end;

  tmrVersion.Enabled := true;
end;

procedure TFmain.TrayIcon1Click(Sender: TObject);
begin
  Application.ProcessMessages;
       //TrayIcon1.Visible := False;
  Show();
  WindowState := wsNormal;
  Application.BringToFront();
  Application.ProcessMessages
end;

procedure TFmain.TrayIcon1DblClick(Sender: TObject);
begin
  Application.ProcessMessages;
  TrayIcon1.Visible := False;
  Show();
  WindowState := wsNormal;
  Application.BringToFront();
  Application.ProcessMessages
end;

end.

