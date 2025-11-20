unit UTHRanking;

interface

uses
    System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData;

type
  THRanking = class(TThread)
  private
    { Private declarations }
    error,
    mensaje:String;




    procedure InformarEstadoRanking;
  public
     conexiones:TTnsnames;
     sitio:String;
  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ 
  Important: Methods and properties of objects in visual components can only be
  used in a method called using Synchronize, for example,

      Synchronize(UpdateCaption);  

  and UpdateCaption could look like,

    procedure THRanking.UpdateCaption;
    begin
      Form1.Caption := 'Updated in a thread';
    end; 
    
    or 
    
    Synchronize( 
      procedure 
      begin
        Form1.Caption := 'Updated in thread via an anonymous method' 
      end
      )
    );
    
  where an anonymous method is passed.
  
  Similarly, the developer can call the Queue method with similar parameters as 
  above, instead passing another TThread class as the first parameter, putting
  the calling thread in a queue with the other thread.
    
}

{ THRanking }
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


procedure THRanking.Execute;
var
     registroVendedor:TJM_OMIND_VENDEDOR;
     registroTienda:TJM_OMIND_SUCURSAL;
     registroParticipante:TJM_OM_PARTICIPANTE;
     registroOlimpiada:TLOG_OLIMPIADA;


     base,base2,base3: TSQLConnection;
     qs,q,q1,qj: TSQLQuery;
     seguir: Boolean;
     fechabase,fechaobjetivo:Tdate;

     TD: TTransactionDesc;

     periodo1,periodo2:String;

     fechaAux:Tdate;
     auxFloat:real;
     participa:string;
     diasemana:Word;
     vpm:real;

     mesAnt:integer;

     elError:boolean;

     sitioS,numS:String;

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
               fmain.AddLogMain('Error al insertar en log: '+e.Message);

          end;
     end;
end;

function subirRanking:boolean;
type
     TRANKINGVPM=record
          RKPM_SITIO,
          RKPM_ANIO,
          RKPM_MES,
          RKPM_TICKETS,
          RKPM_VENTA,
          RKPM_PROMEDIO:string;
     end;
     TJM_VENTA_DIASSEMANA=record
           ESTA_SITIO,
           ESTA_ANIO,
           ESTA_MES,
           ESTA_DIASEMANA,
           ESTA_MONTOBRUTO,
           ESTA_CANTIDADDIAS,
           ESTA_MONTOPROMEDIO,
           ESTA_CANTIDADPIEZAS,
           ESTA_PIEZASPROMEDIO
           :string;
     end;

var
    q,q1,qs:TsqlQuery;




    JsonVPM:TJSONArray;
    JsonPiezasProm:TJSONArray;
    JsonDiaSemana:TJSONArray;

    JsonElement:TjsonObject;

    regVPM:TRANKINGVPM;
    regDiaSemana:TJM_VENTA_DIASSEMANA;

    jsonTienda,
    jsonVendedor,
    jsonParticipa:TJSONArray;


    regTienda:TJM_OMIND_SUCURSAL;
    regVendedor:TJM_OMIND_VENDEDOR;
    regParticipa:TJM_OM_PARTICIPANTE;

    elError:boolean;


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
     seguir:=true;
     mensaje:='Entra hjilo ranking';
     synchronize(informarEstadoRanking);
     slog('RANKING','Inicia Ranking');

     q:=TsqlQuery.Create(nil);
     q1:=TsqlQuery.Create(nil);


     if conexiones.obteneryconectar('JARMICH', base) then begin
          q.SQLConnection := base;
          q1.SQLConnection := base;
     end
     else
          seguir:=false;

     q.Close;
     q.SQl.Clear;


     if seguir then begin

          //TJM_RANKING_VPM
          JsonVPM:=TJSONArray.Create;
          regVPM:=Default(TRANKINGVPM);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_RANKING_VPM where RKPM_SINCRO=''NO''');

          try
               q.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de ventas promedio'+' '+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+q.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;

          while seguir and (not q.Eof) do begin

               with regVPM do begin
                    RKPM_SITIO:=q.FieldByName('RKPM_SITIO').AsString;
                    RKPM_ANIO:=q.FieldByName('RKPM_ANIO').AsString;
                    RKPM_MES:=q.FieldByName('RKPM_MES').AsString;
                    RKPM_TICKETS:=q.FieldByName('RKPM_TICKETS').AsString;
                    RKPM_VENTA:=q.FieldByName('RKPM_VENTA').AsString;

                    RKPM_PROMEDIO:=formatfloat('0.0000',q.FieldByName('RKPM_PROMEDIO').Asfloat);

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('RKPM_SITIO',RKPM_SITIO);
                         addpair('RKPM_ANIO',RKPM_ANIO);
                         addpair('RKPM_MES',RKPM_MES);
                         addpair('RKPM_TICKETS',RKPM_TICKETS);
                         addpair('RKPM_VENTA',RKPM_VENTA);
                         addpair('RKPM_PROMEDIO',RKPM_PROMEDIO);
                    end;

                    JsonVPM.AddElement(JsonElement);
               end;
               q.Next;
          end;
     end;

     if seguir then begin

          //TJM_RANKING_DIASEMANA
          JsonDiaSemana:=TJSONArray.Create;
          regDiaSemana:=Default(TJM_VENTA_DIASSEMANA);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_VENTA_DIASSEMANA where ESTA_SINCRO=''NO''');

          try
               q.Open;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al obtener la informacion de ventas promedio'+' '+
                         'Mensaje del Sistema: '+#13+e.Message+
                         #13+#13+
                         'Sentencia SQL: '+q.SQL.Text;
                         synchronize(informarEstadoRanking);
               end;
          end;


          while seguir and (not q.Eof) do begin

               with regDiaSemana do begin
                    ESTA_SITIO:=q.FieldByName('ESTA_SITIO').AsString;
                    ESTA_ANIO:=q.FieldByName('ESTA_ANIO').AsString;
                    ESTA_MES:=q.FieldByName('ESTA_MES').AsString;
                    ESTA_DIASEMANA:=q.FieldByName('ESTA_DIASEMANA').AsString;
                    ESTA_MONTOBRUTO:=q.FieldByName('ESTA_MONTOBRUTO').AsString;
                    ESTA_CANTIDADDIAS:=q.FieldByName('ESTA_CANTIDADDIAS').AsString;
                    ESTA_MONTOPROMEDIO:=q.FieldByName('ESTA_MONTOPROMEDIO').AsString;
                    ESTA_CANTIDADPIEZAS:=q.FieldByName('ESTA_CANTIDADPIEZAS').AsString;
                    ESTA_PIEZASPROMEDIO:=q.FieldByName('ESTA_PIEZASPROMEDIO').AsString;

                    JsonElement:=TJSONObject.Create;
                    with jsonElement do begin
                         addpair('ESTA_SITIO',ESTA_SITIO);
                         addpair('ESTA_ANIO',ESTA_ANIO);
                         addpair('ESTA_MES',ESTA_MES);
                         addpair('ESTA_DIASEMANA',ESTA_DIASEMANA);
                         addpair('ESTA_CANTIDADDIAS',ESTA_CANTIDADDIAS);
                         addpair('ESTA_MONTOBRUTO',ESTA_MONTOBRUTO);
                         addpair('ESTA_MONTOPROMEDIO',ESTA_MONTOPROMEDIO);
                         addpair('ESTA_CANTIDADPIEZAS',ESTA_CANTIDADPIEZAS);
                         addpair('ESTA_PIEZASPROMEDIO',ESTA_PIEZASPROMEDIO);
                    end;

                    JsonDiaSemana.AddElement(JsonElement);
               end;
               q.Next;
          end;
     end;

     //Nuevas tablas
     if seguir then begin
          jsonTienda:=TJSONArray.Create;
          regTienda:=Default(TJM_OMIND_SUCURSAL);

          q.Close;
          q.SQL.Clear;
          q.SQL.Add('select * from TJM_OMIND_SUCURSAL where OMSU_SINCRO=''NO''');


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
          q.SQL.Add('select * from TJM_OMIND_VENDEDOR where OMVE_SINCRO=''NO''');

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
          q.SQL.Add('select * from TJM_OM_PARTICIPANTE where OMPA_SINCRO=''NO''');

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

     if seguir then begin

          parametros:=TstringList.Create;
          parametros.Add('VPM='+JsonVPM.ToString);
          parametros.Add('DIASEMANA='+JsonDiaSemana.ToString);
          parametros.Add('jsonTienda='+JsonTienda.ToString);
          parametros.Add('jsonVendedor='+JsonVendedor.ToString);
          parametros.Add('jsonParticipa='+JsonParticipa.ToString);

          conex:=Tidhttp.Create(nil);

          try
               readServer:=conex.Post('http://egresos.ramomichelle.com:97/estventas/subirRanking2.php',parametros);

               mensaje:='READSERVER-'+readserver;
               synchronize(informarEstadoRanking);

               JValue := TJSONObject.ParseJSONValue(readServer);
               JArray := JValue as TJSONArray;

               for ArrayElement in JArray do begin

                   if ArrayElement.GetValue<String>('ESTADO')='OK' then begin

                          for jValue2 in JsonVPM do begin
                               q.Close;
                               q.SQL.Clear;
                               q.SQL.Add('UPDATE TJM_RANKING_VPM SET RKPM_SINCRO=''SI'' WHERE ');
                               Q.SQL.Add('RKPM_SITIO='''+jValue2.GetValue<String>('RKPM_SITIO')+''' AND ');
                               Q.SQL.Add('RKPM_ANIO='''+jValue2.GetValue<String>('RKPM_ANIO')+''' AND ');
                               Q.SQL.Add('RKPM_MES='''+jValue2.GetValue<String>('RKPM_MES')+'''');

                               try
                                   Q.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TJM_RANKING_VPM como sincronizada'+#13+
                                                     'Sentencai SQL: '+q.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                        synchronize(informarEstadoRanking);

                                   end;

                               end;

                          end;

                          for jValue2 in JsonDiaSemana do begin
                               q.Close;
                               q.SQL.Clear;
                               q.SQL.Add('UPDATE TJM_VENTA_DIASSEMANA SET ESTA_SINCRO=''SI'' WHERE ');
                               Q.SQL.Add('ESTA_SITIO='''+jValue2.GetValue<String>('ESTA_SITIO')+''' AND ');
                               Q.SQL.Add('ESTA_ANIO='''+jValue2.GetValue<String>('ESTA_ANIO')+''' AND ');
                               Q.SQL.Add('ESTA_MES='''+jValue2.GetValue<String>('ESTA_MES')+''' and ');
                               Q.SQL.Add('ESTA_DIASEMANA='''+jValue2.GetValue<String>('ESTA_DIASEMANA')+'''');

                               try
                                   Q.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar TJM_RANKING_VPM como sincronizada'+#13+
                                                     'Sentencai SQL: '+q.sql.text+#13+#13+
                                                     'Mensaje del Sistema: '+e.message;
                                                     synchronize(informarEstadoRanking);

                                   end;

                               end;

                          end;

                          for jValue2 in JsonVendedor do begin

                               q.Close;
                               q.SQL.Clear;
                               q.SQL.Add('UPDATE TJM_OMIND_VENDEDOR SET OMVE_SINCRO=''SI'' WHERE ');
                               Q.SQL.Add('OMVE_SITIO='''+jValue2.GetValue<String>('OMVE_SITIO')+''' AND ');
                               Q.SQL.Add('OMVE_FECHA='''+jValue2.GetValue<String>('OMVE_FECHA')+''' AND ');
                               Q.SQL.Add('OMVE_CLAVE='''+jValue2.GetValue<String>('OMVE_CLAVE')+'''');

                               try
                                   Q.ExecSQL;
                               except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar la tabla TJM_OMIND_VENDEDOR como sincronizada'+#13+
                                                        'Sentencia SQL:'+#13+q.SQL.Text+#13+#13+
                                                        'Mensaje del Sistema: '+#13+e.Message;
                                                        synchronize(informarEstadoRanking);

                                   end;

                               end;
                          end;

                          for jValue2 in jsonTienda do begin

                              q.Close;
                              q.SQL.Clear;
                              q.SQL.Add('UPDATE TJM_OMIND_SUCURSAL SET OMSU_SINCRO=''SI'' WHERE ');
                              Q.SQL.Add('OMSU_SITIO='''+jValue2.GetValue<String>('OMSU_SITIO')+''' AND ');
                              Q.SQL.Add('OMSU_FECHA='''+jValue2.GetValue<String>('OMSU_FECHA')+'''');

                              try
                                  Q.ExecSQL;
                              except
                                  on e:exception do begin
                                       mensaje:='Ocurrio un error al marcar la tabla TJM_OMIND_SUCURSAL como sincronizada'+#13+
                                                        'Sentencia SQL:'+#13+q.SQL.Text+#13+#13+
                                                        'Mensaje del Sistema: '+#13+e.Message;
                                                        synchronize(informarEstadoRanking);

                                  end;

                              end;
                          end;

                          for jValue2 in jsonParticipa do begin

                                     q.Close;
                                     q.SQL.Clear;
                                     q.SQL.Add('UPDATE TJM_OM_PARTICIPANTE SET OMPA_SINCRO=''SI'' WHERE ');
                                     Q.SQL.Add('OMPA_SITIO='''+jValue2.GetValue<String>('OMPA_SITIO')+''' AND ');
                                     Q.SQL.Add('OMPA_FECHA='''+jValue2.GetValue<String>('OMPA_FECHA')+''' AND');
                                     Q.SQL.Add('OMPA_CLAVE='''+jValue2.GetValue<String>('OMPA_CLAVE')+'''');

                                     try
                                         Q.ExecSQL;
                                     except
                                         on e:exception do begin
                                              mensaje:='Ocurrio un error al marcar la tabla TJM_OM_PARTICIPANTE como sincronizada'+#13+
                                                             'Sentencia SQL:'+#13+q.SQL.Text+#13+#13+
                                                             'Mensaje del Sistema: '+#13+e.Message;
                                                             synchronize(informarEstadoRanking);

                                         end;

                                     end;
                          end;

                   end
                   else begin
                        mensaje:='Ocurrio un error en el lado del servidor archivo subirRanking2 al tratar de solicitar folios de las ordenes en captura'+#13+
                                   'Mensaje del Servidor: '+#13+#13+ArrayElement.GetValue<String>('VALOR');
                                   synchronize(informarEstadoRanking);

                   end;

               end;


          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Ocurrio un error al conectarse con el servidor archivo subirRanking2 2'+#13+#13+
                            'Verifique que tenga conexión, es posible tambien que el servidor general no esté disponible en este momento'+#13+
                            'Intente de nuevo mas tarde, si el problema persiste solicite soporte con un tecnico del departamentge de T.I'+#13+
                            'Mensaje del Sistema: '+#13+e.Message;
                    synchronize(informarEstadoRanking);
               end;
          end;

          //marcar y subir el encabezado
          if seguir then begin
               q.Close;
               q.SQL.Clear;
               q.sql.Add('SELECT * FROM TJM_RANKING WHERE RANK_SINCRO=''NO''');
               q.open;

               while not q.Eof do begin
                    parametros.Clear;
                    parametros.Add('RANK_SITIO='+q.FieldByName('RANK_SITIO').AsString);
                    parametros.Add('RANK_FECHA='+formatDateTime('YYYY-MM-DD',q.FieldByName('RANK_FECHA').AsDateTime));
                    parametros.Add('RANK_FECHA_CREA='+formatDateTime('YYYY-MM-DD',q.FieldByName('RANK_FECHA_CREA').AsDateTime));
                    parametros.Add('RANK_USU_CREA='+q.FieldByName('RANK_USU_CREA').AsString);

                    conex:=Tidhttp.Create(nil);

                    try
                         readServer:=conex.Post('http://egresos.ramomichelle.com:97/estventas/notificarRanking.php',parametros);

                         if readServer='OK' then begin
                              q1.Close;
                              q1.SQL.Clear;
                              q1.SQL.Add('UPDATE TJM_RANKING SET RANK_SINCRO=''SI'' WHERE RANK_SITIO='''+q.FieldByName('RANK_SITIO').AsString+''' AND RANK_FECHA='''+formatDateTime('YYYY-MM-DD',q.FieldByName('RANK_FECHA').AsDateTime)+'''');

                              TRY
                                   q1.ExecSQL;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar el ranking como sincronizado'+#13+
                                                'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                'Sentencia SQL: '+q1.SQL.Text;
                                                synchronize(informarEstadoRanking);
                                   end;

                              END;
                         end;

                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al conectarse con el servidor archivo subirRanking2 para notificar el ranking'+#13+#13+
                                      'Verifique que tenga conexión, es posible tambien que el servidor general no esté disponible en este momento'+#13+
                                      'Intente de nuevo mas tarde, si el problema persiste solicite soporte con un tecnico del departamentge de T.I'+#13+
                                      'Mensaje del Sistema: '+#13+e.Message;
                                      synchronize(informarEstadoRanking);
                         end;
                    end;

                    q.Next;
               end;

          end;

     end;

     JsonValue.Free;
     JArray.Free;

     freeAndnil(conex);
     freeAndNil(parametros);


     q.Close;
     freeAndNil(q);

     q1.Close;
     freeAndNil(q1);

     result:=seguir;
     slog('RANKING','Termina Ranking');



end;


begin

    mensaje:='Inicia procedimiento ranking DIAS ANTERIORES';
    synchronize(informarEstadoRanking);
    q := TSQLQuery.Create(nil);
    q1 := TSQLQuery.Create(nil);
    qj := TSQLQuery.Create(nil);
    qs := TSQLQuery.Create(nil);


    seguir := true;
    elerror:=false;

     if conexiones.obteneryconectar('JARMICH', base) then begin
          qj.SQLConnection := base;
     end
     else begin
          seguir:=false;
          elerror:=true;
          mensaje:='*** No se conecto a la base JARMICH '+conexiones.error+' ***';
          synchronize(informarEstadoRanking);
     end;

     if conexiones.obteneryconectar('SISTEMA', base2) then begin
          q.SQLConnection := base2;
          q1.SQLConnection := base2;

     end
     else begin
          seguir:=false;
          Elerror:=true;
          mensaje:='*** No se conecto a la base SISTEMA '+conexiones.error+' ***';
     end;

     if conexiones.obteneryconectar('SISCORH', base3) then begin
          qs.SQLConnection:=base3;
     end
     else begin
          seguir:=false;
          Elerror:=true;
          mensaje:='*** No se conecto a la base SISCORH '+conexiones.error+' ***';
          synchronize(informarEstadoRanking);
     end;

     if sitio='' then begin
          seguir:=false;
          mensaje:='El identificador del sitio esta vacio';
          synchronize(informarEstadoRanking);
     end;

     mensaje:='******** TERMINA CONEXIONES *******';
     synchronize(informarEstadoRanking);


     if seguir then begin
          mensaje:='**** Buscar fecha del servidor ****';
          synchronize(informarEstadoRanking);

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('select current_date fecha from RDB$DATABASE');

          try
               q1.Open;
               fechaobjetivo:=q1.FieldByName('fecha').AsDateTime;
          except
               on e:exception do begin
                    mensaje:='Error al obtner fecha del servidor: '+e.Message+': '+q1.SQL.Text;
                    synchronize(informarEstadoRanking);
                    seguir:=false;
                    Elerror:=true;
               end;
          end;

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('select cope_ultimaejecucion  from TCON_PERMANENTE where cope_ID=''RANKING'' and cope_ultimaejecucion<= '''+formatdatetime('YYYY-MM-DD',now)+'''');

          try
               qj.Open;

               if qj.RecordCount=0 then
                    seguir:=false
               else
                    fechabase:=qj.FieldByName('cope_ultimaejecucion').AsDateTime;
          except
               on e:exception do begin
                         mensaje:='Error al obtner las consultas permanentes: '+e.Message+': '+qj.SQL.Text;
                         synchronize(informarEstadoRanking);
                         seguir:=false;
                         elError:=true;
               end;
          end;
     end;

     mensaje:='******** PRMEDIO DE VENTA MENSUAL DIA ANTERIOR *************';
     synchronize(informarEstadoRanking);

     //Calcular la venta promedio mensual del mes anterior
     if seguir and not elError then begin
          mensaje:='**** Entra Promedio de Venta ****';
          synchronize(informarEstadoRanking);


          fechaAux:=fechaobjetivo;
          fechaAux:=incMonth(fechaAux,-1);

          q1.Close;
          q1.SQL.Clear;
          q1.SQL.Add('SELECT  vent_sitio SITIO, EXTRACT(YEAR FROM vent_fecha) ANIO,  EXTRACT(MONTH FROM vent_fecha) MES,   COUNT(vent_totalventa) AS TICKETS,');
          q1.SQL.Add('SUM(vent_totalventa) AS VENTA');
          q1.SQL.Add('FROM  tventas');
          q1.SQL.Add('WHERE');
          q1.SQL.Add('        EXTRACT(YEAR FROM vent_fecha)='''+formatdatetime('yyyy',fechaaux)+''' and');
          q1.SQL.Add('      EXTRACT(MONTH FROM vent_fecha) ='''+formatdatetime('mm',fechaaux)+''' and');
          q1.SQL.Add('        vent_cancel = ''N''');
          q1.SQL.Add('GROUP BY SITIO, ANIO, MES');

          try
               q1.Open;
               vpm:=q1.FieldByName('VENTA').AsFloat/q1.FieldByName('TICKETS').AsFloat;


               qj.Close;
               qj.SQL.Clear;
               qj.SQL.Add('SELECT * FROM TJM_RANKING_VPM WHERE RKPM_SITIO='''+sitio+''' and RKPM_ANIO='+formatdatetime('yyyy',fechaAux)+' and RKPM_MES='+formatdatetime('mm',fechaAux));

               try
                    QJ.Open;
               except
                    on e:exception do begin
                         mensaje:='Ocurrio un error al obtener al venta promedio mensual guardada del mes anterior'+#13+#13+
                                    'Sentencia SQL: '+#13+
                                    qj.SQL.Text+#13+#13+
                                    'Mensaje del Sistema: '+e.Message;
                         synchronize(informarEstadoRanking);
                         seguir:=false;
                         elError:=true;
                    end;
               end;

               if qj.IsEmpty then begin
                    qj.Close;
                    qj.SQL.Clear;
                    qj.SQL.Add('INSERT INTO TJM_RANKING_VPM (RKPM_SITIO,RKPM_ANIO,RKPM_MES,RKPM_TICKETS,RKPM_VENTA,RKPM_PROMEDIO)');
                    qj.SQL.Add('VALUES ('''+sitio+''','+formatdatetime('yyyy',fechaAux)+','+formatdatetime('mm',fechaAux)+','+q1.FieldByName('tickets').AsString+','+q1.FieldByName('venta').AsString+','+formatfloat('0.00',vpm)+')');

                    try
                         qj.ExecSQL;
                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al obtener al insertar el promedio mensual del mes anterior'+#13+#13+
                                    'Sentencia SQL: '+#13+
                                    qj.SQL.Text+#13+#13+
                                    'Mensaje del Sistema: '+e.Message;
                                    synchronize(informarEstadoRanking);
                              seguir:=false;
                              elError:=true;
                         end;
                    end;
               end
               else
               if strtofloat(formatfloat('0.00',vpm))<>qj.fieldbyname('RKPM_PROMEDIO').asfloat then begin
                    qj.Close;
                    qj.SQL.Clear;
                    qj.SQL.Add('update TJM_RANKING_VPM set RKPM_TICKETS='''+q1.FieldByName('TICKETS').AsString+''', RKPM_VENTA='''+q1.FieldByName('VENTA').AsString+''', RKPM_PROMEDIO='''+formatfloat('0.00',vpm)+''' where RKPM_SITIO='''+sitio+''' and RKPM_ANIO='''+formatdatetime('yyyy',fechaaux)+''' and RKPM_MES='''+formatdatetime('mm',fechaaux)+'''');

                    try
                         qj.ExecSQL;
                    except
                         on e:Exception do begin
                              mensaje:='Ocurrio un error al actualizar la venta promedio mensual guardada del mes anterior'+#13+#13+
                                    'Sentencia SQL: '+#13+
                                    qj.SQL.Text+#13+#13+
                                    'Mensaje del Sistema: '+e.Message;
                                    synchronize(informarEstadoRanking);
                                    seguir:=false;
                                    elError:=true;
                         end;
                    end;
               end;
          except
               on e:Exception do begin
                    mensaje:='Ocurrio un error al calcular la venta promedio mensual del mes anterior'+#13+#13+'Mensaje del Sistema: '+e.Message;
                    synchronize(informarEstadoRanking);
                    seguir:=false;
                    elError:=true;
               end;
          end;

     end;

     mensaje:='******** TERMINA *************';
     synchronize(informarEstadoRanking);

     {
     //Calcular el pronostico del dia del mes anterior
     if seguir and not error then begin
          fechaAux:=fechaobjetivo;
          fechaAux:=incMonth(fechaAux,-1);

          q.Close;
          q.SQL.clear;
          q.SQL.Add('SELECT DIA, SUM(VENTA) VENTA, COUNT(DIA) CANTIDAD, ROUND(SUM(VENTA) / COUNT(DIA)) RESULTADO,sum(PIEZAS) PIEZAS,ROUND(SUM(PIEZAS) / COUNT(DIA))RESULTADO_PIEZAS FROM (');
          q.SQL.Add('select cast(vent_fecha as date) fecha, EXTRACT(WEEKDAY FROM cast(max(vent_fecha) as date))+1 DIA, sum((detv_precio-detv_desc)*detv_cantidad) VENTA,sum(detv_cantidad) PIEZAS from tventas left outer join tdetventas on');
          q.SQL.Add('vent_sitio=detv_sitio and vent_bodega=detv_bodega and vent_tmov=detv_tmov and vent_nventa=detv_nventas');
          q.SQL.Add('where extract(year from vent_fecha)='''+formatdatetime('yyyy',fechaaux)+''' and extract(month from vent_fecha)='''+formatdatetime('mm',fechaaux)+'''');
          q.SQL.Add('and vent_cancel=''N''');
          q.SQL.Add('group by fecha');
          q.SQL.Add(')');
          q.SQL.Add('WHERE VENTA>0');
          q.SQL.Add('GROUP BY DIA');

          try
               Q.Open;

               while not q.Eof and seguir do begin

                    qj.SQL.Clear;
                    qj.Close;
                    qj.SQL.Add('select * from TJM_VENTA_DIASSEMANA where ESTA_SITIO='''+sitio+''' and  ESTA_ANIO='''+formatdatetime('yyyy',fechaaux)+''' and ESTA_MES='''+formatdatetime('mm',fechaaux)+''' and ESTA_DIASEMANA='''+q.FieldByName('DIA').asstring+'''');

                    try
                         qj.Open;
                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al obtener al venta del dia guardada del mes anterior'+#13+#13+
                                         'Sentencia SQL: '+#13+
                                         qj.SQL.Text+#13+#13+
                                         'Mensaje del Sistema: '+e.Message);
                              seguir:=false;
                              error:=true;
                         end;
                    end;



                    if qj.IsEmpty then begin
                         qj.Close;
                         qj.SQL.Clear;
                         qj.SQL.Add('INSERT INTO TJM_VENTA_DIASSEMANA (ESTA_SITIO,ESTA_ANIO,ESTA_MES,ESTA_DIASEMANA,ESTA_MONTOBRUTO,ESTA_CANTIDADDIAS,ESTA_MONTOPROMEDIO,ESTA_CANTIDADPIEZAS,ESTA_PIEZASPROMEDIO)');
                         QJ.SQL.Add('VALUES ('''+sitio+''','''+formatdatetime('yyyy',fechaaux)+''','''+formatdatetime('mm',fechaaux)+''','+q.FieldByName('DIA').asstring+','+q.FieldByName('VENTA').asstring+','+q.FieldByName('CANTIDAD').AsString+','+q.FieldByName('RESULTADO').asstring+','''+q.FieldByName('PIEZAS').asstring+''','''+q.FieldByName('RESULTADO_PIEZAS').asstring+''')');

                         try
                              qj.ExecSQL;
                         except
                              on e:exception do begin
                                   mensaje:='Ocurrio un error al obtener al insertar la venta del dia del mes anterior'+#13+#13+
                                              'Sentencia SQL: '+#13+
                                              qj.SQL.Text+#13+#13+
                                              'Mensaje del Sistema: '+e.Message);
                                   seguir:=false;
                                   error:=true;
                              end;
                         end;
                    end
                    else
                    if formatfloat('0.00',qj.FieldByName('ESTA_MONTOPROMEDIO').AsFloat)<>formatfloat('0.00',q.FieldByName('resultado').AsFloat) then begin
                         qj.Close;
                         qj.SQL.Clear;
                         qj.SQL.Add('UPDATE TJM_VENTA_DIASSEMANA SET ESTA_MONTOBRUTO='''+formatfloat('0.00',q.FieldByName('VENTA').AsFloat)+''', ESTA_CANTIDADDIAS='''+q.FieldByName('CANTIDAD').AsString+''', ESTA_MONTOPROMEDIO='''+formatfloat('0.00',q.FieldByName('RESULTADO').AsFloat)+''',');
                         qj.SQL.Add('ESTA_CANTIDADPIEZAS='''+q.FieldByName('PIEZAS').asstring+''', ESTA_PIEZASPROMEDIO='''+q.FieldByName('RESULTADO_PIEZAS').asstring+'''');
                         QJ.SQL.Add('WHERE ESTA_SITIO='''+sitio+''' AND ESTA_ANIO='+formatdatetime('yyyy',fechaaux)+' AND ESTA_MES='+formatdatetime('mm',fechaaux)+' AND ESTA_DIASEMANA='+q.FieldByName('DIA').AsString);

                         try
                              qj.ExecSQL;
                         except
                              on e:exception do begin
                                   mensaje:='Ocurrio un error al obtener al actualizar la venta del dia guardada del mes anterior'+#13+#13+
                                              'Sentencia SQL: '+#13+
                                              qj.SQL.Text+#13+#13+
                                              'Mensaje del Sistema: '+e.Message);
                                   seguir:=false;
                                   error:=true;
                              end;
                         end;
                    end;

                    q.Next;

               end;
          except
               on e:exception do begin
                    mensaje:='Ocurrio un error al obtener al actualizar la venta del dia del mes anterior'+#13+#13+
                                              'Sentencia SQL: '+#13+
                                              q.SQL.Text+#13+#13+
                                              'Mensaje del Sistema: '+e.Message);
                    seguir:=false;
                    error:=true;
               end;
          end;

     end;
     }

     mesAnt:=0;

     mensaje:='******** SEGIR *************';
     synchronize(informarEstadoRanking);
     mensaje:='Seguir: '+booltostr(seguir);
     synchronize(informarEstadoRanking);
     mensaje:='Error: '+booltostr(elError);
     synchronize(informarEstadoRanking);

     seguir:=true;
     elError:=false;


     if seguir and not elError then begin

          mensaje:='*********** Ciclo ************ ';
          synchronize(informarEstadoRanking);

          while fechabase < fechaobjetivo do begin
                mensaje:='******** PROCESA CICLO *************';
                synchronize(informarEstadoRanking);

                seguir:=true;

                 //showmessage('1');

                //CHECAR SI HUBO VENTA EL DIA ANTERIOR
                mensaje:='******** HUBO VENTA? *************';
                synchronize(informarEstadoRanking);

                mensaje:='**** Checar si hubo venta ****';
                synchronize(informarEstadoRanking);

                q.close;
                q.sql.clear;
                q.sql.add('SELECT coalesce(SUM(VENT_TOTALVENTA),0) venta FROM TVENTAS WHERE VENT_CANCEL=''N'' and CAST(VENT_FECHA AS DATE)='''+formatdatetime('yyyy-mm-dd',fechabase)+'''');

                try
                     q.open;
                     //showmessage('2');

                except
                     on e:Exception do begin
                         mensaje:='Ocurrio un error al buscar venta del dia anterior'+#13+#13+
                                                   'Sentencia SQL: '+#13+
                                                   q.SQL.Text+#13+#13+
                                                   'Mensaje del Sistema: '+e.Message;
                         synchronize(informarEstadoRanking);
                          seguir:=false;
                         elError:=true;
                     end;
                end;

                //showmessage(q.fieldbyname('venta').asString);
                //application.MessageBox(pchar(q.SQL.Text),'',0);

                //showmessage(floattostr(q.fieldbyname('venta').asfloat));
                if q.fieldbyname('venta').asfloat=0 then begin
                     qj.close;
                     qj.sql.clear;
                     qj.sql.add(' update or insert into TJM_RANKING (RANK_SITIO,RANK_FECHA,RANK_USU_CREA)');
                     qj.SQL.Add('VALUES('''+sitio+''','''+formatDateTime('yyyy-mm-dd',fechabase)+''',''DÍA SIN VENTAS'')');

                     try
                          qj.ExecSQL;
                         //showmessage('3');
                     except
                          on e:exception do begin
                               mensaje:='Ocurrio un error al insertar registro en TJM_RANKING'+#13+#13+
                                         'Sentencia SQL: '+#13+
                                         qj.SQL.Text+#13+#13+
                                         'Mensaje del Sistema: '+e.Message;
                               synchronize(informarEstadoRanking);
                               seguir:=false;
                               elError:=true;

                          end;
                     end;
                end;
                //CHECAR SI HUBO VENTA EL DIA ANTERIOR



                //Calcular el pronostico del dia del mes anterior
               if seguir then begin

                    if mesant <> monthof(fechaBase) then begin
                         mensaje:='********** Calculo de DIASMES ****************';
                         synchronize(informarEstadoRanking);
                         mesAnt:=monthof(fechaBase);
                         fechaAux:=fechaBase;
                         fechaAux:=incMonth(fechaAux,-1);

                         q.Close;
                         q.SQL.clear;
                         q.SQL.Add('SELECT DIA, SUM(VENTA) VENTA, COUNT(DIA) CANTIDAD, ROUND(SUM(VENTA) / COUNT(DIA)) RESULTADO,sum(PIEZAS) PIEZAS,ROUND(SUM(PIEZAS) / COUNT(DIA))RESULTADO_PIEZAS FROM (');
                         q.SQL.Add('select cast(vent_fecha as date) fecha, EXTRACT(WEEKDAY FROM cast(max(vent_fecha) as date))+1 DIA, sum((detv_precio-detv_desc)*detv_cantidad) VENTA,sum(detv_cantidad) PIEZAS from tventas left outer join tdetventas on');
                         q.SQL.Add('vent_sitio=detv_sitio and vent_bodega=detv_bodega and vent_tmov=detv_tmov and vent_nventa=detv_nventas');
                         q.SQL.Add('where extract(year from vent_fecha)='''+formatdatetime('yyyy',fechaaux)+''' and extract(month from vent_fecha)='''+formatdatetime('mm',fechaaux)+'''');
                         q.SQL.Add('and vent_cancel=''N''');
                         q.SQL.Add('group by fecha');
                         q.SQL.Add(')');
                         q.SQL.Add('WHERE VENTA>0');
                         q.SQL.Add('GROUP BY DIA');

                         try
                              Q.Open;

                              while not q.Eof and seguir do begin

                                   qj.SQL.Clear;
                                   qj.Close;
                                   qj.SQL.Add('select * from TJM_VENTA_DIASSEMANA where ESTA_SITIO='''+sitio+''' and  ESTA_ANIO='''+formatdatetime('yyyy',fechaaux)+''' and ESTA_MES='''+formatdatetime('mm',fechaaux)+''' and ESTA_DIASEMANA='''+q.FieldByName('DIA').asstring+'''');

                                   try
                                        qj.Open;
                                   except
                                        on e:exception do begin
                                             mensaje:='Ocurrio un error al obtener al venta del dia guardada del mes anterior'+#13+#13+
                                                        'Sentencia SQL: '+#13+
                                                        qj.SQL.Text+#13+#13+
                                                        'Mensaje del Sistema: '+e.Message;
                                             synchronize(informarEstadoRanking);
                                             seguir:=false;
                                             elError:=true;
                                        end;
                                   end;



                                   if qj.IsEmpty then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('INSERT INTO TJM_VENTA_DIASSEMANA (ESTA_SITIO,ESTA_ANIO,ESTA_MES,ESTA_DIASEMANA,ESTA_MONTOBRUTO,ESTA_CANTIDADDIAS,ESTA_MONTOPROMEDIO,ESTA_CANTIDADPIEZAS,ESTA_PIEZASPROMEDIO)');
                                        QJ.SQL.Add('VALUES ('''+sitio+''','''+formatdatetime('yyyy',fechaaux)+''','''+formatdatetime('mm',fechaaux)+''','+q.FieldByName('DIA').asstring+','+q.FieldByName('VENTA').asstring+','+q.FieldByName('CANTIDAD').AsString+','+q.FieldByName('RESULTADO').asstring+','''+q.FieldByName('PIEZAS').asstring+''','''+q.FieldByName('RESULTADO_PIEZAS').asstring+''')');

                                        try
                                             qj.ExecSQL;
                                        except
                                             on e:exception do begin
                                                  mensaje:='Ocurrio un error al obtener al insertar la venta del dia del mes anterior'+#13+#13+
                                                             'Sentencia SQL: '+#13+
                                                             qj.SQL.Text+#13+#13+
                                                             'Mensaje del Sistema: '+e.Message;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  elError:=true;
                                             end;
                                        end;
                                   end
                                   else
                                   if formatfloat('0.00',qj.FieldByName('ESTA_MONTOPROMEDIO').AsFloat)<>formatfloat('0.00',q.FieldByName('resultado').AsFloat) then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('UPDATE TJM_VENTA_DIASSEMANA SET ESTA_MONTOBRUTO='''+formatfloat('0.00',q.FieldByName('VENTA').AsFloat)+''', ESTA_CANTIDADDIAS='''+q.FieldByName('CANTIDAD').AsString+''', ESTA_MONTOPROMEDIO='''+formatfloat('0.00',q.FieldByName('RESULTADO').AsFloat)+''',');
                                        qj.SQL.Add('ESTA_CANTIDADPIEZAS='''+q.FieldByName('PIEZAS').asstring+''', ESTA_PIEZASPROMEDIO='''+q.FieldByName('RESULTADO_PIEZAS').asstring+'''');
                                        QJ.SQL.Add('WHERE ESTA_SITIO='''+sitio+''' AND ESTA_ANIO='+formatdatetime('yyyy',fechaaux)+' AND ESTA_MES='+formatdatetime('mm',fechaaux)+' AND ESTA_DIASEMANA='+q.FieldByName('DIA').AsString);

                                        try
                                             qj.ExecSQL;
                                        except
                                             on e:exception do begin
                                                  mensaje:='Ocurrio un error al obtener al actualizar la venta del dia guardada del mes anterior'+#13+#13+
                                                             'Sentencia SQL: '+#13+
                                                             qj.SQL.Text+#13+#13+
                                                             'Mensaje del Sistema: '+e.Message;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  elError:=true;
                                             end;
                                        end;
                                   end;

                                   q.Next;

                              end;
                         except
                              on e:exception do begin
                                   mensaje:='Ocurrio un error al obtener al actualizar la venta del dia del mes anterior'+#13+#13+
                                                             'Sentencia SQL: '+#13+
                                                             q.SQL.Text+#13+#13+
                                                             'Mensaje del Sistema: '+e.Message;
                                   synchronize(informarEstadoRanking);
                                   seguir:=false;
                                   elerror:=true;
                              end;
                         end;
                    end;
               end;

               if seguir then begin


                     mensaje:='Buscando dias de Ranking sin calcular';
                     synchronize(informarEstadoRanking);


                     //alidar si ya se calculo el ranking de esta fecha}
                     qj.Close;
                     qj.SQL.Clear;
                     qj.SQL.Add('select * from tjm_ranking where rank_fecha='''+formatdatetime('yyyy-mm-dd',fechabase)+'''');

                     try
                         qj.Open;

                         if not qj.IsEmpty then begin
                              mensaje:='El ranking ya fue calculado para la fecha '+formatdatetime('yyyy-mm-dd',fechabase);
                              synchronize(informarEstadoRanking);
                              seguir:=false;
                         end;
                     except
                         on e:exception do begin
                                   mensaje:='Ocurrio un error al consultar el ranking Mensaje del Sistema: '+e.Message+' Sentencia SQL: '+qj.sql.Text;
                                   synchronize(informarEstadoRanking);
                                   seguir:=false;
                                   elError:=true;
                         end;
                     end;

                     if seguir then begin
                         q.Close;
                         q.SQL.Clear;
                         q.SQL.Add('select conf_valor from tconfiguracion where conf_registro=''ULT_FECHA_CERRADA''');

                         try
                              q.Open;
                              FormatSettings.ShortDateFormat := 'yyyy/mm/dd';
                              if strtodate(datetostr(fechabase)) > strtodate(q.FieldByName('conf_valor').AsString) then begin
                                   seguir:=false;
                                   {

                                   qj.close;
                                   qj.sql.clear;
                                   qj.sql.add(' update or insert into TJM_RANKING (RANK_SITIO,RANK_FECHA,RANK_USU_CREA,RANK_PARTICIPA, RANK_ONSERVACION)');
                                   qj.SQL.Add('VALUES('''+sitio+''','''+formatDateTime('yyyy-mm-dd',fechaAux)+''',''JARMICH'',''NO'',''NO SE HA REALIZADO EL CIERRE DE TIENDA'')');

                                   try
                                        qj.ExecSQL;
                                   except
                                        on e:exception do begin

                                             seguir:=false;
                                             error:=true;

                                        end;
                                   end;
                                   }

                                   mensaje:='La fecha seleccionada es mayor que la ultima fecha de cierre';
                                   synchronize(informarEstadoRanking);
                              end;
                              FormatSettings.ShortDateFormat := 'dd/mm/yyyy';
                         except
                              on e:exception do begin
                                   mensaje:='Ocurrio un error al consultar la ultima fecha de cierre Mensaje del Sistema: '+e.Message+' Sentencia SQL: '+q.sql.Text;
                                   synchronize(informarEstadoRanking);
                                   seguir:=false;
                                   elError:=true;
                              end;
                         end;
                     end;
               end;

                //Venta promedio mensual
                if seguir and not elError then begin
                    fechaAux:=fechabase;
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
                                             elError:=true;
                         end;
                    end;

                    vpm:=qj.FieldByName('RKPM_PROMEDIO').Asfloat;
               end;


               if seguir then begin
                    diaSemana:=DayOfWeek(fechabase);
                    qj.Close;
                    qj.SQL.Clear;
                    qj.SQL.Add('SELECT * FROM TJM_VENTA_DIASSEMANA WHERE ESTA_SITIO='''+sitio+''' and ESTA_ANIO='+formatdatetime('yyyy',fechaAux)+' and ESTA_MES='+formatdatetime('mm',fechaAux)+' and ESTA_DIASEMANA='''+inttostr(diaSemana)+'''');
                    try
                         QJ.Open;
                         vpms:=qj.FieldByName('ESTA_MONTOPROMEDIO').Asfloat;
                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al obtener el pronostico del dia de la semana'+#13+
                                                       'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                       'Sentencia SQL: '+#13+q.sql.Text;
                              synchronize(informarEstadoRanking);
                              seguir:=false;
                              elError:=true;

                         end;
                    end;
               end;

                if seguir then begin
                     vendedores:=TstringList.Create;

                     q.Close;
                     q.SQL.Clear;
                     q.SQL.Add('SELECT DISTINCT(DETV_VENDEDOR) detv_vendedor');
                     q.SQL.Add('from tventas left outer join tdetventas on');
                     q.SQL.Add('vent_sitio=detv_sitio and vent_bodega=detv_bodega and vent_tmov=detv_tmov and vent_nventa=detv_nventas');
                     q.SQL.Add('where vent_cancel=''N'' and vent_sitio='''+sitio+''' and vent_bodega=''VENTA'' and cast(vent_fecha as date)='''+formatdatetime('yyyy-mm-dd',fechabase)+'''');

                      try
                           q.Open;
                      except
                           on e:exception do begin
                                   mensaje:='Ocurrio un error al obtener la lista de vendedores'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+q.sql.Text;
                                   synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  elError:=true;
                           end;
                      end;

                      if seguir then begin

                           while not q.Eof do begin
                                vendedores.Add(q.FieldByName('detv_vendedor').asstring);
                                q.Next;
                           end;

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
                                          elError:=true;
                                     end;
                                end;

                                if seguir then begin

                                     if qs.IsEmpty then
                                        continue
                                     else begin

                                        registroVendedor.OMPA_SITIO_SISCORH:=qs.FieldByName('emp_sitio').AsString;
                                        registroVendedor.OMPA_NUM_SISCORH:=qs.FieldByName('emp_num').AsString;

                                        case qs.FieldByName('emp_pue_id').AsInteger of
                                             //101,115,102,99,5,88,89,4:registroVendedor.OMPA_PUESTO:='ENCARGADO';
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
                                             elError:=true;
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
                                                       registroVendedor.OMVE_MONTO_INCREMENTO:='0.0000';
                                                       registroVendedor.OMVE_TP_MONTOBASE:='0.00';

                                                       registroVendedor.OMVE_PIEZASTOTAL:='0.00';
                                                       registroVendedor.OMVE_TP_PIEZAS:='0.00';
                                                       registroVendedor.OMVE_TP_PIEZASBASES:='0.00';
                                                       registroVendedor.OMVE_PIEZAS_INCREMENTO:='0.0000';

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
                                                  elError:=true;
                                                  end;
                                             end;
                                     end;

                                     if seguir then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('UPDATE OR INSERT INTO TJM_OMIND_VENDEDOR ('+#13+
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
                                                       elError:=true;
                                             end;
                                        end;
                                     end;

                                     if seguir then begin
                                        qj.Close;
                                        qj.SQL.Clear;
                                        qj.SQL.Add('UPDATE OR INSERT INTO TJM_OM_PARTICIPANTE (');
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
                                                       elError:=true;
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

                                  // q1.sql.SaveToFile(formatdatetime('yyyymmddhhnnsszzzz',now)+'sql.txt');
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

                                        registrotienda.OMSU_PRONOSTICOINCBASE:='0';
                                        registroTienda.OMSU_PRONOSTICOINC_INCREMENTO:='0';
                                        registroTienda.OMSU_PRONOSTICOINC_PARTICIPA:='NO';
                                   end;


                              except
                                   on e:exception do begin
                                        //q1.SQL.SaveToFile('qui1l.txt');
                                        mensaje:='Ocurrio un error al calcular informacion de venta promedio sucursal'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+q1.sql.Text;
                                                            synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  elError:=true;
                                   end;
                              end;

                              if seguir then begin

                                   qj.Close;
                                   qj.SQL.Clear;
                                   qj.SQL.Add('UPDATE OR INSERT INTO TJM_OMIND_SUCURSAL ('+#13+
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
                                                  elError:=true;
                                        end;
                                   end;
                              end;
                         end;


                         //Armar la lista de la tabla tpersonal
                         listav:=TstringList.Create;
                         q.Close;
                         q.SQL.clear;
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
                                     listav.Add(''''+(q.FieldByName('PERS_PUSUARIO').asstring)+'''');
                                     q.Next;

                                     if not q.Eof then
                                        listav.Add(',');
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
                                   qs.sql.SaveToFile('siscorh1.txt');
                                   qs.Open;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al guardar la informacion de Asistencia de Encargados'+#13+
                                                  'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                  'Sentencia SQL: '+#13+qs.sql.Text;
                                                  synchronize(informarEstadoRanking);
                                                  seguir:=false;
                                                  elError:=true;
                                   end;
                              end;


                              while not qs.Eof do begin
                                   qj.Close;
                                   qj.SQL.Clear;
                                   qj.SQL.Add('UPDATE OR INSERT INTO TJM_OM_PARTICIPANTE (');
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
                                                  elError:=true;
                                        end;
                                   end;

                                   qs.Next;
                              end;
                         end;


                         if seguir and not elError then begin
                              qj.Close;
                              qj.SQL.Clear;
                              qj.SQL.Add('INSERT INTO TJM_RANKING (RANK_SITIO,RANK_FECHA,RANK_FECHA_CREA,RANK_USU_CREA)');
                              QJ.SQL.Add('values ('''+sitio+''','''+formatdatetime('yyyy-mm-dd',fechabase)+''',current_timestamp,''JARMICH'')');

                              try
                                   qj.execSQL;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al guardar el ranking generado'+#13+
                                                            'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                                            'Sentencia SQL: '+#13+qj.sql.Text;
                                        synchronize(informarEstadoRanking);
                                        seguir:=false;
                                        elError:=true;

                                   end;
                              end;
                         end;

                         if seguir and not elError then
                              qj.SQLConnection.Commit(td)
                         else
                              qj.SQLConnection.rollback(td)
                end;

                if seguir and not elError then begin
                    qj.close;
                    qj.sql.clear;
                    qj.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION='''+formatdatetime('yyyy-mm-dd',fechabase)+'''');
                    qj.sql.add('where COPE_ID=''RANKING''');

                    try
                         qj.ExecSQL;
                    except
                         on e:Exception do begin
                              mensaje:='Error al actualizar la fecha de consulta permanente, Mensajer del Sistema: '+e.Message+' '+'Sentencia SQL: '+qj.SQL.Text;
                              synchronize(informarEstadoRanking);
                         end;
                    end;
                end;


                fechabase:=IncDay(fechabase,1);

          end;
     end;

     q1.Close;
     freeandnil(q1);

     q.Close;
     freeandnil(q);

     qj.Close;
     freeandnil(qj);

     base.CloseDataSets;
     base.close;
     freeAndNil(base);

     base2.CloseDataSets;
     base2.close;
     freeAndNil(base2);

     freeAndNil(vendedores);
     freeAndNil(listav);


     SubirRanking;



    mensaje:='Termina procedimiento ranking';
    synchronize(informarEstadoRanking);


end;

procedure THRanking.InformarEstadoRanking;
begin
     if Fmain.memoRanking.Lines.Count>1000 then
          Fmain.memoRanking.Clear;

     if ERROR<>'' then begin
          fmain.memoRanking.Lines.Add(error);
          Fmain.memoRanking.Lines.Add(formatdatetime('hh:mm:ss',now)+' - ***********************');
          error:='';
     end;

     if mensaje<>'' then begin
          fmain.memoRanking.Lines.Add(mensaje);
          Fmain.memoRanking.Lines.Add(formatdatetime('hh:mm:ss',now)+'- -***********************');
          mensaje:='';
     end;
end;

end.
