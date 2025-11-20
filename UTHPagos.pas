unit UTHPagos;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData;


type
  THPagos = class(TThread)
  private
    { Private declarations }
    error:String;
    mensaje:String;
    ServidorEgresos:String;

    procedure InformarEstadoPagos;

  public
     sitio:STring;

     conexiones:TTNsnames;

  protected
    procedure Execute; override;
  end;

implementation
uses Umain;

{ THPagos }

type
     TOlimpiadas=record
          piezasprom:real;
     end;

     TJM_DOCUPAGO=record
          DOPA_SITIO,
          DOPA_ID,
          DOPA_FECHA,
          DOPA_TIPO,
          DOPA_CLAVE,
          DOPA_SITIO_SISCORH,
          DOPA_NUMERO,
          DOPA_PUESTO_ID,
          DOPA_NOMBRE,
          DOPA_APPATERNO,
          DOPA_APMATERNO,
          DOPA_MONTO_PARTICIPA,
          DOPA_ESTADO,
          DOPA_USU_ENTREGA,
          DOPA_FCH_ENTREGA,
          DOPA_USERMODIF,
          DOPA_IDMODIF:string;
     end;

     TJM_DOCUPAGO_OLIMPIADAS=record
          DPOL_SITIO,
          DPOL_ID,
          DPOL_PUESTO,
          DPOL_PERIODO_INI,
          DPOL_PERIODO_FIN,
          DPOL_VALOR_ORO,
          DPOL_VALOR_PLATA,
          DPOL_VALOR_BRONCE,
          DPOL_USSERMODIF,
          DPOL_IDMODIF:String;
     end;

     TJM_DOCUPAGO_OM_DETALLE=record
          DPOD_SITIO,
          DPOD_ID,
          DPOD_NUM,
          DPOD_DESCRIPCION,
          DPOD_ORO,
          DPOD_PLATA,
          DPOD_BRONCE,
          DPOD_IMPORTE,
          DPOD_USERMODIF,
          DPOD_IDMODIF:string;
     end;

procedure THPagos.Execute;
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

               JArray1: TJSONArray;
               JValue1, ArrayElement1: TJSonValue;

               JsonDocPago:TJSONArray;
               Jsondocupago_om:TJSONArray;
               jsondocupago_om_det:TJSONArray;

               JsonData: TJSONObject;
               JsonArticulos: TJSONArray;
               JsonElement: TJSONObject;

               recDocuPago:TJM_DOCUPAGO;
               recDocuPago_om:TJM_DOCUPAGO_OLIMPIADAS;
               recDocuPago_om_det:TJM_DOCUPAGO_OM_DETALLE;

               _codigo,_version,_usuario:String;

               intentos:integer;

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
                         Synchronize(InformarEstadoPagos);
                    end;
               end;
               FreeAndNil(conex);
               FreeAndNil(parametros);

          end;


          begin
               error:='Inicia hilo de sincronizacion de documentos de pago';
               Synchronize(InformarEstadoPagos);
               continuar:=true;

               servr := TIdHTTP.Create(nil);
               servr.ReadTimeout:=15000;
               parametros := TStringList.Create;


               if conexiones.obteneryconectar('SISTEMA', base) then begin

                    q:=Tsqlquery.Create(nil);
                    q.SQLConnection:=base;

                    parametros.Clear;

                    parametros.add('sitio=' +sitio);
                    error:=parametros.Text;
                    Synchronize(InformarEstadoPagos);

                    //TJM_TIPOS
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select coalesce(max(DPTI_IDMODIF),-1) DPTI_IDMODIF from TJM_DOCUPAGO_TIPOS');

                    try
                         q.Open;

                         if q.IsEmpty then
                              idmodif:='-1'
                         else
                              idmodif:=q.fieldbyname('DPTI_IDMODIF').AsString;
                              parametros.add('idModif_TJM_DOCUPAGO_TIPOS=' + idmodif);
                    except
                         on e:Exception do begin
                              error:='Error al obtener el ultimo IDModif de la tabla de TJM_DOCUPAGO_TIPOS: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;

                    //TJM_DOCUPAGO
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select coalesce(max(DOPA_IDMODIF),-1) DOPA_IDMODIF from TJM_DOCUPAGO');

                    try
                         q.Open;

                         if q.IsEmpty then
                              idmodif:='-1'
                         else
                              idmodif:=q.fieldbyname('DOPA_IDMODIF').AsString;
                              parametros.add('idModif_TJM_DOCUPAGO=' + idmodif);
                    except
                         on e:Exception do begin
                              error:='Error al obtener el ultimo IDModif de la tabla de TJM_DOCUPAGO: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;

                    //TJM_DOCUPAGO_OLIMPIADAS
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select coalesce(max(DPOL_IDMODIF),-1) DPOL_IDMODIF from TJM_DOCUPAGO_OLIMPIADAS');

                    try
                         q.Open;

                         if q.IsEmpty then
                              idmodif:='-1'
                         else
                              idmodif:=q.fieldbyname('DPOL_IDMODIF').AsString;
                              parametros.add('idModif_TJM_DOCUPAGO_OLIMPIADAS=' + idmodif);
                    except
                         on e:Exception do begin
                              error:='Error al obtener el ultimo IDModif de la tabla de TJM_DOCUPAGO_OLIMPIADAS: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;

                    //TJM_DOCUPAGO_OM_DETALLE
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select coalesce(max(DPOD_IDMODIF),-1) DPOD_IDMODIF from TJM_DOCUPAGO_OM_DETALLE');

                    try
                         q.Open;

                         if q.IsEmpty then
                              idmodif:='-1'
                         else
                              idmodif:=q.fieldbyname('DPOD_IDMODIF').AsString;
                              parametros.add('idModif_TJM_DOCUPAGO_OM_DETALLE=' + idmodif);
                    except
                         on e:Exception do begin
                              error:='Error al obtener el ultimo IDModif de la tabla de TJM_DOCUPAGO_OM_DETALLE: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;


                    if continuar then begin

                         ServidorEgresos:= fmain.configuracionJarmich('EGRESOS','SERVIDOR_EGRESOS', True, 'http://egresos.ramomichelle.com:97/gastos/', 'URL para sincronizar egresos');
                         url:=ServidorEgresos;

                         url := url + 'pagos/descargarDocuPago.php';


                         try
                              readserver := servr.Post(url, parametros);
                              error:=readserver;
                              Synchronize(InformarEstadoPagos);
                         except
                              on e:Exception do begin
                                   error:='Ocurrio un error al tratar de descargar la lista de camapañas: '+e.Message;
                                   Synchronize(InformarEstadoPagos);
                                   continuar:=false;
                              end;
                         end;
                    end;


                    if continuar then begin

                         JValue := TJSONObject.ParseJSONValue(readServer);
                         JArray := JValue as TJSONArray;

                         for ArrayElement in JArray do begin
                              if ArrayElement.GetValue<String>('ESTADO')='OK' then begin

                                   if ArrayElement.GetValue<String>('TJM_DOCUPAGO_TIPOS')<>'null' then begin

                                        JValue1 := TJSONObject.ParseJSONValue(ArrayElement.GetValue<String>('TJM_DOCUPAGO_TIPOS'));
                                        JArray1 := JValue1 as TJSONArray;


                                        for ArrayElement1 in JArray1 do begin
                                             q.Close;
                                             q.SQL.Clear;
                                             q.SQL.Add('UPDATE OR INSERT INTO TJM_DOCUPAGO_TIPOS (DPTI_ID,DPTI_DESCRIPCION,DPTI_IDMODIF)');
                                             q.SQL.Add('values (');
                                             q.sql.Add(''''+ArrayElement1.GetValue<String>('DPTI_ID')+''',');
                                             q.sql.Add(''''+ArrayElement1.GetValue<String>('DPTI_DESCRIPCION')+''',');
                                             q.sql.Add(''''+ArrayElement1.GetValue<String>('DPTI_IDMODIF')+'''');
                                             q.SQL.add(')');
                                             q.SQL.add('MATCHING (DPTI_ID)');


                                             try
                                                  q.ExecSQL;
                                             except
                                                  on e:Exception do begin
                                                       error:='Error al guadar en la tabla TJM_DOCUPAGO_TIPOS '+#13+e.message+#13+q.sql.text;
                                                       Synchronize(InformarEstadoPagos);

                                                  end;
                                             end;
                                        end;
                                   end;

                                   if ArrayElement.GetValue<String>('TJM_DOCUPAGO')<>'null' then begin
                                        JValue1 := TJSONObject.ParseJSONValue(ArrayElement.GetValue<String>('TJM_DOCUPAGO'));
                                        JArray1 := JValue1 as TJSONArray;

                                        for ArrayElement1 in JArray1 do begin
                                             q.Close;
                                             q.SQL.Clear;
                                             q.SQL.Add('UPDATE OR INSERT INTO TJM_DOCUPAGO (DOPA_SITIO'+
                                                       ',DOPA_ID,'+
                                                       'DOPA_FECHA,'+
                                                       'DOPA_TIPO,'+
                                                       'DOPA_CLAVE,'+
                                                       'DOPA_SITIO_SISCORH,'+
                                                       'DOPA_NUMERO,'+
                                                       'DOPA_PUESTO_ID,'+
                                                       'DOPA_NOMBRE,'+
                                                       'DOPA_APPATERNO,'+
                                                       'DOPA_APMATERNO,'+
                                                       'DOPA_MONTO_PARTICIPA,'+
                                                       'DOPA_ESTADO,'+
                                                       'DOPA_USU_ENTREGA,'+
                                                       'DOPA_FCH_ENTREGA,'+
                                                       'DOPA_USERMODIF,'+
                                                       'DOPA_IDMODIF)');
                                                       q.SQL.Add('values (');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_SITIO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_ID')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_FECHA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_TIPO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_CLAVE')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_SITIO_SISCORH')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_NUMERO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_PUESTO_ID')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_NOMBRE')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_APPATERNO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_APMATERNO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_MONTO_PARTICIPA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_ESTADO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_USU_ENTREGA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_FCH_ENTREGA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_USERMODIF')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DOPA_IDMODIF')+'''');

                                                       q.SQL.add(')');
                                                       q.SQL.add('MATCHING (DOPA_SITIO,DOPA_ID)');
                                             try
                                                  q.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       error:='Error al guadar en la tabla TJM_DOCUPAGO '+#13+e.message+#13+q.sql.text;
                                                       Synchronize(InformarEstadoPagos);
                                                  end;

                                             end;
                                        end;

                                   end;

                                   if ArrayElement.GetValue<String>('TJM_DOCUPAGO_OLIMPIADAS')<>'null' then begin

                                        JValue1 := TJSONObject.ParseJSONValue(ArrayElement.GetValue<String>('TJM_DOCUPAGO_OLIMPIADAS'));
                                        JArray1 := JValue1 as TJSONArray;

                                        for ArrayElement1 in JArray1 do begin
                                             q.Close;
                                             q.SQL.Clear;
                                             q.SQL.Add('UPDATE OR INSERT INTO TJM_DOCUPAGO_OLIMPIADAS (DPOL_SITIO,'+
                                                            'DPOL_ID,'+
                                                            'DPOL_PUESTO,'+
                                                            'DPOL_PERIODO_INI,'+
                                                            'DPOL_PERIODO_FIN,'+
                                                            'DPOL_VALOR_ORO,'+
                                                            'DPOL_VALOR_PLATA,'+
                                                            'DPOL_VALOR_BRONCE,'+
                                                            'DPOL_USSERMODIF,'+
                                                            'DPOL_IDMODIF)');
                                                       q.SQL.Add('values (');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_SITIO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_ID')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_PUESTO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_PERIODO_INI')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_PERIODO_FIN')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_VALOR_ORO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_VALOR_PLATA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_VALOR_BRONCE')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_USSERMODIF')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOL_IDMODIF')+'''');
                                                       q.SQL.add(')');
                                                       q.SQL.add('MATCHING (DPOL_SITIO,DPOL_ID)');

                                             try
                                                  q.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       error:='Error al guadar en la tabla TJM_DOCUPAGO_OLIMPIADAS '+#13+e.message+#13+q.sql.text;
                                                       Synchronize(InformarEstadoPagos);
                                                  end;

                                             end;
                                        end;

                                   end;

                                   if ArrayElement.GetValue<String>('TJM_DOCUPAGO_OM_DETALLE')<>'null' then begin

                                        JValue1 := TJSONObject.ParseJSONValue(ArrayElement.GetValue<String>('TJM_DOCUPAGO_OM_DETALLE'));
                                        JArray1 := JValue1 as TJSONArray;

                                        for ArrayElement1 in JArray1 do begin
                                             q.Close;
                                             q.SQL.Clear;
                                             q.SQL.Add('UPDATE OR INSERT INTO TJM_DOCUPAGO_OM_DETALLE (DPOD_SITIO,'+
                                                            'DPOD_ID,'+
                                                            'DPOD_NUM,'+
                                                            'DPOD_DESCRIPCION,'+
                                                            'DPOD_ORO,'+
                                                            'DPOD_PLATA,'+
                                                            'DPOD_BRONCE,'+
                                                            'DPOD_IMPORTE,'+
                                                            'DPOD_USERMODIF,'+
                                                            'DPOD_IDMODIF)');
                                                       q.SQL.Add('values (');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_SITIO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_ID')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_NUM')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_DESCRIPCION')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_ORO')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_PLATA')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_BRONCE')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_IMPORTE')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_USERMODIF')+''',');
                                                       q.sql.Add(''''+ArrayElement1.GetValue<String>('DPOD_IDMODIF')+'''');
                                                       q.SQL.add(')');
                                                       q.SQL.add('MATCHING (DPOD_SITIO,DPOD_ID)');

                                             try
                                                  q.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       error:='Error al guadar en la tabla TJM_DOCUPAGO_OM_DETALLE '+#13+e.message+#13+q.sql.text;
                                                       Synchronize(InformarEstadoPagos);
                                                  end;

                                             end;

                                        end;

                                   end;

                              end
                              else begin
                                   {label18.Caption:='Ocurrio un error en el lado del servidor, intente de nuevo';
                                   seguir:=false;
                                   msgk.Lanzar('Ocurrio un error en en el servidor general al buscar nuevos cambios',
                                                  'Mensaje del Servidor: '+#13+#13+ArrayElement.GetValue<String>('VALOR'),
                                                  'Error al solicitar folios',
                                                  mb_ok+mb_iconExclamation);
                                                  }
                              end;
                         end;
                    end;

                    //Subir informacion


                    //TJM_DOCUPAGO
                    recDocuPago:=Default(TJM_DOCUPAGO);
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select * from TJM_DOCUPAGO where DOPA_USERMODIF='''+sitio+''' and DOPA_IDMODIF>0');

                    try
                         q.Open;

                         JsonDocPago:=TJSONArray.Create;

                         while not q.Eof do begin
                              with recDocuPago do begin
                                   DOPA_SITIO:=q.FieldByName('DOPA_SITIO').AsString;
                                   DOPA_ID:=q.FieldByName('DOPA_ID').AsString;
                                   DOPA_FECHA:=formatdatetime('yyyy-mm-dd hh:nn:ss',q.FieldByName('DOPA_FECHA').AsDateTime);
                                   DOPA_TIPO:=q.FieldByName('DOPA_TIPO').AsString;
                                   DOPA_CLAVE:=q.FieldByName('DOPA_CLAVE').AsString;
                                   DOPA_SITIO_SISCORH:=q.FieldByName('DOPA_SITIO_SISCORH').AsString;
                                   DOPA_NUMERO:=q.FieldByName('DOPA_NUMERO').AsString;
                                   DOPA_PUESTO_ID:=q.FieldByName('DOPA_PUESTO_ID').AsString;
                                   DOPA_NOMBRE:=q.FieldByName('DOPA_NOMBRE').AsString;
                                   DOPA_APPATERNO:=q.FieldByName('DOPA_APPATERNO').AsString;
                                   DOPA_APMATERNO:=q.FieldByName('DOPA_APMATERNO').AsString;
                                   DOPA_MONTO_PARTICIPA:=q.FieldByName('DOPA_MONTO_PARTICIPA').AsString;
                                   DOPA_ESTADO:=q.FieldByName('DOPA_ESTADO').AsString;
                                   DOPA_USU_ENTREGA:=q.FieldByName('DOPA_USU_ENTREGA').AsString;
                                   DOPA_FCH_ENTREGA:=formatdatetime('yyyy-mm-dd hh:nn:ss',q.FieldByName('DOPA_FCH_ENTREGA').AsDateTime);
                                   DOPA_USERMODIF:=q.FieldByName('DOPA_USERMODIF').AsString;
                                   DOPA_IDMODIF:=q.FieldByName('DOPA_IDMODIF').AsString;

                                   JsonElement:=TJSONObject.Create;
                                   with jsonElement do begin
                                        addpair('DOPA_SITIO',DOPA_SITIO);
                                        addpair('DOPA_ID',DOPA_ID);
                                        addpair('DOPA_FECHA',DOPA_FECHA);
                                        addpair('DOPA_TIPO',DOPA_TIPO);
                                        addpair('DOPA_CLAVE',DOPA_CLAVE);
                                        addpair('DOPA_SITIO_SISCORH',DOPA_SITIO_SISCORH);
                                        addpair('DOPA_NUMERO',DOPA_NUMERO);
                                        addpair('DOPA_PUESTO_ID',DOPA_PUESTO_ID);
                                        addpair('DOPA_NOMBRE',DOPA_NOMBRE);
                                        addpair('DOPA_APPATERNO',DOPA_APPATERNO);
                                        addpair('DOPA_APMATERNO',DOPA_APMATERNO);
                                        addpair('DOPA_MONTO_PARTICIPA',DOPA_MONTO_PARTICIPA);
                                        addpair('DOPA_ESTADO',DOPA_ESTADO);
                                        addpair('DOPA_USU_ENTREGA',DOPA_USU_ENTREGA);
                                        addpair('DOPA_FCH_ENTREGA',DOPA_FCH_ENTREGA);
                                        addpair('DOPA_USERMODIF',DOPA_USERMODIF);
                                        addpair('DOPA_IDMODIF',DOPA_IDMODIF);

                                   end;

                                   JsonDocPago.AddElement(JsonElement);


                              end;
                              q.next;
                         end;

                    except
                         on e:Exception do begin
                              error:='Error al obtener registros para subir de TJM_DOCUPAGO: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;

                    //TJM_DOCUPAGO_OLIMPIADAS
                    recDocuPago_om:=Default(TJM_DOCUPAGO_OLIMPIADAS);
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select * from TJM_DOCUPAGO_OLIMPIADAS where DPOL_USSERMODIF='''+sitio+''' and DPOL_IDMODIF>0');

                    try
                         q.Open;

                         Jsondocupago_om:=TJSONArray.Create;

                         while not q.Eof do begin
                              with recDocuPago_om do begin
                                   DPOL_SITIO:=q.FieldByName('DPOL_SITIO').AsString;
                                   DPOL_ID:=q.FieldByName('DPOL_ID').AsString;
                                   DPOL_PUESTO:=q.FieldByName('DPOL_PUESTO').AsString;
                                   DPOL_PERIODO_INI:=q.FieldByName('DPOL_PERIODO_INI').AsString;
                                   DPOL_PERIODO_FIN:=q.FieldByName('DPOL_PERIODO_FIN').AsString;
                                   DPOL_VALOR_ORO:=q.FieldByName('DPOL_VALOR_ORO').AsString;
                                   DPOL_VALOR_PLATA:=q.FieldByName('DPOL_VALOR_PLATA').AsString;
                                   DPOL_VALOR_BRONCE:=q.FieldByName('DPOL_VALOR_BRONCE').AsString;
                                   DPOL_USSERMODIF:=q.FieldByName('DPOL_USSERMODIF').AsString;
                                   DPOL_IDMODIF:=q.FieldByName('DPOL_IDMODIF').AsString;


                                   JsonElement:=TJSONObject.Create;
                                   with jsonElement do begin
                                        addpair('DPOL_SITIO',DPOL_SITIO);
                                        addpair('DPOL_ID',DPOL_ID);
                                        addpair('DPOL_PUESTO',DPOL_PUESTO);
                                        addpair('DPOL_PERIODO_INI',DPOL_PERIODO_INI);
                                        addpair('DPOL_PERIODO_FIN',DPOL_PERIODO_FIN);
                                        addpair('DPOL_VALOR_ORO',DPOL_VALOR_ORO);
                                        addpair('DPOL_VALOR_PLATA',DPOL_VALOR_PLATA);
                                        addpair('DPOL_VALOR_BRONCE',DPOL_VALOR_BRONCE);
                                        addpair('DPOL_USSERMODIF',DPOL_USSERMODIF);
                                        addpair('DPOL_IDMODIF',DPOL_IDMODIF);
                                   end;

                                   Jsondocupago_om.AddElement(JsonElement);

                              end;
                              q.next;
                         end;

                    except
                         on e:Exception do begin
                              error:='Error al obtener seleccionar registros para subir  de TJM_DOCUPAGO_OLIMPIADAS: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;


                    //TJM_DOCUPAGO_OM_DETALLE
                    recDocuPago_om_det:=Default(TJM_DOCUPAGO_OM_DETALLE);
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('select * from TJM_DOCUPAGO_OM_DETALLE where DPOD_USERMODIF='''+sitio+''' and DPOD_IDMODIF>0');

                    try
                         q.Open;

                         Jsondocupago_om_det:=TJSONArray.Create;

                         while not q.Eof do begin
                              with recDocuPago_om_det do begin
                                   DPOD_SITIO:=q.FieldByName('DPOD_SITIO').AsString;
                                   DPOD_ID:=q.FieldByName('DPOD_ID').AsString;
                                   DPOD_NUM:=q.FieldByName('DPOD_NUM').AsString;
                                   DPOD_DESCRIPCION:=q.FieldByName('DPOD_DESCRIPCION').AsString;
                                   DPOD_ORO:=q.FieldByName('DPOD_ORO').AsString;
                                   DPOD_PLATA:=q.FieldByName('DPOD_PLATA').AsString;
                                   DPOD_BRONCE:=q.FieldByName('DPOD_BRONCE').AsString;
                                   DPOD_IMPORTE:=q.FieldByName('DPOD_IMPORTE').AsString;
                                   DPOD_USERMODIF:=q.FieldByName('DPOD_USERMODIF').AsString;
                                   DPOD_IDMODIF:=q.FieldByName('DPOD_IDMODIF').AsString;


                                   JsonElement:=TJSONObject.Create;
                                   with jsonElement do begin
                                        addpair('DPOD_SITIO',DPOD_SITIO);
                                        addpair('DPOD_ID',DPOD_ID);
                                        addpair('DPOD_NUM',DPOD_NUM);
                                        addpair('DPOD_DESCRIPCION',DPOD_DESCRIPCION);
                                        addpair('DPOD_ORO',DPOD_ORO);
                                        addpair('DPOD_PLATA',DPOD_PLATA);
                                        addpair('DPOD_BRONCE',DPOD_BRONCE);
                                        addpair('DPOD_IMPORTE',DPOD_IMPORTE);
                                        addpair('DPOD_USERMODIF',DPOD_USERMODIF);
                                        addpair('DPOD_IDMODIF',DPOD_IDMODIF);
                                   end;

                                   Jsondocupago_om_det.AddElement(JsonElement);

                              end;
                              q.next;
                         end;

                    except
                         on e:Exception do begin
                              error:='Error al seleccionar registros para subir de la tabla de TJM_DOCUPAGO_OM_DETALLE: ' + e.message+' '+q.SQL.Text;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;


                    parametros.Clear;
                    parametros.Add('JDOCP='+JsonDocPago.tostring);
                    parametros.Add('JDOCP_OM='+Jsondocupago_om.tostring);
                    parametros.Add('JDOCP_OM_DET='+Jsondocupago_om_det.tostring);

                    url:=servidorEgresos;

                    url := url + 'pagos/subirDocuPago.php';

                    try
                         readserver := servr.Post(url, parametros);

                         if readServer='OK' then begin

                         end;

                    except
                         on e:Exception do begin
                              error:='Ocurrio un error al tratar de descargar la lista de camapañas: '+e.Message;
                              Synchronize(InformarEstadoPagos);
                              continuar:=false;
                         end;
                    end;



                    if Assigned(q) then begin q.Close; freeAndnil(q); end;

                    if Assigned(base) then begin base.CloseDataSets; base.close; freeandnil(base); end;

                    if Assigned(servr) then FreeAndnil(servr);
                    if Assigned(parametros) then FreeAndNil(parametros);

               end
               else begin
                    error:='Error al crear la conexion con la base KEY: ' + conexiones.error;
                    Synchronize(InformarEstadoPagos);
               end;


               //timecam.Interval:=strToInt(self.configuracionJarmich('INTERVALO_CAMPAÑA', true, '7200000', 'Tiempo de espera entre chequeo de campañas'));



               error:='Terniba el hilo de revision de datos de Pagos';
               Synchronize(InformarEstadoPagos);

               Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );
           self.Destroy;

end;

procedure THPagos.InformarEstadoPagos;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoPagos.Lines.Count > 1000 then
      Fmain.memoPagos.Clear;

    if localError <> '' then begin
      fmain.memoPagos.Lines.Add(localError);
      Fmain.memoPagos.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoPagos.Lines.Add(localMensaje);
      Fmain.memoPagos.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

end.
