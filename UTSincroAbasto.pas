unit UTSincroAbasto;

interface
uses UTNSNames,
     System.Classes,
     Data.DBXFirebird, Data.DB, Data.SqlExpr,
     IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
     system.DateUtils,
     System.Sysutils,
     IdMultipartFormData,
     System.IOUtils,
     curl.Lib, Curl.Interfaces,
     system.JSON
     ;

type
  TSincroAbasto = class(TThread)
  public
     conexiones:TTnsnames;
     tipoSincro:String;

  private
    { Private declarations }
    mensaje,error:String;

    mensajeBarra:String;

    jsonString:String;
    aux:String;

    procedure infomarBarra;

    procedure infomarEstado;
    procedure sincroMemo;
  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ TSincroAbasto }


function StreamWrite(var Buffer; Size, NItems : NativeUInt;  OutStream : pointer) : NativeUInt;  cdecl;
begin
     Result := TStream(OutStream).Write(Buffer, Size * NItems);
end;

procedure logControl(s: string);
var
     archivo: string;
     directorio: PWideChar;
     filevar: Text;

begin
  try
    directorio := PWideChar(ExtractFilePath(paramstr(0)) + '\LOGS\JARMICH\');

    if not DirectoryExists(directorio) then
      TDirectory.CreateDirectory(directorio);

    archivo := directorio + 'abasto_' + formatdatetime('ddmmyyy', now) + '.txt';

    Assign(filevar, archivo);

    if fileExists(archivo) then
      Append(filevar)
    else
      Rewrite(filevar);

    WriteLn(filevar, FormatDateTime('DD/mm/YYYY hh:nn:ss', now)+#9+s);
    CloseFile(filevar);

  except
    on e: Exception do

    begin

    end;
  end;

end;


procedure TSincroAbasto.Execute;
type
     Trespuesta = record
          status,
          error,
          mensaje:String;
     end;

var

     respuesta:Trespuesta;

     JSONObj :TJSONObject;
     JSONValue: TJSONValue;
     ErrorsValue: TJSONValue;
     ErrorsArray: TJSONArray;

     databaseJ:TSQLConnection;

     qj,qj2:TsqlQuery;
     continuar:Boolean;
     json:String;

     url:string;

     curl : HCurl;
     body:Pansichar;
     stream : TRawByteStream;

     res : TCurlCode;

     registrostotales:integer;
     terminar:boolean;
     statusStr:String;
     parametros:TStringList;
     conex:Tidhttp;
     respServ:String;

begin
     JSONObj := nil; parametros := nil; conex := nil; stream := nil;
     continuar:=true;
     mensaje:='Inicia proceso de abasto';
     synchronize(infomarEstado);
     logcontrol('******************');
     logControl('Inicia proceso de abasto');

     try
          qj:=TSQLQuery.Create(nil);
          qj2:=TSQLQuery.Create(nil);
          stream := TRawByteStream.Create;

          if conexiones.obteneryconectar('JARMICH',databaseJ) then begin
               qj.SQLConnection:=databasej;
               qj2.SQLConnection:=databasej;
          end
          else begin
               error:='Error al conectarse a la base JARMICH.: '+conexiones.error;
               SYNCHRONIZE(infomarEstado);
               exit;
          end;

          if continuar then begin
               try
                    terminar:=false;

                    while not terminar do begin
                         terminar:=true;

                         qj.Close;
                         qj.SQL.Clear;
                         qj.SQL.Add('select  * from TJM_JSON_TEMP where JMJT_ESTADO=''P'' order by JMJT_ID');

                         try
                              qj.Open;

                              registrostotales:=0;

                              while not qj.Eof do begin
                                   inc(registrosTotales);
                                   qj.Next;
                              end;
                              qj.Close;
                              qj.Open;


                         except
                              on e:exception do begin
                                   mensaje:='Error al obtener la lista de JSON pendientes: '+e.Message;
                                   synchronize(infomarEstado);
                              end;
                         end;

                         mensajeBarra:=url;
                         synchronize(infomarBarra);

                         while not qj.Eof do begin

                              dec(registrosTotales);
                              continuar:=true;

                              FreeAndNil(JSONObj);       // evita AV si es nil y libera la instancia previa

                              if tipoSincro='PROCESAR' then
                                   url:='http://ramomichelle.com:93/jarmich/abasto/upload.php?JSON_pendiente='+inttostr(registrosTotales)
                              else
                                   url:='http://ramomichelle.com:93/jarmich/abasto/uploadFiles.php?JSON_pendiente='+inttostr(registrosTotales);

                              respuesta:=Default(Trespuesta);

                              ErrorsArray:=nil;
                              Errorsvalue:=nil;
                              JSONValue:=nil;

                              json:='';

                              stream.Clear;

                              jsonString:=TEncoding.UTF8.GetString(qj.FieldByName('JMJT_JSON').AsBytes);
                              jsonString:=utf8Encode(jsonString);
                              synchronize(sincroMemo);

                              try
                                   curl:=curl_easy_init;

                                   curl_easy_setopt(curl,CURLOPT_URL,UTF8Encode(url));
                                   body:=Pansichar(utf8Encode(aux));
                                   curl_easy_setopt(curl, CURLOPT_WRITEDATA, stream);
                                   curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, @StreamWrite);
                                   curl_easy_setopt(curl,CURLOPT_POSTFIELDS,body);
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al inicializar CURL: '+e.Message;
                                        synchronize(infomarEstado);
                                        continuar:=false;
                                   end;
                              end;

                              try
                                   try
                                        res := curl_easy_perform(curl);

                                        mensaje:='Petición exitosa';
                                        synchronize(infomarEstado);
                                   except
                                        on e:exception do begin
                                             mensaje:='Error al realizar la peticion CURL: '+e.Message;
                                             synchronize(infomarEstado);
                                             terminar:=false;
                                             continuar:=false;
                                        end;
                                   end;
                              finally
                                   Curl_Easy_Cleanup(curl);
                              end;

                              try
                                   if (res = CURLE_OK) then begin
                                        json := string(stream.Data);
                                        JSONObj  := TJSONObject.ParseJSONValue(json) as TJSONObject;

                                        try
                                             if JSONObj.TryGetValue<string>('status', statusStr) then begin
                                                  respuesta.status:=statusStr
                                             end
                                             else
                                                  terminar:=false;
                                        except
                                             on e:exception do begin
                                                  mensaje:='Error al buscar el valor Status: '+e.message+' '+json;
                                                  synchronize(infomarEstado);
                                                  terminar:=false;
                                                  continuar:=false;
                                             end;
                                        end;

                                        if  continuar then begin
                                             if respuesta.status='SUCCESS' then begin
                                                  respuesta.error:=JSONObj.GetValue<string>('message');

                                                  qj2.Close;
                                                  qj2.SQL.Clear;
                                                  qj2.SQL.Create;
                                                  qj2.SQL.Add('UPDATE TJM_JSON_TEMP set JMJT_ESTADO=''S'' where JMJT_ID='+qj.FieldByName('JMJT_ID').AsString);

                                                  try
                                                       qj2.ExecSQL;
                                                  except
                                                       on e:exception do begin
                                                            mensaje:='Ocurrio un error al marcar el registro como Exitoso: '+e.Message;
                                                            synchronize(infomarEstado);
                                                       end;
                                                  end;
                                             end
                                             else
                                             if respuesta.status='ERROR' then begin
                                                  respuesta.mensaje:=JSONObj.GetValue<string>('message');

                                                  if JSONObj.TryGetValue<TJSONValue>('errors', ErrorsValue) then  begin
                                                       if ErrorsValue is TJSONArray then begin
                                                            ErrorsArray := TJSONArray(ErrorsValue);

                                                            if ErrorsArray.Count > 0 then
                                                                 respuesta.error:=ErrorsArray.ToString;
                                                       end;
                                                  end;

                                                  if (pos('faltan campos', respuesta.error)>0) or (pos('deadlock', respuesta.error)>0) then begin

                                                       terminar:=false;

                                                       mensaje:='Error del servidor o base de datos: se marca como pendiente';
                                                       synchronize(infomarEstado);

                                                       qj2.Close;
                                                       qj2.SQL.Clear;
                                                       qj2.SQL.Create;
                                                       qj2.SQL.Add('UPDATE TJM_JSON_TEMP set JMJT_ESTADO=''P'', JMJT_JSON_ERRORES=:DatosJSON where JMJT_ID='+qj.FieldByName('JMJT_ID').AsString);

                                                       qj2.ParamByName('DatosJSON').AsBlob := TEncoding.UTF8.GetBytes(respuesta.error);

                                                       try
                                                            qj2.ExecSQL;
                                                       except
                                                            on e:exception do begin
                                                                 mensaje:='Ocurrio un error al marcar el registro como no Exitoso: '+e.Message;
                                                                 synchronize(infomarEstado);
                                                            end;
                                                       end;

                                                  end
                                                  else begin
                                                       qj2.Close;
                                                       qj2.SQL.Clear;
                                                       qj2.SQL.Create;
                                                       qj2.SQL.Add('UPDATE TJM_JSON_TEMP set JMJT_ESTADO=''E'', JMJT_JSON_ERRORES=:DatosJSON where JMJT_ID='+qj.FieldByName('JMJT_ID').AsString);

                                                       if respuesta.error='' then
                                                            qj2.ParamByName('DatosJSON').AsBlob := TEncoding.UTF8.GetBytes(respuesta.mensaje)
                                                       else
                                                            qj2.ParamByName('DatosJSON').AsBlob := TEncoding.UTF8.GetBytes(respuesta.error);

                                                       try
                                                            qj2.ExecSQL;
                                                       except
                                                            on e:exception do begin
                                                                 mensaje:='Ocurrio un error al marcar el registro como no Exitoso: '+e.Message;
                                                                 synchronize(infomarEstado);
                                                            end;
                                                       end;
                                                  end;
                                             end;
                                        end;
                                   end
                                   else begin
                                        mensaje:='Ocurrio un error en la llamada CURL ';
                                        synchronize(infomarEstado);
                                   end;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error en el proceso de validar respuesta CURL :'+e.message;
                                        synchronize(infomarEstado);
                                   end;
                              end;

                              qj.next;

                         end;
                    end;
                    FreeAndNil(JSONObj);

                    mensaje:='Sincronizando registros de cuadre de abasto';
                    synchronize(infomarEstado);

                    try
                         qj.Close;
                         qj.SQL.Clear;
                         qj.SQL.Add('select  * from TJM_JSON_CUADRE where JSCU_SINCRO=''NO''');


                         try
                              qj.Open;

                              parametros:=TstringList.Create;
                              conex:=tidhttp.Create(nil);

                              while not qj.Eof do begin
                                   try
                                        parametros.Clear;
                                        parametros.Add('SITIO='+qj.FieldByName('JSCU_SITIO').asString);
                                        parametros.Add('FECHA='+formatDateTime('YYYY-MM-DD',qj.FieldByName('JSCU_FECHA').asDateTime));
                                        parametros.Add('CE='+qj.FieldByName('JSCU_EXISTENCIA_CONTEO').asString);
                                        parametros.Add('SE='+qj.FieldByName('JSCU_EXISTENCIA_SUMA').asString);
                                        parametros.Add('CI='+qj.FieldByName('JSCU_INVENTARIO_CONTEO').asString);
                                        parametros.Add('SI='+qj.FieldByName('JSCU_INVENTARIO_SUMA').asString);

                                        respServ:=conex.Post('http://ramomichelle.com:93/jarmich/abasto/sincroCuadre.php',parametros);

                                        if respServ='OK' then begin
                                             qj2.Close;
                                             qj2.SQL.Clear;
                                             qj2.SQL.Add('UPDATE TJM_JSON_CUADRE SET JSCU_SINCRO=''SI'' WHERE JSCU_SITIO='''+qj.FieldByName('JSCU_SITIO').AsString+''' AND JSCU_FECHA='''+formatdatetime('yyyy-mm-dd',qj.fieldbyname('JSCU_FECHA').asDateTime)+'''');

                                             try
                                                  QJ2.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       mensaje:='Ocurrio un error al marcar el registro como sincronizado: '+e.Message+#13+qj2.sql.Text;
                                                       synchronize(infomarEstado);
                                                  end;
                                             end;
                                             qj2.Close;
                                        end;
                                   except
                                        on e:exception do begin
                                             mensaje:='Error al enviar la informacion de cuadre: '+e.Message;
                                             synchronize(infomarEstado);
                                        end;
                                   end;
                                   qj.Next;
                              end;

                              qj.Close;
                              freeAndNil(parametros);
                              freeandNil(conex);
                         except
                              on e:exception do begin
                                   mensaje:='Error al buscar registros de cuadre no sincronizados: '+e.Message+#13+qj.SQL.Text;
                                   synchronize(infomarEstado);
                              end;
                         end;
                    except
                         on e:exception do begin
                              mensaje:='Error al obtener la lista de Cuadres de json pendientes: '+e.Message;
                              synchronize(infomarEstado);
                         end;
                    end;


                    mensaje:='Sincronizando registros de existencias por bodega';
                    synchronize(infomarEstado);

                    try
                         qj.Close;
                         qj.SQL.Clear;
                         qj.SQL.Add('select  * from TJM_EXISTENCA_BODEGA where JMBE_SINCRO=''NO''');


                         try
                              qj.Open;

                              parametros:=TstringList.Create;
                              conex:=tidhttp.Create(nil);

                              while not qj.Eof do begin
                                   try
                                        parametros.Clear;
                                        parametros.Add('SITIO='+qj.FieldByName('JMEB_SITIO').asString);
                                        parametros.Add('FECHA='+formatDateTime('YYYY-MM-DD',qj.FieldByName('JMEB_FECHA').asDateTime));
                                        parametros.Add('JMEB_BODEGA='+qj.FieldByName('JMEB_BODEGA').asString);
                                        parametros.Add('JMEB_EXISTENCIA_SUMA='+qj.FieldByName('JMEB_EXISTENCIA_SUMA').asString);
                                        parametros.Add('JMEB_EXISTENCIA_CONTEO='+qj.FieldByName('JMEB_EXISTENCIA_CONTEO').asString);

                                        respServ:=conex.Post('http://ramomichelle.com:93/jarmich/abasto/sincroExisBodega.php',parametros);

                                        if respServ='OK' then begin
                                             qj2.Close;
                                             qj2.SQL.Clear;
                                             qj2.SQL.Add('UPDATE TJM_EXISTENCA_BODEGA SET JMBE_SINCRO=''SI'' WHERE JMEB_SITIO='''+qj.FieldByName('JMEB_SITIO').AsString+''' AND JMEB_FECHA='''+formatdatetime('yyyy-mm-dd',qj.fieldbyname('JMEB_FECHA').asDateTime)+''' and JMEB_BODEGA='''+qj.FieldByName('JMEB_BODEGA').asString+'''');

                                             try
                                                  QJ2.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       mensaje:='Ocurrio un error al marcar el registro de existencia por bodega como sincronizado: '+e.Message+#13+qj2.sql.Text;
                                                       synchronize(infomarEstado);
                                                  end;
                                             end;
                                             qj2.Close;
                                        end
                                        else begin
                                             mensaje:='Error al enviar la informacion de existencia por bodega en el servidor: '+respServ;
                                             synchronize(infomarEstado);
                                        end;

                                   except
                                        on e:exception do begin
                                             mensaje:='Error al enviar la informacion de cuadre: '+e.Message;
                                             synchronize(infomarEstado);
                                        end;
                                   end;
                                   qj.Next;
                              end;

                              qj.Close;
                              freeAndNil(parametros);
                              freeandNil(conex);
                         except
                              on e:exception do begin
                                   mensaje:='Error al buscar registros de cuadre no sincronizados: '+e.Message+#13+qj.SQL.Text;
                                   synchronize(infomarEstado);
                              end;
                         end;
                    except
                         on e:exception do begin
                              mensaje:='Error al obtener la lista de Cuadres de json pendientes: '+e.Message;
                              synchronize(infomarEstado);
                         end;
                    end;


               except
                    on e:exception do begin
                         mensaje:='Error en el proceso de sincronizar tabla TJM_JSON_TEMP: '+e.Message;
                         synchronize(infomarEstado);
                    end;
               end;

          end;

          mensaje:='Termina proceso de abasto';
          synchronize(infomarEstado);

          logControl('Termina proceso de abasto');
          logcontrol('******************');

     finally
          freeAndnil(stream);
          FreeAndNil(JSONObj);

          ErrorsArray:=nil;
          Errorsvalue:=nil;
          JSONValue:=nil;

          if qj<>nil then begin
               qj.Close;
               freeAndNil(qj);
          end;

          if qj2<>nil then begin
               qj2.Close;
               freeAndNil(qj2);
          end;


          if databasej<>nil then begin
               databaseJ.CloseDataSets;
               databaseJ.Close;
               freeAndNil(databaseJ);
          end;

          Synchronize(nil,procedure
                         begin
                              fmain.AddLogMain('Terminando hilo '+self.ClassName);
                              fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                         end
                );
     end;


end;

procedure TSincroAbasto.infomarBarra;
begin
    fmain.statusAbasto.SimpleText:=mensajebarra;

end;

procedure TSincroAbasto.infomarEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    // CORREGIDO: Usar memoABasto en lugar de memoResurtido
    if Fmain.memoABasto.Lines.Count > 1000 then
      Fmain.memoABasto.Clear;

    if localError <> '' then begin
      fmain.memoABasto.Lines.Add(localError);
      Fmain.memoABasto.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoABasto.Lines.Add(localMensaje);
      Fmain.memoABasto.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

procedure TSincroAbasto.sincroMemo;
var
  localJson: string;
begin
  localJson := jsonString;

  // THREAD-SAFE: Usar TThread.Synchronize para actualizar UI de forma segura
  TThread.Synchronize(nil, procedure
  begin
    fmain.memoAux.Clear;
    fmain.memoAux.Text := localJson;
    aux := fmain.memoAux.Lines.Text;
  end);
end;

end.

