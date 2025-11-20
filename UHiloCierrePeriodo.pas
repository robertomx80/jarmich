unit UHiloCierrePeriodo;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,UTnsNames,Winapi.Messages,System.JSON,Vcl.Dialogs,Winapi.ShellAPI,
  Data.DBXJSONCommon
  ;

type
     TTHilocierrePeriodo = class(TThread)
     private
     { Private declarations }

          continuar:boolean;
//          errormsg:String;
          terminarEjecucion:Boolean;

          listacp:TStringList;
          error:string;


     public
          conexiones:TTnsNames;


          url_sincro,
          puerto_sincro,
          carpeta_sincro,
          noti_sitio:string;

          urlAcumula,
          puertoAcumula,
          carpetaAcumula:string;

          vedServidorFotos:string;

          database:TSQLConnection;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;

     protected
          //database:TSQLConnection;
           //database,
           database2:TSQLConnection;

           qt:TSQLQuery;


          procedure Execute; override;
  end;

     TLlave=record
         Columna:TstringList;
         Valor:TStringList;
     end;

implementation
uses umain;
{ Important: Methods and properties of objects in VCL can only be used in a
  method called using Synchronize, for example,

      Synchronize(UpdateCaption);

  and UpdateCaption could look like,

    procedure UThttp.UpdateCaption;
    begin
      Form1.Caption := 'Updated in a thread';
    end; }

{ UThttp }
var
     mensaje:string;


procedure TThilocierrePeriodo.Execute;
var
     continuar:Boolean;

     MiLlave:TStringList;

     tablas:TStringList;

     i,ia:Integer;
     j:Integer;


     Builder:TJSONObject;
     campos:TStringList;
     where:string;
     mywhere:string;
     parametros:TStringList;
     lllave,lcampo,lvalores:string;
     conex:TIdHTTP;
     ShortString:string;

     mh1:TThread;

     registros:Integer;

     readserver:string;

     host:string;
     actual:integer;
         s:string;
         espera:integer;

     seguir:Boolean;

         fecha:String;




function convertirEspacios(s: String): string;
var
    au:string;
    au1:UnicodeString;

begin
      au:='';
      while pos(' ',s)<> 0 do begin
           au:=au+copy(s,1,pos(' ',s)-1);
           delete(s,1,pos(' ',s));
           au:=au+'%20';
      end;
      au:=au+s;
      result:=au;

end;


function notificarActividad(estado,mensaje:String):Boolean;
var
    conex:TIdHTTP;
    parametros_n:TStringList;
    continuar:Boolean;
    host:string;

begin
     {
     try
           host:=url_sincro+':'+puerto_sincro+'/'+carpeta_sincro+'/notificaCierrePeriodo.php';
           parametros_n:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=2000;

           try
                parametros_n.Add('SITIO='+noti_sitio);
                parametros_n.Add('ESTADO='+estado);
                parametros_n.Add('MENSAJE='+mensaje);
                conex.Post(host,parametros_n);
           except
                on e:exception do begin
                     //showmessage(e.Message+' 1');
                     Error :='Error al notificar estado al servidor '+e.Message;
                end;
           end;

     finally
          FreeAndNil(parametros_n);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
      }
end;


begin
     try
           mensaje:='Inicia proceso de sincronizacion';
           notificarActividad('OK','Inicia proceso de validacion de cierre de periodo');
           Synchronize(informarestadoestado);

           urlAcumula:=fmain.configuracionJarmich('PERIODO','URL_PERIODO',True,'http://ramomichelle.com','Url para subir acumulados');
           puertoAcumula:=fmain.configuracionJarmich('PERIODO','PUERTO_PERIDO',True,'93','Puerto para acumulados');
           carpetaAcumula:=fmain.configuracionJarmich('PERIODO','CARPETA_PERIODO',True,'jarmich','Carpeta para acumulados');

           continuar:=True;
           terminarEjecucion:=false;
           error:='';

           tablas:=TStringList.Create;

                while continuar do begin
                     if conexiones.obteneryconectar('SISTEMA',database) then begin

                          qt:=TSQLQuery.Create(nil);
                          qt.SQLConnection:=database;

                          continuar:=False;

                     end
                     else begin
                          continuar:=true;
                          error:='Error al conectar a la base SISTEMA, esperando 30 segundos: '+conexiones.error;
                          notificarActividad('ERROR',error);
                          Synchronize(informarestadoestado);
                          Sleep(30000);
                     end;
                end;


           host:=vedServidorFotos+'getFechaCierre.php';
           parametros:=TStringList.create;
           parametros.clear;
           conex:=TIdHTTP.Create(nil);

           try
                parametros.Add('TIPO=T');
                parametros.Add('MASTER='+noti_sitio);
                parametros.Add('REGISTRO=Cierre.Periodo');
                readserver:=conex.Post(host,parametros);

                OutputDebugString(PChar(readserver));
                if Pos('OK',readserver)>0 then
                     seguir:=true;
           except
                on e:exception do begin
                     //showmessage(e.Message+' 1');
                     Error :='Error al obtener la fecha de cierre de periodo '+e.Message;
                     seguir:=false;
                end;
           end;

           if seguir then begin
                fecha:=readServer;
                delete(fecha,1,Pos('OK',fecha)+4);


                if fecha='' then seguir :=false;

                if seguir then begin
                     qt.Close;
                     qt.SQL.Clear;
                     qt.SQL.Add('SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_MASTER=(SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_REGISTRO=''SITIO_LOCAL'') AND CONF_REGISTRO=''Cierre.Periodo''');

                     try
                          qt.Open;
                          seguir:=true;
                     except
                          on e:exception do begin
                               error:='error al obtener la fecha de periodo de cierre local';
                               Synchronize(informarestadoestado);
                               seguir:=false;
                               OutputDebugString(PChar(e.Message));
                          end;

                     end;
                end;


           end;

           if seguir then begin
                if qt.IsEmpty or (fecha<>qt.FieldByName('CONF_VALOR').AsString) then begin
                     qt.Close;
                     qt.SQL.Clear;

                     qt.SQL.Add('UPDATE OR INSERT INTO TCONFIGURACION (CONF_MASTER,CONF_REGISTRO,CONF_VALOR,CONF_COMENTARIO)');
                     qt.SQL.Add('VALUES ((SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_REGISTRO=''SITIO_LOCAL''),''Cierre.Periodo'','''+fecha+''',''Descargado '+FormatDateTime('yyyy-mm-dd',now)+''')');
                     qt.SQL.Add('MATCHING(CONF_MASTER,CONF_REGISTRO)');
                     try
                         qt.ExecSQL;

                         host:=vedServidorFotos+'setFechaCierre.php';
                         parametros.clear;
                         conex:=TIdHTTP.Create(nil);
                         conex.ReadTimeout:=15000;

                         try
                              parametros.Add('TIPO=T');
                              parametros.Add('MASTER='+noti_sitio);
                              parametros.Add('REGISTRO=Cierre.Periodo');
                              readserver:=conex.Post(host,parametros);
                         except
                              on e:exception do begin
                                   error:='Error al marcar la fecha de cierre descargado en el servidor';
                                   Synchronize(informarestadoestado);
                                   seguir:=false;
                              end;
                         end;

                     except
                          on e:Exception do begin
                               seguir:=false;
                               error:='Error al marcar la fecha de cierre localmente';
                               Synchronize(informarestadoestado);
                          end;
                     end;
                end;
           end;

     except
          on e:EXception do begin
              error:='Error en la ejecucion del hilo de cierre de periodo: '+e.Message;
              Synchronize(informarestadoestado);
          end;
     end;

     if Assigned(parametros) then FreeAndNil(parametros);
     if Assigned(listacp) then FreeAndNil(listacp);

     if Assigned(database) then begin database.Close; database.CloseDataSets; end;

     if Assigned(qt) then qt.Close;

     if Assigned(database) then FreeAndNil(database);
     if Assigned(qt) then FreeAndNil(qt);
     conexiones:=nil;

     Synchronize(informarEstadoestado);
end;

procedure TTHilocierrePEriodo.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := error;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoPrincipal.Lines.Count > 1000 then
      Fmain.memoPrincipal.Clear;

    if localError <> '' then begin
      fmain.memoPrincipal.Lines.Add(FormatDateTime('DD/MM/YYYY hh:nn:ss', now));
      fmain.memoPrincipal.Lines.Add(localError);
      Fmain.memoPrincipal.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoPrincipal.Lines.Add(localMensaje);
      Fmain.memoPrincipal.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

end.
