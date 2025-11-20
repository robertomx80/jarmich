unit UTHRankingHoy;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData;

type
  THRankingHoy = class(TThread)
  private
    { Private declarations }
    mensaje:String;
    strError:String;

    procedure InformarEstadoRanking;
  public
     conexiones:TTNsNames;
     sitio:String;
  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ THRankingHoy }

type
     TusuarioSiscorh=Record
          sitio,
          numero,
          asiste:String;
     end;

     TJM_OMIND_VENDEDOR=record
          OMVE_SITIO,
          OMVE_FECHA,
         OMVE_CLAVE ,
         OMVE_VENTATOTAL,
         OMVE_PIEZASTOTAL,
         OMVE_TICKETSTOTAL,
         OMVE_TP_MONTO ,
         OMVE_TP_PIEZAS ,
         OMVE_TP_MONTOBASE,
         OMVE_TP_PIEZASBASES,
         OMVE_MONTO_INCREMENTO,
         OMVE_PIEZAS_INCREMENTO,
         OMVE_MONTO_PARTICIPA,
         OMVE_PIEZAS_PARTICIPA:String;

         OMPA_SITIO_SISCORH,
         OMPA_NUM_SISCORH,
         OMPA_PUESTO,
         OMPA_ASISTENCIA:string;
     end;

     TJM_OMIND_SUCURSAL=record
          OMSU_SITIO,
          OMSU_FECHA,
          OMSU_VENTATOTAL,
          OMSU_PIEZASTOTAL,
          OMSU_TICKETSTOTAL,
          OMSU_TP_MONTO,
          OMSU_TP_PIEZAS,
          OMSU_TP_MONTOBASE,
          OMSU_TP_PIEZASBASE,
          OMSU_PRONOSTICOBASE,
          OMSU_MONTO_INCREMENTO,
          OMSU_PIEZAS_INCREMENTO,
          OMSU_MONTO_PARTICIPA,
          OMSU_PIEZAS_PARTICIPA,
          OMSU_PRONOSTICO_PARTICIPA,
          OMSU_PRONOSTICO_INCREMENTO,
          OMSU_PRONOSTICOINCBASE,
          OMSU_PRONOSTICOINC_PARTICIPA,
          OMSU_PRONOSTICOINC_INCREMENTO
          :string;

     end;

     TJM_OM_PARTICIPANTE=record
          OMPA_SITIO,
          OMPA_FECHA,
          OMPA_CLAVE,
          OMPA_SITIO_SISCORH,
          OMPA_NUM_SISCORH,
          OMPA_PUESTO,
          OMPA_ASISTENCIA:string;
     end;

     TLOG_OLIMPIADA = record
         LOGO_SITIO,
         LOGO_ID,
         LOGO_EQUIPO,
         LOGO_FECHA,
         LOGO_HORA,
         LOGO_USUARIO,
         LOGO_INTERFAZ,
         LOGO_DESCRIPCION,
         LOGO_EVENTO:String;
     end;

procedure THRankingHoy.Execute;
var
     base,base2,base3: TSQLConnection;
     qs,q,q1,qj: TSQLQuery;
     seguir: Boolean;
     fechabase,fechaobjetivo:Tdate;

     TD: TTransactionDesc;
     error:boolean;
     periodo1,periodo2:String;

     fechaAux:Tdate;
     auxFloat:real;
     participa:string;
     diasemana:Word;
     vpm:real;


     registroVendedor:TJM_OMIND_VENDEDOR;
     RegistroTienda:TJM_OMIND_SUCURSAL;


     vendedores:TstringList;
     listav:TstringList;
     I: Integer;
     vpms:real;

procedure slog(proceso,evento:String);
var
     base: TSQLConnection;
     q1: TSQLQuery;
     seguir: Boolean;

begin
     try
          q1 := TSQLQuery.Create(nil);

          if conexiones.obteneryconectar('JARMICH', base) then begin
               q1.SQLConnection := base;
               q1.close;
               q1.sql.Clear;
               q1.sql.Add('INSERT INTO TLOG (LOG_ID,LOG_PROCESO,LOG_EVENTO)');
               Q1.SQL.Add('VALUES ((SELECT NEXT VALUE FOR TLOG_LOG_ID_GEN FROM RDB$DATABASE),'''+proceso+''','''+evento+''')');
               q1.ExecSQL;

          end;
     except
          on e:exception do begin
               mensaje:='Error al insertar en TLOG: '+e.message+#13+#13+q1.sql.text;
               synchronize(informarEstadoRanking);

          end;
     end;
end;

function subirRanking2:boolean;

var
    q,q1,qs:TsqlQuery;

    JsonElement:TjsonObject;

    jsonTienda,
    jsonVendedor,
    jsonParticipa,
    jsonLog:TJSONArray;


    regTienda:TJM_OMIND_SUCURSAL;
    regVendedor:TJM_OMIND_VENDEDOR;
    regParticipa:TJM_OM_PARTICIPANTE;
    registroLog:tlog_olimpiada;



    conex:TidHttp;
    parametros:TStringList;
    readServer:String;

     JSonValue:TJSonValue;

     JArray: TJSONArray;
     JValue, ArrayElement,JValue2: TJSonValue;

     JArray1: TJSONArray;
     JValue1, ArrayElement1: TJSonValue;

     contador:integer;

     seguir:boolean;


begin
     slog('RANKINGTR','Inicia Subir reglas Tiempo Real');
     seguir:=true;
     mensaje:='Entra SINCRO hilo ranking Tiempo Real';
     synchronize(informarEstadoRanking);


     q:=TsqlQuery.Create(nil);
     q1:=TsqlQuery.Create(nil);
     qS:=TsqlQuery.Create(nil);


     slog('RANKINGTR','Arma conexiones');
     if conexiones.obteneryconectar('JARMICH', base) then begin
          q.SQLConnection := base;
          q1.SQLConnection := base;
     end
     else
          seguir:=false;

     if conexiones.obteneryconectar('SISTEMA', base2) then begin
          qs.SQLConnection := base2;
     end
     else
          seguir:=false;

     q.Close;
     q.SQl.Clear;

     slog('RANKINGTR','Obtener datos para subir');

     //Nuevas tablas
     if seguir then begin
          jsonTienda:=TJSONArray.Create;
          regTienda:=Default(TJM_OMIND_SUCURSAL);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_OMIND_SUCURSAL_TR where OMSU_SINCRO=''NO''');

          try
               q.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de TJM_OMIND_SUCURSAL'+#13+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+q.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;

          while seguir and (not q.Eof) do begin

               with regTienda do begin
                    OMSU_SITIO:=q.FieldByName('OMSU_SITIO').AsString;
                    OMSU_FECHA:=formatDateTime('yyyy-mm-dd',q.FieldByName('OMSU_FECHA').AsDateTime);
                    OMSU_VENTATOTAL:=q.FieldByName('OMSU_VENTATOTAL').AsString;
                    OMSU_PIEZASTOTAL:=q.FieldByName('OMSU_PIEZASTOTAL').AsString;
                    OMSU_TICKETSTOTAL:=q.FieldByName('OMSU_TICKETSTOTAL').AsString;
                    OMSU_TP_MONTO:=q.FieldByName('OMSU_TP_MONTO').AsString;
                    OMSU_TP_PIEZAS:=q.FieldByName('OMSU_TP_PIEZAS').AsString;
                    OMSU_TP_MONTOBASE:=q.FieldByName('OMSU_TP_MONTOBASE').AsString;
                    OMSU_TP_PIEZASBASE:=q.FieldByName('OMSU_TP_PIEZASBASE').AsString;
                    OMSU_PRONOSTICOBASE:=q.FieldByName('OMSU_PRONOSTICOBASE').AsString;
                    OMSU_MONTO_INCREMENTO:=q.FieldByName('OMSU_MONTO_INCREMENTO').AsString;
                    OMSU_PIEZAS_INCREMENTO:=q.FieldByName('OMSU_PIEZAS_INCREMENTO').AsString;
                    OMSU_MONTO_PARTICIPA:=q.FieldByName('OMSU_MONTO_PARTICIPA').AsString;
                    OMSU_PIEZAS_PARTICIPA:=q.FieldByName('OMSU_PIEZAS_PARTICIPA').AsString;
                    OMSU_PRONOSTICO_PARTICIPA:=q.FieldByName('OMSU_PRONOSTICO_PARTICIPA').AsString;
                    OMSU_PRONOSTICO_INCREMENTO:=q.FieldByName('OMSU_PRONOSTICO_INCREMENTO').AsString;

                    OMSU_PRONOSTICOINCBASE:=q.FieldByName('OMSU_PRONOSTICOINCBASE').AsString;
                    OMSU_PRONOSTICOINC_PARTICIPA:=q.FieldByName('OMSU_PRONOSTICOINC_PARTICIPA').AsString;
                    OMSU_PRONOSTICOINC_INCREMENTO:=q.FieldByName('OMSU_PRONOSTICOINC_INCREMENTO').AsString;

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('OMSU_SITIO',OMSU_SITIO);
                         addpair('OMSU_FECHA',OMSU_FECHA);
                         addpair('OMSU_VENTATOTAL',OMSU_VENTATOTAL);
                         addpair('OMSU_PIEZASTOTAL',OMSU_PIEZASTOTAL);
                         addpair('OMSU_TICKETSTOTAL',OMSU_TICKETSTOTAL);
                         addpair('OMSU_TP_MONTO',OMSU_TP_MONTO);
                         addpair('OMSU_TP_PIEZAS',OMSU_TP_PIEZAS);
                         addpair('OMSU_TP_MONTOBASE',OMSU_TP_MONTOBASE);
                         addpair('OMSU_TP_PIEZASBASE',OMSU_TP_PIEZASBASE);
                         addpair('OMSU_PRONOSTICOBASE',OMSU_PRONOSTICOBASE);
                         addpair('OMSU_MONTO_INCREMENTO',OMSU_MONTO_INCREMENTO);
                         addpair('OMSU_PIEZAS_INCREMENTO',OMSU_PIEZAS_INCREMENTO);
                         addpair('OMSU_MONTO_PARTICIPA',OMSU_MONTO_PARTICIPA);
                         addpair('OMSU_PIEZAS_PARTICIPA',OMSU_PIEZAS_PARTICIPA);
                         addpair('OMSU_PRONOSTICO_PARTICIPA',OMSU_PRONOSTICO_PARTICIPA);
                         addpair('OMSU_PRONOSTICO_INCREMENTO',OMSU_PRONOSTICO_INCREMENTO);

                         addpair('OMSU_PRONOSTICOINCBASE',OMSU_PRONOSTICOINCBASE);
                         addpair('OMSU_PRONOSTICOINC_PARTICIPA',OMSU_PRONOSTICOINC_PARTICIPA);
                         addpair('OMSU_PRONOSTICOINC_INCREMENTO',OMSU_PRONOSTICOINC_INCREMENTO);

                    end;

                    jsonTienda.AddElement(JsonElement);
               end;
               q.Next;
          end;
     end;

     //Vendedor
     if seguir then begin
          jsonVendedor:=TJSONArray.Create;
          regVendedor:=Default(TJM_OMIND_VENDEDOR);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_OMIND_VENDEDOR_TR where OMVE_SINCRO=''NO''');

          try
               q.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de TJM_OMIND_VENDEDOR'+#13+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+q.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;

          while seguir and (not q.Eof) do begin

               with regVendedor do begin
                    OMVE_SITIO:=q.FieldByName('OMVE_SITIO').AsString;
                    OMVE_FECHA:=formatdatetime('yyyy-mm-dd',q.FieldByName('OMVE_FECHA').AsDateTime);
                    OMVE_CLAVE:=q.FieldByName('OMVE_CLAVE').AsString;
                    OMVE_VENTATOTAL:=q.FieldByName('OMVE_VENTATOTAL').AsString;
                    OMVE_PIEZASTOTAL:=q.FieldByName('OMVE_PIEZASTOTAL').AsString;
                    OMVE_TICKETSTOTAL:=q.FieldByName('OMVE_TICKETSTOTAL').AsString;
                    OMVE_TP_MONTO:=q.FieldByName('OMVE_TP_MONTO').AsString;
                    OMVE_TP_PIEZAS:=q.FieldByName('OMVE_TP_PIEZAS').AsString;
                    OMVE_TP_MONTOBASE:=q.FieldByName('OMVE_TP_MONTOBASE').AsString;
                    OMVE_TP_PIEZASBASES:=q.FieldByName('OMVE_TP_PIEZASBASE').AsString;
                    OMVE_MONTO_INCREMENTO:=q.FieldByName('OMVE_MONTO_INCREMENTO').AsString;
                    OMVE_PIEZAS_INCREMENTO:=q.FieldByName('OMVE_PIEZAS_INCREMENTO').AsString;
                    OMVE_MONTO_PARTICIPA:=q.FieldByName('OMVE_MONTO_PARTICIPA').AsString;
                    OMVE_PIEZAS_PARTICIPA:=q.FieldByName('OMVE_PIEZAS_PARTICIPA').AsString;

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('OMVE_SITIO',OMVE_SITIO);
                         addpair('OMVE_FECHA',OMVE_FECHA);
                         addpair('OMVE_CLAVE',OMVE_CLAVE);
                         addpair('OMVE_VENTATOTAL',OMVE_VENTATOTAL);
                         addpair('OMVE_PIEZASTOTAL',OMVE_PIEZASTOTAL);
                         addpair('OMVE_TICKETSTOTAL',OMVE_TICKETSTOTAL);
                         addpair('OMVE_TP_MONTO',OMVE_TP_MONTO);
                         addpair('OMVE_TP_PIEZAS',OMVE_TP_PIEZAS);
                         addpair('OMVE_TP_MONTOBASE',OMVE_TP_MONTOBASE);
                         addpair('OMVE_TP_PIEZASBASE',OMVE_TP_PIEZASBASES);
                         addpair('OMVE_PIEZAS_INCREMENTO',OMVE_PIEZAS_INCREMENTO);
                         addpair('OMVE_MONTO_INCREMENTO',OMVE_MONTO_INCREMENTO);
                         addpair('OMVE_PIEZAS_INCREMENTO',OMVE_PIEZAS_INCREMENTO);
                         addpair('OMVE_MONTO_PARTICIPA',OMVE_MONTO_PARTICIPA);
                         addpair('OMVE_PIEZAS_PARTICIPA',OMVE_PIEZAS_PARTICIPA);
                    end;

                    JsonVendedor.AddElement(JsonElement);
               end;
               q.Next;
          end;
     end;

     //Participantes

     if seguir then begin
          jsonParticipa:=TJSONArray.Create;
          regParticipa:=Default(TJM_OM_PARTICIPANTE);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_OM_PARTICIPANTE_TR where OMPA_SINCRO=''NO''');

          try
               q.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de TJM_OM_PARTICIPANTE'+#13+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+q.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;

          while seguir and (not q.Eof) do begin

               with regParticipa do begin
                    OMPA_SITIO:=q.FieldByName('OMPA_SITIO').AsString;
                    OMPA_FECHA:=formatDateTime('yyyy-mm-dd',q.FieldByName('OMPA_FECHA').AsDateTime);
                    OMPA_CLAVE:=q.FieldByName('OMPA_CLAVE').AsString;
                    OMPA_SITIO_SISCORH:=q.FieldByName('OMPA_SITIO_SISCORH').AsString;
                    OMPA_NUM_SISCORH:=q.FieldByName('OMPA_NUM_SISCORH').AsString;
                    OMPA_PUESTO:=q.FieldByName('OMPA_PUESTO').AsString;
                    OMPA_ASISTENCIA:=q.FieldByName('OMPA_ASISTENCIA').AsString;

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('OMPA_SITIO',OMPA_SITIO);
                         addpair('OMPA_FECHA',OMPA_FECHA);
                         addpair('OMPA_CLAVE',OMPA_CLAVE);
                         addpair('OMPA_SITIO_SISCORH',OMPA_SITIO_SISCORH);
                         addpair('OMPA_NUM_SISCORH',OMPA_NUM_SISCORH);
                         addpair('OMPA_PUESTO',OMPA_PUESTO);
                         addpair('OMPA_ASISTENCIA',OMPA_ASISTENCIA);
                    end;

                    jsonParticipa.AddElement(JsonElement);
               end;
               q.Next;
          end;
     end;


     //LOG olimpiadas
     if seguir then begin
          jsonLog:=TJSONArray.Create;
          registroLog:=Default(TLOG_OLIMPIADA);

          qs.Close;
          qs.SQL.Clear;
          qs.SQL.Add('select * from TLOG_OLIMPIADA where LOGO_SINCRO=''NO''');

          try
               qs.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de TLOG_OLIMPIADA'+#13+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+qs.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;

          while seguir and (not qs.Eof) do begin

               with registroLog do begin
                    LOGO_SITIO:=qs.FieldByName('LOGO_SITIO').AsString;
                    LOGO_ID:=qs.FieldByName('LOGO_ID').AsString;
                    LOGO_EQUIPO:=qs.FieldByName('LOGO_EQUIPO').AsString;
                    LOGO_FECHA:=formatDateTime('yyyy-mm-dd',qs.FieldByName('LOGO_FECHA').AsDateTime);
                    LOGO_HORA:=formatDateTime('hh:nn:ss',qs.FieldByName('LOGO_HORA').AsDateTime);
                    LOGO_USUARIO:=qs.FieldByName('LOGO_USUARIO').AsString;
                    LOGO_INTERFAZ:=qs.FieldByName('LOGO_INTERFAZ').AsString;
                    LOGO_DESCRIPCION:=qs.FieldByName('LOGO_DESCRIPCION').AsString;
                    LOGO_EVENTO:=qs.FieldByName('LOGO_EVENTO').AsString;

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('LOGO_SITIO',LOGO_SITIO);
                         addpair('LOGO_ID',LOGO_ID);
                         addpair('LOGO_EQUIPO',LOGO_EQUIPO);
                         addpair('LOGO_FECHA',LOGO_FECHA);
                         addpair('LOGO_HORA',LOGO_HORA);
                         addpair('LOGO_USUARIO',LOGO_USUARIO);
                         addpair('LOGO_INTERFAZ',LOGO_INTERFAZ);
                         addpair('LOGO_DESCRIPCION',LOGO_DESCRIPCION);
                         addpair('LOGO_EVENTO',LOGO_EVENTO);
                    end;

                    jsonLog.AddElement(JsonElement);
               end;
               qs.Next;
          end;
     end;

     slog('RANKINGTR','Prepara conexion a servidor');
     if seguir then begin

          parametros:=TstringList.Create;
          parametros.Add('jsonTienda='+JsonTienda.ToString);
          parametros.Add('jsonVendedor='+JsonVendedor.ToString);
          parametros.Add('jsonParticipa='+JsonParticipa.ToString);
          parametros.Add('jsonLog='+jsonLog.ToString);

          //application.MessageBox(pchar(jsonLog.ToString),'',0);
          conex:=Tidhttp.Create(nil);
          conex.ReadTimeout:=0;

          try
               slog('RANKINGTR','Subir Ranking Tiempo Real');

               mensaje:=parametros.Text;
               synchronize(informarEstadoRanking);

               readServer:=conex.Post('http://egresos.ramomichelle.com:97/estventas/subirRankingTR2.php',parametros);
               slog('RANKINGTR','Raking tiempo real actualizado');


               mensaje:='READSERVER-'+readserver;
               synchronize(informarEstadoRanking);

               JValue := TJSONObject.ParseJSONValue(readServer);
               JArray := JValue as TJSONArray;

               for ArrayElement in JArray do begin

                   if ArrayElement.GetValue<String>('ESTADO')='OK' then begin

                        for jValue2 in jsonLog do begin
                               qs.Close;
                               qs.SQL.Clear;
                               qs.SQL.Add('UPDATE TLOG_OLIMPIADA SET LOGO_SINCRO=''SI'' WHERE ');
                               Qs.SQL.Add('LOGO_SITIO='''+jValue2.GetValue<String>('LOGO_SITIO')+''' AND ');
                               Qs.SQL.Add('LOGO_ID='''+jValue2.GetValue<String>('LOGO_ID')+'''');

                               try
                                   Qs.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TLOG_OLIMPIADA como sincronizada'+#13+
                                                     'Sentencai SQL: '+qs.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                                     synchronize(informarEstadoRanking);

                                   end;

                               end;
                        end;

                        for jValue2 in jsonTienda do begin
                               q1.Close;
                               q1.SQL.Clear;
                               q1.SQL.Add('UPDATE TJM_OMIND_SUCURSAL_TR SET OMSU_SINCRO=''SI'' WHERE ');
                               q1.SQL.Add('OMSU_SITIO='''+jValue2.GetValue<String>('OMSU_SITIO')+''' AND ');
                               q1.SQL.Add('OMSU_FECHA='''+jValue2.GetValue<String>('OMSU_FECHA')+'''');

                               try
                                   q1.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TJM_OMIND_SUCURSAL_TR como sincronizada'+#13+
                                                     'Sentencai SQL: '+q1.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                                     synchronize(informarEstadoRanking);

                                   end;

                               end;
                        end;

                        for jValue2 in JsonVendedor do begin
                               q1.Close;
                               q1.SQL.Clear;
                               q1.SQL.Add('UPDATE TJM_OMIND_VENDEDOR_TR SET OMVE_SINCRO=''SI'' WHERE ');
                               q1.SQL.Add('OMVE_SITIO='''+jValue2.GetValue<String>('OMVE_SITIO')+''' AND ');
                               q1.SQL.Add('OMVE_FECHA='''+jValue2.GetValue<String>('OMVE_FECHA')+''' AND');
                               q1.SQL.Add('OMVE_CLAVE='''+jValue2.GetValue<String>('OMVE_CLAVE')+'''');

                               try
                                   q1.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TJM_OMIND_VENDEDOR_TR como sincronizada'+#13+
                                                     'Sentencai SQL: '+q1.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                                     synchronize(informarEstadoRanking);

                                   end;

                               end;
                        end;

                        for jValue2 in jsonParticipa do begin
                               q1.Close;
                               q1.SQL.Clear;
                               q1.SQL.Add('UPDATE TJM_OM_PARTICIPANTE_TR SET OMPA_SINCRO=''SI'' WHERE ');
                               q1.SQL.Add('OMPA_SITIO='''+jValue2.GetValue<String>('OMPA_SITIO')+''' AND ');
                               q1.SQL.Add('OMPA_FECHA='''+jValue2.GetValue<String>('OMPA_FECHA')+''' AND');
                               q1.SQL.Add('OMPA_CLAVE='''+jValue2.GetValue<String>('OMPA_CLAVE')+'''');

                               try
                                   q1.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TJM_OM_PARTICIPANTE_TR como sincronizada'+#13+
                                                     'Sentencai SQL: '+q1.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                                     synchronize(informarEstadoRanking);

                                   end;

                               end;
                        end;

                   end
                   else begin
                        mensaje:='Ocurrio un error en el lado del servidor '+#13+
                                   'Mensaje del Servidor: '+#13+#13+ArrayElement.GetValue<String>('VALOR');
                                   synchronize(informarEstadoRanking);

                        slog('RANKINGTR','El servidor regreso un mensaje de error '+ArrayElement.GetValue<String>('VALOR'));


                   end;

               end;


          except
               on e:exception do begin
                    seguir:=false;
                    slog('RANKINGTR','Error al subir rangkin tiempo real '+e.Message);
                    mensaje:='Ocurrio un error al conectarse con el servidor archvo subirRankingTR2'+#13+#13+
                            'Verifique que tenga conexión, es posible tambien que el servidor general no esté disponible en este momento'+#13+
                            'Intente de nuevo mas tarde, si el problema persiste solicite soporte con un tecnico del departamentge de T.I'+#13+
                            'Mensaje del Sistema: '+#13+e.Message;
                            synchronize(informarEstadoRanking);
               end;
          end;

     end;

     jsonLog.Free;

     JsonValue.Free;
     JArray.Free;

     freeAndnil(conex);
     freeAndNil(parametros);


     q.Close;
     freeAndNil(q);

     q1.Close;
     freeAndNil(q1);

     slog('RANKINGTR','Termina subir reglas en tiempo real');

     mensaje:='Termina Posiciones hoy';
     synchronize(informarEstadoRanking);

     result:=seguir;

end;


begin

    slog('RANKINGTR','Inicia Timer');

    error:=false;

    mensaje:='Inicia procedimiento ranking';
    synchronize(informarEstadoRanking);
    q := TSQLQuery.Create(nil);
    q1 := TSQLQuery.Create(nil);
    qj := TSQLQuery.Create(nil);
    qs := TSQLQuery.Create(nil);


    seguir := true;

     if conexiones.obteneryconectar('JARMICH', base) then begin
          qj.SQLConnection := base;
     end
     else
          seguir:=false;

     if conexiones.obteneryconectar('SISTEMA', base2) then begin
          q.SQLConnection := base2;
          q1.SQLConnection := base2;

     end
     else
          seguir:=false;

     if conexiones.obteneryconectar('SISCORH', base3) then begin
          qs.SQLConnection:=base3;

     end
     else
          seguir:=false;

    slog('RANKINGTR','Arma Conexiones');



     if seguir then begin

          fechaobjetivo:=now;
          fechaBase:=now;

     end;

     if seguir then begin
          fechaAux:=fechaobjetivo;
          fechaAux:=incYear(fechaAux,-1);

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('SELECT * FROM TJM_RANKING_VPM WHERE RKPM_SITIO='''+sitio+''' and RKPM_ANIO='+formatdatetime('yyyy',fechaAux)+' and RKPM_MES='+formatdatetime('mm',fechaAux));

          try
               QJ.Open;
          except
               on e:Exception do begin
                    mensaje:='Ocurrio un error al obtener el estradistico de venta promedio'+#13+
                                             'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                             'Sentencia SQL: '+#13+q.sql.Text;
                                             synchronize(informarEstadoRanking);
                                   seguir:=false;
               end;
          end;

          vpm:=qj.FieldByName('RKPM_PROMEDIO').Asfloat;
          slog('RANKINGTR','Buscar VPM');
     end;


     if seguir then begin
          diaSemana:=DayOfWeek(fechaobjetivo);
          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('SELECT * FROM TJM_VENTA_DIASSEMANA WHERE ESTA_SITIO='''+sitio+''' and ESTA_ANIO='+formatdatetime('yyyy',fechaAux)+' and ESTA_MES='+formatdatetime('mm',fechaAux)+' and ESTA_DIASEMANA='''+inttostr(diaSemana)+'''');
          QJ.Open;
          vpms:=qj.FieldByName('ESTA_MONTOPROMEDIO').Asfloat;
          slog('RANKINGTR','Buscar vpms');

     end;

     if seguir then begin
          slog('RANKINGTR','Aplicar Reglas Olimpiadas');
          while fechabase <= fechaobjetivo do begin
                seguir:=true;

                if seguir then begin
                     vendedores:=TstringList.Create;
                     listav:=TstringList.Create;

                     q.SQL.Add('SELECT PERS_PUSUARIO FROM TPERSONAL WHERE PERS_ACTIVO=''S'' AND PERS_ROL=''VENDEDOR''');

                      try
                           q.Open;
                      except
                           on e:exception do begin
                                   mensaje:='Ocurrio un error al obtener la lista de vendedores'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+q.sql.Text;
                                                            synchronize(informarEstadoRanking);
                                                  seguir:=false;
                           end;
                      end;

                      if seguir then begin

                           while not q.Eof do begin
                                vendedores.Add(q.FieldByName('PERS_PUSUARIO').asstring);

                                listav.Add(''''+(q.FieldByName('PERS_PUSUARIO').asstring)+'''');

                                q.Next;

                                if not q.Eof then
                                   listav.Add(',');

                           end;

                           //vendedores.SaveToFile('vendedores.txt');

                           TD.TransactionID := 1;
                           TD.IsolationLevel := xilREADCOMMITTED;
                           qj.SQLConnection.StartTransaction(td);


                           for I := 0  to vendedores.Count-1 do begin

                                registroVendedor:=Default(TJM_OMIND_VENDEDOR);

                                qs.Close;
                                qs.SQL.Clear;
                                qs.SQL.Add('SELECT * FROM TEMPLEADO WHERE EMP_CODBARRA='''+vendedores[i]+''' AND EMP_PUE_ID NOT IN (101,115,102,99,5,88,89,4) and emp_activo=''SI''');


                                try
                                     QS.Open;
                                except
                                     on e:exception do begin
                                          mensaje:='Ocurrio un error al obtener los datos de empleado de siscorh'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+qs.sql.Text;
                                                            synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                     end;
                                end;

                                if seguir then begin

                                     if qs.IsEmpty then
                                        continue
                                     else begin

                                        registroVendedor.OMPA_SITIO_SISCORH:=qs.FieldByName('emp_sitio').AsString;
                                        registroVendedor.OMPA_NUM_SISCORH:=qs.FieldByName('emp_num').AsString;

                                        case qs.FieldByName('emp_pue_id').AsInteger of
                                             101,115,102,99,5,88,89,4:registroVendedor.OMPA_PUESTO:='ENCARGADO';
                                             135,1,90,84:registroVendedor.OMPA_PUESTO:='VENDEDOR'
                                        else
                                             registroVendedor.OMPA_PUESTO:='OTROS'

                                        end;
                                     end;

                                     if seguir then begin
                                          qs.Close;
                                          qs.SQL.Clear;
                                          qs.SQL.Add('select * from treloj where rel_fecha='''+formatDateTime('yyyy-mm-dd',fechabase)+''' and  rel_emp_sitio='''+registroVendedor.OMPA_SITIO_SISCORH+''' and rel_emp_num='''+registroVendedor.OMPA_NUM_SISCORH+'''');

                                          try
                                             qs.Open;
                                          except
                                             on e:Exception do begin
                                                  mensaje:='Ocurrio un error al consultar el registro de TRLOJ'+#13+
                                                       'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                       'Sentencia SQL: '+#13+qs.sql.Text;
                                                       synchronize(informarEstadoRanking);
                                             seguir:=false;
                                             end;
                                          end;

                                          if qs.IsEmpty then
                                               registroVendedor.OMPA_ASISTENCIA:='NO'
                                          else
                                               registroVendedor.OMPA_ASISTENCIA:='SI'
                                     end;

                                     if seguir then begin

                                             registroVendedor.OMVE_SITIO:=sitio;
                                             registroVendedor.OMVE_FECHA:=formatdatetime('yyyy-mm-dd',fechabase);
                                             registroVendedor.OMVE_CLAVE:=vendedores[i];

                                             q1.Close;
                                             q1.SQL.Clear;
                                             q1.SQL.Add(
                                                  'select sitio,fecha,clave,sum(monto) venta, sum(cantidad) piezas, count(*) tickets,'+#13+
                                                   'sum(monto)/count(*) promediomonto, sum(cast(cantidad as float))/count(*) promediopiezas'+#13+
                                                   'from '+#13+
                                                   '(select max(vent_sitio) sitio,  max(vent_fecha) fechahora,  detv_tmov tmov, detv_nventas folio,'+#13+
                                                   'max(detv_vendedor) clave, sum(detv_cantidad) cantidad, sum((detv_precio-detv_desc)*detv_cantidad) monto,'+#13+
                                                   'cast (max(vent_fecha) as date) fecha from tventas left outer join tdetventas on vent_sitio=detv_sitio and vent_bodega=detv_bodega and'+#13+
                                                   'vent_tmov=detv_tmov and vent_nventa=detv_nventas where vent_cancel=''N'' and  '+#13+
                                                   'vent_fecha >= '''+formatdatetime('yyyy-mm-dd 00:00:00:000',fechabase)+''' and vent_fecha<='''+formatdatetime('yyyy-mm-dd 23:59:59:999',fechabase)+''' and  detv_vendedor='''+registroVendedor.OMVE_CLAVE+''''+#13+
                                                   'group by detv_tmov, detv_nventas) group by sitio, fecha, clave'
                                             );

                                             try

                                                  q1.Open;

                                                  if not q1.IsEmpty then begin

                                                       registroVendedor.OMVE_VENTATOTAL:=formatfloat('0.00',q1.FieldByName('venta').Asfloat);
                                                       registroVendedor.OMVE_TICKETSTOTAL:=formatfloat('0.00',q1.FieldByName('tickets').asFloat);

                                                       registroVendedor.OMVE_TP_MONTO:=formatfloat('0.00',q1.FieldByName('promediomonto').asFloat);
                                                       registroVendedor.OMVE_MONTO_INCREMENTO:=formatfloat('0.0000',q1.FieldByName('promediomonto').asfloat/vpm);
                                                       registroVendedor.OMVE_TP_MONTOBASE:=formatfloat('0.00',vpm);

                                                       registroVendedor.OMVE_PIEZASTOTAL:=q1.FieldByName('piezas').AsString;
                                                       registroVendedor.OMVE_TP_PIEZAS:=q1.FieldByName('promediopiezas').AsString;
                                                       registroVendedor.OMVE_TP_PIEZASBASES:='2.20';
                                                       registroVendedor.OMVE_PIEZAS_INCREMENTO:=formatfloat('0.0000',strTofloat(registroVendedor.OMVE_TP_PIEZAS)/2.20);


                                                       if q1.FieldByName('promediomonto').asfloat>=(vpm*1.2) then
                                                            registroVendedor.OMVE_MONTO_PARTICIPA:='SI'
                                                       else
                                                            registroVendedor.OMVE_MONTO_PARTICIPA:='NO';

                                                       if strToFloat(registroVendedor.OMVE_TP_PIEZAS)>=2.2 then
                                                                 registroVendedor.OMVE_PIEZAS_PARTICIPA:='SI'
                                                       else
                                                            registroVendedor.OMVE_PIEZAS_PARTICIPA:='NO';

                                                       if (registroVendedor.OMPA_PUESTO='VENDEDOR') and  ( strtofloat(registroVendedor.OMVE_TICKETSTOTAL)<10) then begin
                                                            registroVendedor.OMVE_MONTO_PARTICIPA:='NO';
                                                            registroVendedor.OMVE_PIEZAS_PARTICIPA:='NO';
                                                       end;

                                                       if (registroVendedor.OMPA_PUESTO='OTROS') and  (strtofloat(registroVendedor.OMVE_TICKETSTOTAL)<5) then begin
                                                            registroVendedor.OMVE_MONTO_PARTICIPA:='NO';
                                                            registroVendedor.OMVE_PIEZAS_PARTICIPA:='NO';
                                                       end;
                                                  end
                                                  else begin
                                                       registroVendedor.OMVE_VENTATOTAL:='0.00';
                                                       registroVendedor.OMVE_TICKETSTOTAL:='0.00';

                                                       registroVendedor.OMVE_TP_MONTO:='0.00';
                                                       registroVendedor.OMVE_MONTO_INCREMENTO:='0.00';
                                                       registroVendedor.OMVE_TP_MONTOBASE:='0.00';

                                                       registroVendedor.OMVE_PIEZASTOTAL:='0.00';
                                                       registroVendedor.OMVE_TP_PIEZAS:='0.00';
                                                       registroVendedor.OMVE_TP_PIEZASBASES:='0.00';
                                                       registroVendedor.OMVE_PIEZAS_INCREMENTO:='0.00';

                                                       registroVendedor.OMVE_MONTO_PARTICIPA:='NO';

                                                       registroVendedor.OMVE_PIEZAS_PARTICIPA:='NO';
                                                  end;

                                             except
                                                  on e:exception do begin
                                                      mensaje:='Ocurrio un error al calcular informacion de venta promedio'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+q1.sql.Text;
                                                            synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  end;
                                             end;
                                     end;

                                     if seguir then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('UPDATE OR INSERT INTO TJM_OMIND_VENDEDOR_TR ('+#13+
                                                      'OMVE_SITIO,'+#13+
                                                      'OMVE_FECHA,'+#13+
                                                      'OMVE_CLAVE,'+#13+
                                                      'OMVE_VENTATOTAL,'+#13+
                                                      'OMVE_PIEZASTOTAL,'+#13+
                                                      'OMVE_TICKETSTOTAL,'+#13+
                                                      'OMVE_TP_MONTO,'+#13+
                                                      'OMVE_TP_PIEZAS,'+#13+
                                                      'OMVE_TP_MONTOBASE,'+#13+
                                                      'OMVE_TP_PIEZASBASE,'+#13+
                                                      'OMVE_MONTO_INCREMENTO,'+#13+
                                                      'OMVE_PIEZAS_INCREMENTO,'+#13+
                                                      'OMVE_MONTO_PARTICIPA,'+#13+
                                                      'OMVE_PIEZAS_PARTICIPA)');

                                        qj.SQL.Add('VALUES (');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_SITIO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_FECHA+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_CLAVE+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_VENTATOTAL+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_PIEZASTOTAL+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_TICKETSTOTAL+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_TP_MONTO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_TP_PIEZAS+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_TP_MONTOBASE+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_TP_PIEZASBASES+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_MONTO_INCREMENTO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_PIEZAS_INCREMENTO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_MONTO_PARTICIPA+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_PIEZAS_PARTICIPA+'''');
                                        qj.SQL.Add(')');
                                        qj.SQL.Add('MATCHING (OMVE_SITIO,OMVE_FECHA,OMVE_CLAVE)');

                                        try
                                             qj.ExecSQL
                                        except
                                             on e:exception do begin
                                                  mensaje:='Ocurrio un error al guardar la informacion de indicadores de vendedor'+#13+
                                                       'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                       'Sentencia SQL: '+#13+qj.sql.Text;
                                                       synchronize(informarEstadoRanking);
                                                       seguir:=false;
                                             end;
                                        end;
                                     end;

                                     if seguir then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('UPDATE OR INSERT INTO TJM_OM_PARTICIPANTE_TR (');
                                        QJ.SQL.Add('OMPA_SITIO,OMPA_FECHA,OMPA_CLAVE,OMPA_SITIO_SISCORH,OMPA_NUM_SISCORH,OMPA_PUESTO,OMPA_ASISTENCIA)');
                                        QJ.SQL.Add('VALUES (');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_SITIO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_FECHA+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMVE_CLAVE+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMPA_SITIO_SISCORH+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMPA_NUM_SISCORH+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMPA_PUESTO+''',');
                                        qj.SQL.Add(''''+registroVendedor.OMPA_ASISTENCIA+'''');
                                        QJ.SQL.Add(' )');
                                        QJ.SQL.Add('matching (OMPA_SITIO,OMPA_FECHA,OMPA_CLAVE)');
                                        try
                                             qj.ExecSQL;
                                        except
                                             on e:exception do begin
                                                  mensaje:='Ocurrio un error al guardar la informacion del participante'+#13+
                                                       'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                       'Sentencia SQL: '+#13+qj.sql.Text;
                                                       synchronize(informarEstadoRanking);
                                                       seguir:=false;
                                             end;
                                        end;

                                   end;
                                end;
                           end;
                      end;

                      //Participacion de la sucursal
                      if seguir then begin

                           registroTienda:=Default(TJM_OMIND_SUCURSAL);


                              q1.Close;
                              q1.SQL.Clear;
                              q1.SQL.Add(
                                   'select sitio, fecha, sum(venta) venta , sum(piezas) piezas , sum(tickets) tickets, sum(promediomonto) promediomonto, sum(promediopiezas) promediopiezas from'+#13+
                                   '(select sitio, fecha, sum(monto) venta,  sum(cantidad) piezas, count(*) tickets, sum(monto)/count(*) promediomonto,'+#13+
                                   'sum(cast(cantidad as float))/count(*) promediopiezas from (select max(vent_sitio) sitio,  max(vent_fecha) fechahora, detv_tmov tmov,'+#13+
                                   'detv_nventas folio,sum(detv_cantidad) cantidad, sum((detv_precio-detv_desc)*detv_cantidad) monto,'+#13+
                                   'cast (max(vent_fecha) as date) fecha from tventas left outer join tdetventas on  vent_sitio=detv_sitio and vent_bodega=detv_bodega and'+#13+
                                   'vent_tmov=detv_tmov and vent_nventa=detv_nventas where vent_cancel=''N'' and  vent_fecha >= '''+formatDateTime('yyyy-mm-dd 00:00:00:000',fechabase)+''' and vent_fecha<='''+formatDateTime('yyyy-mm-dd 23:59:59:999',fechabase) +''''+#13+
                                   'group by detv_tmov, detv_nventas) group by sitio, fecha) group by sitio, fecha');

                              try

                                   q1.Open;

                                   if not q1.IsEmpty then begin
                                        registroTienda.OMSU_SITIO:=sitio;
                                        registroTienda.OMSU_FECHA:=formatDateTime('yyyy-mm-dd',fechabase);
                                        registroTienda.OMSU_VENTATOTAL:=formatfloat('0.00',q1.FieldByName('venta').Asfloat);
                                        registroTienda.OMSU_TICKETSTOTAL:=formatfloat('0.00',q1.FieldByName('tickets').asFloat);
                                        registroTienda.OMSU_TP_MONTO:=formatfloat('0.00',q1.FieldByName('promediomonto').asFloat);
                                        registroTienda.OMSU_TP_MONTOBASE:=formatfloat('0.00',vpm);
                                        registroTienda.OMSU_PRONOSTICOBASE:=formatfloat('0.00',vpms);
                                        registroTienda.OMSU_MONTO_INCREMENTO:=formatfloat('0.0000',q1.FieldByName('promediomonto').asfloat/vpm);


                                        registrotienda.OMSU_PIEZASTOTAL:=q1.FieldByName('piezas').AsString;
                                        registroTienda.OMSU_TP_PIEZAS:=q1.FieldByName('promediopiezas').AsString;
                                        registroTienda.OMSU_TP_PIEZASBASE:='2.20';
                                        registrotienda.OMSU_PIEZAS_INCREMENTO:=formatfloat('0.0000',strTofloat(registroTienda.OMSU_TP_PIEZAS)/2.20);

                                        registroTienda.OMSU_PRONOSTICO_INCREMENTO:=formatfloat('0.0000',strtofloat(registroTienda.OMSU_VENTATOTAL)/strTofloat(registroTienda.OMSU_PRONOSTICOBASE));

                                        registrotienda.OMSU_PRONOSTICOINCBASE:=formatfloat('0.00',vpms*1.05);
                                        registroTienda.OMSU_PRONOSTICOINC_INCREMENTO:=formatfloat('0.0000',strtofloat(registroTienda.OMSU_VENTATOTAL)/strTofloat(registroTienda.OMSU_PRONOSTICOINCBASE));

                                        if strToFloat(registroTienda.OMSU_TP_PIEZAS)>=2.2 then
                                             registroTienda.OMSU_PIEZAS_PARTICIPA:='SI'
                                        else
                                             registroTienda.OMSU_PIEZAS_PARTICIPA:='NO';


                                        if q1.FieldByName('promediomonto').asfloat>=(vpm*1.2) then
                                             registroTienda.OMSU_MONTO_PARTICIPA:='SI'
                                        else
                                             registroTienda.OMSU_MONTO_PARTICIPA:='NO';

                                        if q1.FieldByName('venta').Asfloat>=vpms then
                                             registroTienda.OMSU_PRONOSTICO_PARTICIPA:='SI'
                                        else
                                             registroTienda.OMSU_PRONOSTICO_PARTICIPA:='NO';

                                        if q1.FieldByName('venta').Asfloat>=strtofloat( registrotienda.OMSU_PRONOSTICOINCBASE) then
                                             registroTienda.OMSU_PRONOSTICOINC_PARTICIPA:='SI'
                                        else
                                             registroTienda.OMSU_PRONOSTICOINC_PARTICIPA:='NO';

                                   end
                                   else begin
                                        registroTienda.OMSU_SITIO:=sitio;
                                        registroTienda.OMSU_FECHA:=formatDateTime('yyyy-mm-dd',fechabase);
                                        registroTienda.OMSU_VENTATOTAL:='0';
                                        registroTienda.OMSU_TICKETSTOTAL:='0';
                                        registroTienda.OMSU_TP_MONTO:='0';
                                        registroTienda.OMSU_TP_MONTOBASE:=formatfloat('0.00',vpm);
                                        registroTienda.OMSU_PRONOSTICOBASE:=formatfloat('0.00',vpms);
                                        registroTienda.OMSU_MONTO_INCREMENTO:='0.0000';

                                        registrotienda.OMSU_PIEZASTOTAL:='0';
                                        registroTienda.OMSU_TP_PIEZAS:='0';
                                        registroTienda.OMSU_TP_PIEZASBASE:='2.20';
                                        registrotienda.OMSU_PIEZAS_INCREMENTO:='0.0000';

                                        registroTienda.OMSU_PRONOSTICO_INCREMENTO:='0.0000';

                                        registroTienda.OMSU_PIEZAS_PARTICIPA:='NO';
                                        registroTienda.OMSU_MONTO_PARTICIPA:='NO';
                                        registroTienda.OMSU_PRONOSTICO_PARTICIPA:='NO';

                                        registroTienda.OMSU_PRONOSTICOINCBASE:='0';
                                        registroTienda.OMSU_PRONOSTICOINC_PARTICIPA:='NO';
                                        registroTienda.OMSU_PRONOSTICOINC_INCREMENTO:='0';


                                   end;

                              except
                                   on e:exception do begin
                                        q1.SQL.SaveToFile('qui1l.txt');
                                        mensaje:='Ocurrio un error al calcular informacion de venta promedio sucursal'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+q1.sql.Text;
                                                            synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                   end;
                              end;

                              if seguir then begin

                                   qj.Close;
                                   qj.SQL.Clear;
                                   qj.SQL.Add('UPDATE OR INSERT INTO TJM_OMIND_SUCURSAL_TR ('+#13+
                                                  'OMSU_SITIO,'+#13+
                                                  'OMSU_FECHA,'+#13+
                                                  'OMSU_VENTATOTAL,'+#13+
                                                  'OMSU_PIEZASTOTAL,'+#13+
                                                  'OMSU_TICKETSTOTAL,'+#13+
                                                  'OMSU_TP_MONTO,'+#13+
                                                  'OMSU_TP_PIEZAS,'+#13+
                                                  'OMSU_TP_MONTOBASE,'+#13+
                                                  'OMSU_TP_PIEZASBASE,'+#13+
                                                  'OMSU_PRONOSTICOBASE,'+#13+
                                                  'OMSU_MONTO_INCREMENTO,'+#13+
                                                  'OMSU_PIEZAS_INCREMENTO,'+#13+
                                                  'OMSU_MONTO_PARTICIPA,'+#13+
                                                  'OMSU_PIEZAS_PARTICIPA,'+#13+
                                                  'OMSU_PRONOSTICO_PARTICIPA,'+#13+
                                                  'OMSU_PRONOSTICO_INCREMENTO,'+#13+
                                                  'OMSU_PRONOSTICOINCBASE,'+#13+
                                                  'OMSU_PRONOSTICOINC_PARTICIPA,'+#13+
                                                  'OMSU_PRONOSTICOINC_INCREMENTO)');

                                   qj.SQL.Add('VALUES (');
                                   qj.SQL.Add(''''+registroTienda.OMSU_SITIO+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_FECHA+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_VENTATOTAL+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PIEZASTOTAL+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_TICKETSTOTAL+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_TP_MONTO+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_TP_PIEZAS+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_TP_MONTOBASE+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_TP_PIEZASBASE+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICOBASE+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_MONTO_INCREMENTO+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PIEZAS_INCREMENTO+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_MONTO_PARTICIPA+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PIEZAS_PARTICIPA+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICO_PARTICIPA+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICO_INCREMENTO+''',');

                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICOINCBASE+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICOINC_PARTICIPA+''',');
                                   qj.SQL.Add(''''+registroTienda.OMSU_PRONOSTICOINC_INCREMENTO+'''');

                                   qj.SQL.Add(')');
                                   qj.SQL.Add('MATCHING (OMSU_SITIO,OMSU_FECHA)');

                                   try
                                        qj.ExecSQL
                                   except
                                        on e:exception do begin
                                             mensaje:='Ocurrio un error al guardar la informacion de TJM_OMIND_SUCURSAL'+#13+
                                                  'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                  'Sentencia SQL: '+#13+qj.sql.Text;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                        end;
                                   end;
                              end;
                         end;


                         //Sacar asistencia de encargados
                         if seguir then begin

                              qs.Close;
                              qs.SQL.Clear;
                              qs.SQL.Add(' select rel_emp_sitio,rel_emp_num,rel_tipo,emp_codbarra from treloj left outer join  templeado on rel_emp_sitio=emp_sitio and rel_emp_num=emp_num left outer join tpuesto on emp_pue_id=pue_id');

                              qs.SQL.Add('where emp_activo=''SI'' and pue_id in (101,115,102,99,5,88,89,4) and rel_fecha='''+formatDateTime('yyyy-mm-dd',fechabase)+'''');
                              qs.SQL.Add('and emp_codbarra in ('+listav.Text+')');

                              try
                                   //qs.sql.SaveToFile('siscorh.txt');
                                   qs.Open;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al guardar la informacion de Asistencia de Encargados'+#13+
                                                  'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                  'Sentencia SQL: '+#13+qs.sql.Text;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                   end;
                              end;


                              while not qs.Eof do begin
                                   qj.Close;
                                   qj.SQL.Clear;
                                   qj.SQL.Add('UPDATE OR INSERT INTO TJM_OM_PARTICIPANTE_TR (');
                                   QJ.SQL.Add('OMPA_SITIO,OMPA_FECHA,OMPA_CLAVE,OMPA_SITIO_SISCORH,OMPA_NUM_SISCORH,OMPA_PUESTO,OMPA_ASISTENCIA)');
                                   QJ.SQL.Add('VALUES (');
                                   qj.SQL.Add(''''+sitio+''',');
                                   qj.SQL.Add(''''+formatDatetime('yyyy-mm-dd',fechabase)+''',');
                                   qj.SQL.Add(''''+qs.FieldByName('emp_codbarra').AsString+''',');

                                   qj.SQL.Add(''''+qs.FieldByName('rel_emp_sitio').AsString+''',');

                                   qj.SQL.Add(''''+qs.FieldByName('rel_emp_num').AsString+''',');
                                   qj.SQL.Add('''ENCARGADO'',');
                                   qj.SQL.Add('''SI''');
                                   QJ.SQL.Add(' )');
                                   QJ.SQL.Add('matching (OMPA_SITIO,OMPA_FECHA,OMPA_CLAVE)');
                                   try
                                        qj.ExecSQL;
                                   except
                                        on e:exception do begin
                                             mensaje:='Ocurrio un error al guardar la informacion del participante'+#13+
                                                  'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                  'Sentencia SQL: '+#13+qj.sql.Text;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                        end;
                                   end;

                                   qs.Next;
                              end;

                         end;

                         if seguir and not error then
                              qj.SQLConnection.Commit(td)
                         else
                              qj.SQLConnection.rollback(td)
                end;

               fechabase:=IncDay(fechabase,1);

          end;
          slog('RANKINGTR','Termina aplicar reglas olimpiadas');
     end;


     if Assigned(q1) then begin q1.Close; freeandnil(q1); end;

     if Assigned(q) then begin q.Close; freeandnil(q); end;

     if Assigned(qj) then begin qj.Close; freeandnil(qj); end;

     if Assigned(base) then begin base.CloseDataSets; base.close; freeAndNil(base); end;

     if Assigned(base2) then begin base2.CloseDataSets; base2.close; freeAndNil(base2); end;

     SubirRanking2;

     if Assigned(vendedores) then freeAndNil(vendedores);


    mensaje:='Termina procedimiento ranking tiempo real';
    synchronize(informarEstadoRanking);
    slog('RANKINGTR','Termina Timer');

    conexiones:=nil;
    Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );

end;

procedure THRankingHoy.InformarEstadoRanking;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := strERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoRanking2.Lines.Count > 1000 then
      Fmain.memoRanking2.Clear;

    if localError <> '' then begin
      fmain.memoRanking2.Lines.Add(localError);
      Fmain.memoRanking2.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoRanking2.Lines.Add(localMensaje);
      Fmain.memoRanking2.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    strERROR := '';
  if localMensaje <> '' then
    mensaje := '';
end;

end.
