unit UTHCampania;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData;

type
  THCampania = class(TThread)
  private
    { Private declarations }
    error,mensaje:String;
    servidorEgresos:String;

    procedure InformarEstadoCampania;

  public
     conexiones:TTnsnames;
     sitio:string;


  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ THCampania }

procedure THCampania.Execute;
var
     servr: TIdHTTP;
     parametros: TstringList;
     url: string;
     readserver: string;
     base:TSqlConnection;
     q,q2:TSqlQuery;
     idModif:string;

     jString: string;
     JArray: TJSONArray;
     JValue, ArrayElement: TJSonValue;

     JsonData: TJSONObject;
     JsonArticulos: TJSONArray;
     JsonElement: TJSONObject;

     _codigo,_version,_usuario:String;

     intentos:integer;

     tnsnames: TTNsnames;
     continuar:boolean;
     repetir:boolean;

     BlobPHP:TMemoryStream;
     stream:TIdMultipartFormDataStream;

     TD: TTransactionDesc;

     function notificarPush(Sitio, modulo, mensaje, titulo, Permiso,
                  App: String): Boolean;
     var
          conex: TIdHTTP;
          parametros: TstringList;
          respuesta: String;
          servidor:string;

     begin
          try
               mensaje:=StringReplace(mensaje, '''', '', [rfReplaceAll]);
               mensaje:=StringReplace(mensaje, '%', 'pct', [rfReplaceAll]);

               parametros := TstringList.Create;
               parametros.Add('sitio=' + Sitio);
               parametros.Add('modulo=' + modulo);
               parametros.Add('mensaje=' + mensaje);
               parametros.Add('titulo=' + titulo);
               parametros.Add('permiso=' + Permiso);
               parametros.Add('app=' + App);
               conex := TIdHTTP.Create(nil);
               servidor:=fmain.configuracionJarmich('PUSHNOT','URL_APPNOTI',true,'http://notificaciones.ramomichelle.com/','Servidor de notificaciones directas');
               respuesta :=conex.Post(servidor+'notification_push.php', parametros);

               if respuesta<>'OK' then begin
               end;
          except
               on e: Exception do begin
                    error:='Error al enviar notificacion push: ' + e.Message;
                    Synchronize(InformarEstadoCampania);
               end;
          end;
          FreeAndNil(conex);
          FreeAndNil(parametros);

     end;


begin
     mensaje:='Inicia el hilo de revision de datos de campaña';
     Synchronize(InformarEstadoCampania);

     continuar:=true;

     servr := TIdHTTP.Create(nil);
     servr.ReadTimeout:=15000;
     parametros := TStringList.Create;

     if conexiones.obteneryconectar('KEY', base) then begin

          servidorEgresos:=fmain.configuracionJarmich('EGRESOS','SERVIDOR_EGRESOS', true, 'http://egresos.ramomichelle.com:97/gastos/', 'Servidor de Egresos');

          q:=Tsqlquery.Create(nil);
          q.SQLConnection:=base;
          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select coalesce(max(idmodif),-1) idModif from kcomunicacion');

          try
               q.Open;

               if q.IsEmpty then
                    idmodif:='-1'
               else
                    idmodif:=q.fieldbyname('idModif').AsString;
          except
               on e:Exception do begin
                    error:='Error al obtener el ultimo IDModif de la tabla de camapañas: ' + e.message+' '+q.SQL.Text;
                    Synchronize(InformarEstadoCampania);
                    continuar:=false;
               end;
          end;

          if continuar then begin
               parametros.Clear;
               parametros.add('sitio=' + sitio);
               parametros.add('idModif=' + idmodif);

               url:=servidorEgresos;
               url := url + 'descargarCampanias.php';

               try
                    readserver := servr.Post(url, parametros);
               except
                    on e:Exception do begin
                         error:='Ocurrio un error al tratar de descargar la lista de camapañas: '+e.Message;
                         Synchronize(InformarEstadoCampania);
                         continuar:=false;
                    end;
               end;
          end;

          if continuar then begin
               if pos('ERROR', readServer) > 0 then begin
                    Delete(readServer, 1, Length('ERROR:'));
                    error:='Ocurrio un error del lado del servidor: '+readServer;
                    Synchronize(InformarEstadoCampania);
               end
               else
               if pos('VACIO', readServer) > 0 then  begin
               end
               else begin
                    jString := readServer;

                    try
                         JValue := TJSONObject.ParseJSONValue(jString);
                         JArray := JValue as TJSONArray;

                         for ArrayElement in JArray do begin
                              q.Close;
                              q.sql.Clear;
                              q.sql.Add('UPDATE OR INSERT INTO KCOMUNICACION ( KCO_ID,KCO_NOMBRE,KCO_FECHAINI,KCO_FECHAFIN,KCO_TIEMPO,KCO_URL,USERMODIF,IDMODIF,KCO_IDEVALUACION)');
                              q.sql.Add('VALUES('''+ArrayElement.GetValue<String>('KCO_ID')+''','''+ArrayElement.GetValue<String>('KCO_NOMBRE')+''','''+ArrayElement.GetValue<String>('KCO_FECHAINI')+''','''+ArrayElement.GetValue<String>('KCO_FECHAFIN')+''','''+ArrayElement.GetValue<String>('KCO_TIEMPO')+''','''+ArrayElement.GetValue<String>('KCO_URL')+''','''+ArrayElement.GetValue<String>('USERMODIF')+''','''+ArrayElement.GetValue<String>('IDMODIF')+''','''+ArrayElement.GetValue<String>('KCO_IDEVALUACION')+''')');
                              q.sql.Add('MATCHING(KCO_ID)');

                              try
                                   q.ExecSQL;

                                   parametros.add('sitio=' + sitio);
                                   parametros.add('campania=' + ArrayElement.GetValue<String>('KCO_ID'));

                                   url:=servidorEgresos;
                                   url := url + 'marcarCampania.php';

                                   intentos:=1;
                                   repetir:=true;

                                   while repetir and (intentos <=10) do begin

                                        try
                                             servr.Post(url, parametros);
                                             repetir:=false;

                                        except
                                             on e:Exception do begin
                                                  error:='Ocurrio un error al marcar el registro en el servidor: '+e.Message;
                                                  Synchronize(InformarEstadoCampania);
                                                  continuar:=false;
                                                  sleep(1000);
                                             end;
                                        end;
                                        inc(intentos);

                                   end;

                              except
                                   on e: Exception do begin
                                        continuar:=false;
                                        error:='Error al insertar o actualizar el registro de la campania: '+q.SQL.Text+' '+e.Message;
                                        Synchronize(InformarEstadoCampania);
                                   end;
                              end;
                         end;
                    except
                         on e:exception do begin
                              continuar:=false;
                              error:='Error en el ciclo de guardado de camapañas: '+e.Message;
                              Synchronize(InformarEstadoCampania);
                         end;
                    end;
               end;
          end;

          //Descargar usuarios
          if continuar then begin
               q.Close;
               q.SQL.Clear;
               q.SQL.Add('select coalesce(max(idmodif),-1) idModif from KCOMUNICACION_USUARIO');

               try
                    q.Open;

                    if q.IsEmpty then
                         idmodif:='-1'
                    else
                         idmodif:=q.fieldbyname('idModif').AsString;

               except
                    on e:Exception do begin
                         continuar:=false;
                         error:='Error en la consulta para obtener el ultimo id_modif de usuarios: '+e.Message+' '+q.SQL.Text;
                         Synchronize(InformarEstadoCampania);
                    end;
               end;
          end;

          if continuar then begin
               parametros.Clear;
               parametros.add('sitio=' + sitio);
               parametros.add('idModif=' + idmodif);

               url:=servidorEgresos;
               url := url + 'descargarCampaniaUsuarios.php';

               try
                    readserver := servr.Post(url, parametros);
               except
                    on e:Exception do begin
                         error:='Ocurrio un error al descargar la lista de usuarios de camapañas: '+e.Message;
                         Synchronize(InformarEstadoCampania);
                         continuar:=false;
                    end;
               end;
          end;

          if continuar then begin
               if pos('ERROR', readServer) > 0 then begin
                    Delete(readServer, 1, Length('ERROR:'));
                    error:='Error de lado del servidor:  '+readserver;
                    Synchronize(InformarEstadoCampania);
               end
               else
               if pos('VACIO', readServer) > 0 then  begin
               end
               else begin
                    jString := readServer;

                    try
                         JValue := TJSONObject.ParseJSONValue(jString);
                         JArray := JValue as TJSONArray;

                         for ArrayElement in JArray do begin
                              q.Close;
                              q.sql.Clear;
                              q.sql.Add('UPDATE OR INSERT INTO KCOMUNICACION_USUARIO ( KCU_ID,KCU_NUM,KCU_NOMBRE,USERMODIF,IDMODIF,KCU_EMPSITIO,KCU_EMPNUM)');
                              q.sql.Add('VALUES('''+ArrayElement.GetValue<String>('KCU_ID')+''','''+ArrayElement.GetValue<String>('KCU_NUM')+''' ,'''+ArrayElement.GetValue<String>('KCU_NOMBRE')+''','''+ArrayElement.GetValue<String>('USERMODIF')+''','''+ArrayElement.GetValue<String>('IDMODIF')+''','''+ArrayElement.GetValue<String>('KCU_EMPSITIO')+''','''+ArrayElement.GetValue<String>('KCU_EMPNUM')+''')');
                              q.sql.Add('MATCHING(KCU_ID,KCU_NUM)');


                              try
                                   q.ExecSQL;

                                   parametros.add('numero=' + ArrayElement.GetValue<String>('KCU_NUM'));
                                   parametros.add('campania=' + ArrayElement.GetValue<String>('KCU_ID'));

                                   url:=servidorEgresos;
                                   url := url + 'marcarCampaniaUsuario.php';

                                   repetir:=true;
                                   intentos:=0;

                                   while repetir and (intentos<=10) do begin
                                        try
                                             servr.Post(url, parametros);
                                             repetir:=false;
                                        except
                                             on e:Exception do begin
                                                  continuar:=false;
                                                  error:='Error al marcar los usuario de camapaña en el servidor: '+e.Message;
                                                  Synchronize(InformarEstadoCampania);
                                                  sleep(1000);
                                             end;
                                        end;
                                        inc(intentos);
                                   end;

                              except
                                   on e: Exception do begin
                                        continuar := False;
                                        error:='Error al guardar o actualizar los usuarios descargados del servidor: '+e.Message+' '+q.SQL.Text;
                                        Synchronize(InformarEstadoCampania);
                                   end;
                              end;
                         end;
                    except
                         on e:exception do begin
                              error:='Error en el ciclo de guardado de usuarios de camapñas: '+e.Message;
                              Synchronize(InformarEstadoCampania);
                         end;
                    end;
               end;
          end;

          //Validar campañas descargadas
          if continuar then begin
               q:=Tsqlquery.Create(nil);
               q.SQLConnection:=base;
               q.Close;
               q.SQL.Clear;

               q.SQL.Add('select KCO_ID from kcomunicacion where KCO_ACTIVO=''S'' and current_date<=KCO_FECHAFIN');

               try
                    q.Open;

                    while not q.Eof do begin

                         parametros.Clear;
                         parametros.add('sitio=' + sitio);
                         parametros.add('campania=' + q.FieldByName('KCO_ID').AsString);

                         url:=servidorEgresos;
                         url := url + 'marcarCampania.php';

                         intentos:=1;
                         repetir:=true;

                         while repetir and (intentos <=10) do begin

                              try
                                   servr.Post(url, parametros);
                                   repetir:=false;

                              except
                                   on e:Exception do begin
                                        error:='Ocurrio un error al marcar el registro en el servidor: '+e.Message;
                                        continuar:=false;
                                        sleep(1000);
                                   end;
                              end;
                              inc(intentos);

                         end;

                         q.Next;
                    end;

               except
                    on e:Exception do begin
                         error:='Error al obtener el ultimo IDModif de la tabla de camapañas: ' + e.message+' '+q.SQL.Text;
                         Synchronize(InformarEstadoCampania);
                         continuar:=false;
                    end;
               end;
          end;

          if continuar then begin
               q.Close;
               q.SQL.Clear;
               q.SQL.Add('select KCU_ID,KCU_NUM from KCOMUNICACION_USUARIO left outer join KCOMUNICACION on KCU_ID=KCO_ID where KCO_ACTIVO=''S'' and current_date<=KCO_FECHAFIN');

               try
                    q.Open;

                    while not q.eof do begin
                         parametros.Clear;
                         parametros.add('numero=' + q.FieldByName('KCU_NUM').AsString);
                         parametros.add('campania=' + q.FieldByName('KCU_ID').AsString);

                         url:=servidorEgresos;
                         url := url + 'marcarCampaniaUsuario.php';

                         repetir:=true;
                         intentos:=0;

                         while repetir and (intentos<=10) do begin
                              try
                                   servr.Post(url, parametros);
                                   repetir:=false;
                              except
                                   on e:Exception do begin
                                        continuar:=false;
                                        error:='Error al marcar los usuario de camapaña en el servidor: '+e.Message;
                                        Synchronize(InformarEstadoCampania);
                                        sleep(1000);
                                   end;
                              end;
                              inc(intentos);
                         end;
                         q.Next;
                    end;

               except
                    on e:Exception do begin
                         continuar:=false;
                         error:='Error en la consulta para obtener el ultimo id_modif de usuarios: '+e.Message+' '+q.SQL.Text;
                         Synchronize(InformarEstadoCampania);
                    end;
               end;
          end;

          //DOCUMENTACION
          //************************************
          //************************************
          //************************************

          continuar:=true;

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select coalesce(max(idmodif),-1) idModif from kdocumento');

          try
               q.Open;

               if q.IsEmpty then
                    idmodif:='-1'
               else
                    idmodif:=q.fieldbyname('idModif').AsString;
          except
               on e:Exception do begin
                    error:='Error al obtener el ultimo IDModif de la tabla de kdocumento: ' + e.message+' '+q.SQL.Text;
                    Synchronize(InformarEstadoCampania);
                    notificarPush(sitio,'JARMICH','Error al obtener el ultimo idmodif de KDOCUMENTACION '+q.SQL.Text+' ' +e.Message,'Documentación','N30.004.02','APPNOTI');
                    continuar:=false;
               end;
          end;


          if continuar then begin
               parametros.Clear;
               parametros.add('idModif=' + idmodif);

               url:=servidorEgresos;
               url := url + 'documentos/descargarKdocumentos.php';

               intentos:=1;
               repetir:=true;

               while repetir and (intentos <=20) do begin
                    try
                         readserver := servr.Post(url, parametros);

                         repetir:=false;
                    except
                         on e:Exception do begin
                              error:='Ocurrio un error al tratar de descargar la lista de documentos '+e.Message;
                              Synchronize(InformarEstadoCampania);
                              notificarPush(sitio,'JARMICH','Error al descargar json del servidor para kdocumentacion '+e.Message,'Documentación','N30.004.02','APPNOTI');
                              continuar:=false;
                              sleep(1000);
                         end;
                    end;
                    inc(intentos);
               end;
          end;

          if continuar then begin
               if pos('ERROR', readServer) > 0 then begin
                    Delete(readServer, 1, Length('ERROR:'));
                    notificarPush(sitio,'JARMICH','Error en el servidor de php: '+readServer,'Documentación','N30.004.02','APPNOTI');
                    error:='Ocurrio un error del lado del servidor KDOCUMENTO: '+readServer;
                    Synchronize(InformarEstadoCampania);
               end
               else
                    if pos('VACIO', readServer) > 0 then  begin
                    end
                    else begin
                         jString := readServer;

                         try
                              JValue := TJSONObject.ParseJSONValue(jString);
                              JArray := JValue as TJSONArray;

                              TD.TransactionID := 1;
                              TD.IsolationLevel := xilREADCOMMITTED;
                              q.SQLConnection.StartTransaction(TD);


                              for ArrayElement in JArray do begin
                                   q.Close;
                                   q.sql.Clear;
                                   q.sql.Add('UPDATE OR INSERT INTO KDOCUMENTO (DOC_CODIGO,DOC_VERSION,DOC_TITULO,DOC_NOMBRE,DOC_EXTENCION,DOC_MENU,DOC_TIPO,DOC_ORDEN,DOC_ESTATUS,DOC_IDEVALUACION,DOC_USUCREA,DOC_USUCREANOMBRE,');
                                   q.sql.Add('DOC_FECHCREA,DOC_USUMODI,DOC_USUMODINOMBRE,DOC_FECHMODI,USERMODIF,IDMODIF)');

                                   q.sql.Add('VALUES('''+ArrayElement.GetValue<String>('DOC_CODIGO')+''','''+ArrayElement.GetValue<String>('DOC_VERSION')+''','''+ArrayElement.GetValue<String>('DOC_TITULO')+''','''+ArrayElement.GetValue<String>('DOC_NOMBRE')+''','''+ArrayElement.GetValue<String>('DOC_EXTENCION')+''','''+ArrayElement.GetValue<String>('DOC_MENU')+''','''+ArrayElement.GetValue<String>('DOC_TIPO')+''','''+ArrayElement.GetValue<String>('DOC_ORDEN')+''','''+ArrayElement.GetValue<String>('DOC_ESTATUS')+''',');
                                   q.sql.Add(''''+ArrayElement.GetValue<String>('DOC_IDEVALUACION')+''','''+ArrayElement.GetValue<String>('DOC_USUCREA')+''','''+ArrayElement.GetValue<String>('DOC_USUCREANOMBRE')+''','''+ArrayElement.GetValue<String>('DOC_FECHCREA')+''','''+ArrayElement.GetValue<String>('DOC_USUMODI')+''','''+ArrayElement.GetValue<String>('DOC_USUMODINOMBRE')+''','''+ArrayElement.GetValue<String>('DOC_FECHMODI')+''','''+ArrayElement.GetValue<String>('USERMODIF')+''','''+ArrayElement.GetValue<String>('IDMODIF')+''')');

                                   q.sql.Add('MATCHING(DOC_CODIGO,DOC_VERSION)');

                                   //DESCARGAR BLOB

                                   try
                                        q.ExecSQL;

                                        parametros.add('codigo=' + ArrayElement.GetValue<String>('DOC_CODIGO'));
                                        parametros.add('version=' + ArrayElement.GetValue<String>('DOC_VERSION'));

                                        BlobPHP := TMemoryStream.Create;
                                        Stream:=TIdMultipartFormDataStream.Create;

                                        stream.AddFormField('codigo',ArrayElement.GetValue<String>('DOC_CODIGO') ).ContentTransfer:='8bit';
                                        stream.AddFormField('version',ArrayElement.GetValue<String>('DOC_VERSION')).ContentTransfer:='8bit';

                                        url:=servidorEgresos;
                                        url := url + 'documentos/descargarBlob.php';


                                        intentos:=1;
                                        repetir:=true;

                                        while repetir and (intentos <=10) do begin

                                             try
                                                  servr.readTimeOut:=0;
                                                  servr.Post(url,stream,blobphp);

                                                  if BlobPHP.Size > 0 then begin
                                                       q.Close;
                                                       q.sql.clear;
                                                       q.SQL.Add('UPDATE KDOCUMENTO SET DOC_FILE=:adjunto where doc_codigo='''+ArrayElement.GetValue<String>('DOC_CODIGO') +''' and doc_version='''+ArrayElement.GetValue<String>('DOC_VERSION')+'''');
                                                       q.ParamByName('adjunto').LoadFromStream(BlobPHP, ftBlob);

                                                       try

                                                            q.execSQL;

                                                            notificarPush(sitio,'JARMICH','Error al guardar el blinario del documento, Código:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versión: '+ArrayElement.GetValue<String>('DOC_VERSION')+' Aritmetich error or String Truncation','Documentación','N30.004.02','APPNOTI');
                                                            //q.SQLConnection.Commit(TD);


                                                            repetir:=false;
                                                            intentos:=0;
                                                       except
                                                            on e:exception do begin
                                                                 continuar:=false;
                                                                 repetir:=false;
                                                                 error:='Ocurrio un error al descargar el archivo: '+e.Message;
                                                                 Synchronize(InformarEstadoCampania);
                                                                 notificarPush(sitio,'JARMICH','Error al guardar el binario del documento, Código:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versión: '+ArrayElement.GetValue<String>('DOC_VERSION'),'Documentación','N30.004.02','APPNOTI');
                                                                 q.SQLConnection.Rollback(TD);
                                                            end;
                                                       end;
                                                  end;

                                                  repetir:=false;

                                             except
                                                  on e:Exception do begin
                                                       error:='Ocurrio un error al actualizar el coumento: '+e.Message;
                                                       Synchronize(InformarEstadoCampania);
                                                       notificarPush(sitio,'JARMICH','Error descargar el binario del documento, Código:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versión: '+ArrayElement.GetValue<String>('DOC_VERSION')+' '+q.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');
                                                       continuar:=false;
                                                       sleep(1000);
                                                  end;
                                             end;
                                             inc(intentos);
                                        end;

                                        if intentos>10 then begin
                                             q.SQLConnection.Rollback(TD);
                                             continuar:=false;
                                        end;
                                   except
                                        on e: Exception do begin
                                             continuar:=false;
                                             error:='Error al insertar o actualizar el registro de la campania: '+q.SQL.Text+' '+e.Message;
                                             Synchronize(InformarEstadoCampania);
                                             notificarPush(sitio,'JARMICH','Error al o actualizar o guardar el registro del documento, Código:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versión: '+ArrayElement.GetValue<String>('DOC_VERSION'),'Documentación','N30.004.02','APPNOTI');
                                        end;
                                   end;
                              end;
                         except
                              on e:exception do begin
                                   continuar:=false;
                                   error:='Error en el ciclo de guardado de documentos: '+e.Message;
                                   Synchronize(InformarEstadoCampania);
                              end;
                         end;

                         if continuar then
                              q.SQLConnection.commit(TD);
                    end;
               end;

               q.Close;
               q.SQL.Clear;
               q.SQL.Add('select coalesce(max(idmodif),-1) idModif from kdocumento_menu');

               try
                    q.Open;

                    if q.IsEmpty then
                         idmodif:='-1'
                    else
                         idmodif:=q.fieldbyname('idModif').AsString;
               except
                    on e:Exception do begin
                         error:='Error al obtener el ultimo IDModif de la tabla de kdocumento_menu: ' + e.message+' '+q.SQL.Text;
                         Synchronize(InformarEstadoCampania);
                         notificarPush(sitio,'JARMICH','Error al obtener el idmodif de kdocumento_menu '+q.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');
                         continuar:=false;
                    end;
               end;

               if continuar then begin
                    parametros.Clear;
                    parametros.add('idModif=' + idmodif);

                    url:=servidorEgresos;
                    url := url + 'documentos/descargarKdocumento_menu.php';

                    try
                              readserver := servr.Post(url, parametros);
                    except
                         on e:Exception do begin
                              error:='Ocurrio un error al tratar de descargar la lista de documentos '+e.Message;
                              Synchronize(InformarEstadoCampania);
                              notificarPush(sitio,'JARMICH','Erro al obtener json de kdocumento_menu '+e.Message,'Documentación','N30.004.02','APPNOTI');
                              continuar:=false;
                         end;
                    end;
               end;

               if continuar then begin
                    if pos('ERROR', readServer) > 0 then begin
                         Delete(readServer, 1, Length('ERROR:'));
                         error:='Ocurrio un error del lado del servidor KDOCUMENTO_MENU: '+readServer;
                         Synchronize(InformarEstadoCampania);
                         notificarPush(sitio,'JARMICH','Error en el servidor de PHP '+readserver,'Documentación','N30.004.02','APPNOTI');
                    end
                    else
                    if pos('VACIO', readServer) > 0 then  begin
                    end
                    else begin

                         jString := readServer;

                         try


                              JValue := TJSONObject.ParseJSONValue(jString);
                              JArray := JValue as TJSONArray;

                              for ArrayElement in JArray do begin
                                   _usuario:=ArrayElement.GetValue<String>('KDM_USUARIO');
                                   _codigo:=ArrayElement.GetValue<String>('KDM_CODIGO');
                                   _version:=ArrayElement.GetValue<String>('KDM_VERSION');

                                   q.Close;
                                   q.sql.Clear;
                                   q.sql.Add('UPDATE OR INSERT INTO KDOCUMENTO_MENU (KDM_USUARIO,KDM_CODIGO,KDM_VERSION,KDM_USUCREA,KDM_USUCREANOMBRE, KDM_FECHCREA, KDM_USUMODI,KDM_USUMODINOMBRE, KDM_FECHMODI, USERMODIF, IDMODIF,KDM_ELIMINADO)');

                                   q.sql.Add('VALUES('''+_usuario+''','''+_codigo+''','''+_version+''','''+ArrayElement.GetValue<String>('KDM_USUCREA')+''','''+ArrayElement.GetValue<String>('KDM_USUCREANOMBRE')+''','''+ArrayElement.GetValue<String>('KDM_FECHCREA')+''','''+ArrayElement.GetValue<String>('KDM_USUMODI')+''','''+ArrayElement.GetValue<String>('KDM_USUMODINOMBRE')+''','''+ArrayElement.GetValue<String>('KDM_FECHMODI')+''',');
                                   q.sql.Add(''''+ArrayElement.GetValue<String>('USERMODIF')+''','''+ArrayElement.GetValue<String>('IDMODIF')+''','''+ArrayElement.GetValue<String>('KDM_ELIMINADO')+''')');

                                   q.sql.Add('MATCHING(KDM_USUARIO,KDM_CODIGO,KDM_VERSION)');

                                   //DESCARGAR BLOB
                                   q2:=TsqlQuery.Create(nil);
                                   q2.SQLConnection:=q.SQLConnection;

                                   try
                                        q.ExecSQL;



                                        q2.Close;
                                        q2.SQL.Add('UPDATE OR INSERT INTO KDOCUMENTO_SITIOS (KDS_CODIGO,KDS_VERSION,KDS_SITIO,KDS_SINCRONIZADO,KDS_PLANTILLAS,USERMODIF,IDMODIF)');
                                        q2.SQL.Add('VALUES ('''+ArrayElement.GetValue<String>('KDM_CODIGO')+''','''+ArrayElement.GetValue<String>('KDM_VERSION')+''','''+sitio+''',''S'',(select count(*) from KDOCUMENTO_MENU where KDM_CODIGO='''+ArrayElement.GetValue<String>('KDM_CODIGO')+''' and KDM_VERSION='''+ArrayElement.GetValue<String>('KDM_VERSION')+'''),'''+sitio+''',1)');
                                        q2.SQL.Add('MATCHING (KDS_CODIGO,KDS_VERSION,KDS_SITIO)');

                                        try
                                             q2.ExecSQL;
                                        except
                                             on e:exception do begin
                                                  error:='Error al insertar o actualizar el registro de KDOCUMENTO_SITIOS: '+q2.SQL.Text+' '+e.Message;
                                                  Synchronize(InformarEstadoCampania);
                                                  notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_SITIOS, Código:'+ArrayElement.GetValue<String>('KDM_CODIGO')+' Versión: '+ArrayElement.GetValue<String>('KDM_VERSION')+' '+q2.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');
                                             end;
                                        end;
                                   except
                                        on e: Exception do begin
                                             continuar:=false;
                                             error:='Error al insertar o actualizar el registro de kdocumento_menu: '+q.SQL.Text+' '+e.Message;
                                             Synchronize(InformarEstadoCampania);
                                             notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_MENU, Usuario: '+_usuario+' Código:'+_codigo+' Versión: '+_version+' '+ q2.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');

                                        end;
                                   end;
                                   q2.Close;
                                   freeandnil(q2);
                              end;
                         except
                              on e:exception do begin
                                   continuar:=false;
                                   error:='Error en el ciclo de guardado de documentos: '+e.Message;
                                   Synchronize(InformarEstadoCampania);
                                   notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_MENU '+e.Message,'Documentación','N30.004.02','APPNOTI');
                              end;
                         end;
                    end;
               end;

               continuar:=True;
               mensaje:='Subiendo KDOCUMENTOS_VISTAS';
               Synchronize(InformarEstadoCampania);
               //Subir
               q.Close;
               q.SQL.Clear;
               q.SQL.Add('select * FROM KDOCUMENTO_VISTAS WHERE USERMODIF='''+sitio+''' AND IDMODIF>0');

               try
                    q.Open;
               except
                    on e:Exception do begin
                         error:='Error al obtener el ultimo IDModif de la tabla de kdocumento_menu: ' + e.message+' '+q.SQL.Text;
                         Synchronize(InformarEstadoCampania);
                         notificarPush(sitio,'JARMICH','Error al obtener los registros de kdocumentos_vistas para subir al servidor','Documentación','N30.004.02','APPNOTI');
                         continuar:=false;
                    end;
               end;

               if continuar then begin
                    while not q.Eof do begin
                         parametros.Clear;
                         parametros.add('KDV_CODIGO='+q.FieldByName('KDV_CODIGO').AsString);
                         parametros.add('KDV_VERSION='+q.FieldByName('KDV_VERSION').AsString);
                         parametros.add('KDV_USUARIO='+q.FieldByName('KDV_USUARIO').AsString);
                         parametros.add('KDV_SITIO='+q.FieldByName('KDV_SITIO').AsString);
                         parametros.Add('KDV_PRIMERAVISTA='+formatdatetime('yyyy-mm-dd hh:nn:ss',q.FieldByName('KDV_PRIMERAVISTA').AsdateTime));
                         parametros.Add('KDV_ULTIMAVISTA='+formatdatetime('yyyy-mm-dd hh:nn:ss',q.FieldByName('KDV_ULTIMAVISTA').asDatetime));
                         parametros.Add('KDV_VISITAS='+q.FieldByName('KDV_VISITAS').AsString);
                         parametros.Add('KDV_FIRMA='+q.FieldByName('KDV_FIRMA').AsString);
                         parametros.Add('KDV_EMPSITIO='+q.FieldByName('KDV_EMPSITIO').AsString);
                         parametros.Add('KDV_EMPNUM='+q.FieldByName('KDV_EMPNUM').AsString);
                         parametros.Add('KDV_NOMBRE='+q.FieldByName('KDV_NOMBRE').AsString);
                         parametros.Add('USERMODIF='+q.FieldByName('USERMODIF').AsString);
                         parametros.Add('IDMODIF='+q.FieldByName('IDMODIF').AsString);

                         url:=servidorEgresos;
                         url := url + 'documentos/subirKdocumento_vistas.php';

                         try
                              readserver := servr.Post(url, parametros);
                         except
                              on e:Exception do begin
                                   error:='Ocurrio un error al tratar de descargar la lista de documentos '+e.Message;
                                   Synchronize(InformarEstadoCampania);
                                   notificarPush(sitio,'JARMICH','Error al subir informacion de kdocumentos_vistas ','Documentación','N30.004.02','APPNOTI');
                                   continuar:=false;
                              end;
                         end;

                         if continuar then begin
                              if pos('ERROR', readServer) > 0 then begin
                                   Delete(readServer, 1, Length('ERROR:'));
                                   error:='Ocurrio un error del lado del servidor KDOCUMENTO_VISTAS: '+readServer;
                                   Synchronize(InformarEstadoCampania);
                                   notificarPush(sitio,'JARMICH','Error al subir registro de kdocumentos_vitas en el php: '+readServer,'Documentación','N30.004.02','APPNOTI');
                              end
                              else
                              if READSERVER='OK' then  begin
                                   q2:=TsqlQuery.create(nil);
                                   q2.sqlConnection:=q.SQLConnection;

                                   q2.close;
                                   q2.sql.clear;
                                   q2.sql.add('UPDATE KDOCUMENTO_VISTAS set IDMODIF=0 WHERE   KDV_CODIGO='''+q.FieldByName('KDV_CODIGO').AsString+''' AND KDV_VERSION='''+q.FieldByName('KDV_VERSION').AsString+''' AND  KDV_USUARIO='''+q.FieldByName('KDV_USUARIO').AsString+''' AND KDV_SITIO='''+q.FieldByName('KDV_SITIO').AsString+'''');

                                   try
                                        q2.ExecSQL;
                                   except
                                        on e:exception do begin
                                             error:=e.Message;
                                             Synchronize(InformarEstadoCampania);
                                             notificarPush(sitio,'JARMICH','Error al acutalizar el IDMODIF de kdocumentos_vistas '+q2.SQL.text+' ' +e.Message,'Documentación','N30.004.02','APPNOTI');
                                        end;
                                   end;

                                   q2.Close;
                                   freeandNil(q2);
                              end;
                         end;
                    q.Next;
               end;
          end;

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('SELECT * from kdocumento_sitios WHERE USERMODIF='''+sitio+''' AND IDMODIF>0');

          try
               q.Open;
          except
               on e:Exception do begin
                    error:='Error al consultar kdocumento_menu para sacar estadisticas: ' + e.message+' '+q.SQL.Text;
                    Synchronize(InformarEstadoCampania);
                    notificarPush(sitio,'JARMICH','Error al obtener los registos de kdocumentos_sitios para subir al servidor '+q.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');
                    continuar:=false;
               end;
          end;

          if continuar then begin
               while not q.Eof do begin
                    parametros.Clear;
                    parametros.add('KDS_CODIGO='+q.FieldByName('KDS_CODIGO').AsString);
                    parametros.add('KDS_VERSION='+q.FieldByName('KDS_VERSION').AsString);
                    parametros.add('KDS_SITIO='+q.FieldByName('KDS_SITIO').AsString);
                    parametros.Add('KDS_PLANTILLAS='+q.FieldByName('KDS_PLANTILLAS').AsString);
                    parametros.Add('USERMODIF='+q.FieldByName('USERMODIF').AsString);
                    parametros.Add('IDMODIF='+q.FieldByName('IDMODIF').AsString);

                    url:=servidorEgresos;
                    url := url + 'documentos/subirKdocumento_sitios.php';

                    try
                         readserver := servr.Post(url, parametros);
                    except
                         on e:Exception do begin
                              error:='Ocurrio un error al tratar de descargar la lista de documentos '+e.Message;
                              Synchronize(InformarEstadoCampania);
                              notificarPush(sitio,'JARMICH','Error al subbir los  registos de kdocumentos_sitios  '+e.Message,'Documentación','N30.004.02','APPNOTI');
                              continuar:=false;
                         end;
                    end;

                    if continuar then begin
                         if pos('ERROR', readServer) > 0 then begin
                              Delete(readServer, 1, Length('ERROR:'));
                              error:='Ocurrio un error del lado del servidor KDOCUMENTO_SITIO: '+readServer;
                              Synchronize(InformarEstadoCampania);
                              notificarPush(sitio,'JARMICH','Error en el servidor de PHP al subir los registos de kdocumentos_sitios  '+readserver,'Documentación','N30.004.02','APPNOTI');
                         end
                         else
                         if READSERVER='OK' then  begin
                              q2:=TsqlQuery.create(nil);
                              q2.sqlConnection:=q.SQLConnection;

                              q2.close;
                              q2.sql.clear;
                              q2.sql.add('UPDATE KDOCUMENTO_SITIOS set IDMODIF=0 WHERE  KDS_CODIGO='''+q.FieldByName('KDS_CODIGO').AsString+''' AND KDS_VERSION='''+q.FieldByName('KDS_VERSION').AsString+'''  AND KDS_SITIO='''+q.FieldByName('KDS_SITIO').AsString+'''');

                              try
                                   q2.ExecSQL;
                              except
                                   on e:exception do begin
                                        error:=e.Message;
                                        Synchronize(InformarEstadoCampania);
                                        notificarPush(sitio,'JARMICH','Error al actualizar el idmodif de kdocumentos_sitios '+q2.SQL.Text+' '+e.Message,'Documentación','N30.004.02','APPNOTI');
                                   end;
                              end;

                              q2.Close;
                              freeandNil(q2);
                         end;
                    end;
                    q.Next;
               end;
          end;

          //DOCUMENTACION
          //**********************************
          //**********************************
          //**********************************

          q.Close;
          freeAndnil(q);

          base.CloseDataSets;
          base.close;
          freeandnil(base);

          FreeAndnil(servr);
          FreeAndNil(parametros);

     end
     else begin
          error:='Error al crear la conexion con la base KEY: ' + conexiones.error;
          Synchronize(InformarEstadoCampania);
     end;

     mensaje:='Terniba el hilo de revision de datos de campaña';
     Synchronize(InformarEstadoCampania);

     Synchronize(nil,procedure
          begin
               fmain.AddLogMain('Terminando hilo '+self.ClassName);
               fmain.hiloTerminado(self.ClassName,incSecond(now,40),10);
          end
     );



     self.Destroy;

end;

procedure THCampania.InformarEstadoCampania;
begin
     if Fmain.memoCampania.Lines.Count>1000 then
          Fmain.memoCampania.Clear;

     if ERROR<>'' then begin
          fmain.memoCampania.Lines.Add(error);
          Fmain.memoCampania.Lines.Add(formatdatetime('hh:mm:ss',now)+' - ***********************');
          error:='';
     end;

     if mensaje<>'' then begin
          fmain.memoCampania.Lines.Add(mensaje);
          Fmain.memoCampania.Lines.Add(formatdatetime('hh:mm:ss',now)+'- -***********************');
          mensaje:='';
     end;

end;

end.
