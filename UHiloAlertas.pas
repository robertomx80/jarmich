unit UHiloAlertas;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,Utnsnames,Winapi.Messages,Vcl.Dialogs,dateUtils;

type
     THAlertas = class(TThread)
     private
     { Private declarations }

          errormsg:String;


     public
          conexiones:TTnsNames;
          sitio:String;

          comentario:String;
          mensajeal:string;

          url_notifica,
          puerto_notifica,
          carpeta_notifica:String;

          directorioApp:string;

          url_alertas,
          puerto_alertas,
          carpeta_alertas:String;

          mensajeCorto:string;
          mensajeLog:string;

          terminarEjecucion:Boolean;
          dominio:string;


          //statusb:TStatusbar;

          procedure InformarEstadoEstado;
          procedure escribirDebug(s:string);
          procedure logControlHilo(s:string);


     protected
          //database:TSQLConnection;
           database:TSQLConnection;
           th1,q1:TSQLQuery;

          procedure Execute; override;
  end;

implementation
uses umain,System.IOUtils;

procedure THAlertas.logControlHilo(s:string);
var
    writer:TStreamWriter;
    archivo:string;
    directorio:PWideChar;

    filevar:Text;

    modo:Word;

begin
     try
          directorio:=PWideChar(directorioApp+'LOGS\JARMICH\');

          if not DirectoryExists(directorio) then
               TDirectory.CreateDirectory(directorio);

          archivo:=directorio+'alertas.txt';

           Assign(filevar,archivo);

           if fileExists(archivo) then
                Append(filevar)
           else
                Rewrite(filevar);

           WriteLn(filevar,FormatDateTime('DD/mm/YYYY hh:nn:ss',now));
           WriteLn(filevar,s);
           WriteLn(filevar,'');

           CloseFile(filevar);

     except
           on e:Exception do begin
           end;
     end;

end;

procedure THAlertas.escribirDebug(s: string);
begin
    outputDebugString(PChar(s));
end;

procedure THAlertas.Execute;
var
     miconex:Tidhttp;
     seguir:Boolean;
     cancelado:Boolean;

     respuesta:string;
     direccion:string;
     i:integer;
     alertasencontradas:integer;

function convertirEspacios(s: String): string;
var
    au:string;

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

function notificarActividad(mensaje,aviso:String):Boolean;
{var
    conex:TIdHTTP;
    parametros:TStringList;
    continuar:Boolean;
    host,puerto,carpeta:string;
    }

begin
     {try
           host:=url_notifica;
           puerto:= puerto_notifica;
           carpeta:=carpeta_notifica;

           host:='http://'+host+':'+puerto+'/'+carpeta+'/notificaAlertas.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=10000;

           try
                parametros.Add('SITIO='+sitio);
                parametros.Add('MENSAJE='+mensaje);
                parametros.Add('AVISO='+aviso);
                conex.Post(host,parametros);
           except
                on e:exception do begin
                     ErrorMsg :='Error al notificar estado al servidor ALERTAS '+e.Message;
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
          OutputDebugString('HILOALERTAS-Liberacion - NotificarActividad');
     end;
     Synchronize(informarEstadoestado);
     }

end;

begin
     try
          miconex := nil;
          mensajecorto:='Iniciando hilo Alertas';
           Synchronize(informarEstadoestado);


           url_alertas:=fmain.configuracionJarmich('ALERTAS','URL_ALERTA',True,'http://ramomichelle.com','Url para estado de alertas');
           puerto_alertas:=fmain.configuracionJarmich('ALERTAS','PUERTO_ALERTA',True,'80','Puerto estado de alertas');
           carpeta_alertas:=fmain.configuracionJarmich('ALERTAS','CARPETA_ALERTA',True,'scom','Caperta de php de alertas');

           dominio:=fmain.configuracionJarmich('ALERTAS','DOMINIO',True,'MICHELLE','Propietario de alertas');

           logControlHilo('INICIANDO HILO');
           notificarActividad('OK','Inica proceso de Alertas');
           mensajecorto:='Inicnando Alertas';
           Synchronize(informarEstadoestado);

           cancelado:=false;

           miConex:=TIdHTTP.Create(nil);
           //miconex.ReadTimeout:=20000;

           //conexiones:=TTnsNames.create(configuracion.directorio,archivo_conexiones);

           mensajecorto:='Conectando';
           Synchronize(informarEstadoestado);

           seguir:=true;

           if conexiones.validar('DEFAULT','DEFAULT' )then begin

               if not conexiones.obteneryconectar('SISTEMA',database) then begin
                    seguir:=false;
                    errormsg:='Error al obtener conexion a la base SISTEMA: '+conexiones.error+ ' reintentar 15 segundos';
                    notificarActividad('ERROR',errormsg);
                    mensajecorto:=errormsg;
                    Synchronize(informarEstadoestado);
               end
               else begin

                    q1:=TSQLQuery.Create(nil);
                    th1:=TSQLQuery.Create(nil);

                    q1.SQLConnection:=database;
                    th1.SQLConnection:=database;

                    mensajecorto:='Conectado';
                    Synchronize(informarEstadoestado);

               end;
           end
           else begin
                //terminarEjecucion:=True;
                seguir:=false;
                errormsg:='Error al validar el archivo de conexion ALERTAS DETENIDAS: '+conexiones.error;
                mensajecorto:=errormsg;
                Synchronize(informarEstadoestado);
                notificarActividad('ERROR',errormsg);

           end;

           logControlHilo('Antes de iniciar ciclo');

          logControlHilo('Inicia ciclo');

          try

               th1.close;
               th1.sql.clear;
               th1.sql.add('SELECT * FROM TALERTAS WHERE ALER_RECIBIDA=''N'' ORDER BY ALER_FECHA,ALER_ID');

               alertasencontradas:=0;
               try
                    th1.open;
                    while not th1.Eof do begin
                         Inc(alertasencontradas);
                         th1.Next;
                    end;
                    th1.Close;
                    th1.Open;
               except
                    on e:Exception do begin
                         errormsg:='Error al obtener el registro de alertas por subir : '+e.Message+' '+th1.SQL.Text;
                         logControlHilo('Error en registro de alertas: '+e.Message);
                         notificarActividad('ERROR',errormsg);
                         Synchronize(informarestadoestado);
                         seguir:=false;
                    end;
               end;

               if seguir then begin
                    i:=1;

                    try
                         mensajecorto:='Subiendo: '+inttostr(alertasencontradas)+' alertas';
                         Synchronize(informarestadoestado);

                         logControlHilo('Inicia ciclo enviando alertas');
                         while (not th1.eof) do begin
                              respuesta:='';
                              direccion:=url_alertas+':'+puerto_alertas+'/'+carpeta_alertas+'/';
                              mensajeal:=convertirEspacios(th1.fieldbyname('aler_mensaje').asString);
                              direccion:=direccion+'nmensaje.php?id='+th1.fieldbyname('aler_id').asString+'&&sitio='+th1.fieldbyname('aler_sitio').asString+'&&tipo='+th1.fieldbyname('aler_tipo').asString+'&&fecha='+formatdatetime('YYYY-MM-DD',th1.fieldbyname('aler_fecha').asdatetime)+'&&hora='+formatdatetime('hh:nn:ss',th1.fieldbyname('aler_hora').asdatetime)+'&&propietario='+dominio+'&&mensaje='+mensajeal;
                              //direccion:=direccion+'nmensajejm.php?id='+th1.fieldbyname('aler_id').asString+'&&sitio=P0718&&tipo='+th1.fieldbyname('aler_tipo').asString+'&&fecha='+formatdatetime('YYYY-MM-DD',th1.fieldbyname('aler_fecha').asdatetime)+'&&hora='+formatdatetime('hh:nn:ss',th1.fieldbyname('aler_hora').asdatetime)+'&&propietario='+dominio+'&&mensaje='+mensaje;

                              try
                                   if mensajeal<>'' then begin
                                        try
                                             respuesta:=(miconex.Get(direccion));
                                             miconex.Disconnect;

                                              if Pos('OK',respuesta)>0 then begin
                                                   q1.close;
                                                   q1.sql.clear;
                                                   q1.sql.add('update talertas set aler_recibida=''S'' where aler_id='''+th1.fieldbyname('aler_id').asString+''' AND ALER_FECHA='''+formatdatetime('YYYY-MM-D',th1.fieldbyname('aler_fecha').asDatetime)+'''');
                                                   try
                                                        q1.EXECSQL;
                                                        mensajecorto:='OK: '+inttostr(i)+' de '+inttostr(alertasencontradas);
                                                        Synchronize(informarestadoestado);
                                                        Inc(i);
                                                    Except
                                                        on e:exception do begin
                                                             errormsg:='Error al marcar la alerta como sincronizada : '+e.Message+' '+q1.SQL.Text;
                                                             logControlHilo('Error marcando alertas como sincronizada: '+e.Message);
                                                             Synchronize(informarestadoestado);
                                                         end;
                                                   end;
                                              end
                                              else begin
                                                     errormsg:='Error al enviar alerta al servidor, respuesta dice:'+respuesta;
                                                     Synchronize(informarestadoestado);
                                              end;
                                        except
                                             on e:Exception do begin
                                                  errormsg:='Error enviando informacio a PHP : '+e.Message;
                                                  logControlHilo('Error ennviando informacion a PHP: '+e.Message);
                                                  notificarActividad('ERROR',errormsg);
                                                  Synchronize(informarestadoestado);
                                             end;
                                        end;
                                   end

                              except
                                   on e:exception do begin
                                        errormsg:='Error no controlando actualizando alertas locales: '+e.Message;
                                        logControlHilo('Error no controlado actualizando alertas: '+e.Message);
                                        Synchronize(informarestadoestado);
                                   end;
                              end;
                              th1.next;
                         end;
                         logControlHilo('Termina ciclo enviando alertas');
                    except
                         on e:EXception do begin
                              errormsg:='Error no controlado durante el envio de alertas: '+e.Message;
                              logControlHilo('Error no controlado en envio de alertas: '+e.Message);
                              notificarActividad('ERROR',errormsg);
                              Synchronize(informarestadoestado);
                         end;
                    end;
               end;

          except
               on e:exception do begin
                    errormsg:='Error no controlado en hilo de alertas: '+e.Message;
                    logControlHilo('Error no controlado en ciclo alertas: '+e.Message);
                    notificarActividad('ERROR',errormsg);
                    Synchronize(informarestadoestado);
               end;
          end;


           logControlHilo('FIN DE HILO');

           if Assigned(database) then begin database.closedatasets; database.close; freeandnil(database); end;

           if Assigned(q1) then begin q1.close; freeAndNil(q1); end;
           if Assigned(th1) then begin th1.close; freeandNil(th1); end;
           if Assigned(miconex) then FreeAndNil(miconex);

           mensajecorto:='Termina hilo Alertas';
           Synchronize(informarEstadoestado);

           Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );
     except
          on e:Exception do begin
               Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Error en hilo '+self.ClassName+ ' '+e.Message);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );
          end;
     end;

end;

procedure THAlertas.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := errormsg;
  localMensaje := mensajecorto;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memAlertas.Lines.Count > 1000 then
      Fmain.memAlertas.Clear;

    if localError <> '' then begin
      fmain.memAlertas.Lines.Add(formatdatetime('dd/mm/yyyy hh:nn:ss', now) + #9 + localError);
    end;

    if localMensaje <> '' then begin
      fmain.memAlertas.Lines.Add(formatdatetime('dd/mm/yyyy hh:nn:ss', now) + #9 + localMensaje);
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    errormsg := '';
  if localMensaje <> '' then
    mensajecorto := '';
end;


end.
