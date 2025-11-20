unit UHiloCamara;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,ActiveX;


type
  TCamaraConteo = class(TThread)
  private
    { Private declarations }

    error:string;
    mensaje:String;

    procedure InformarEstadoEstadoCamara;

  public
     sitio:String;

     conexiones:TTnsNames;


  protected
    procedure Execute; override;
  end;

implementation
uses umain;

type
     tregConteo=record
          CTDT_DOMINIO,
          CTDT_SITIO,
          CTDT_FECHA,
          CTDT_HORA,
          CTDT_ENTRAN_TOTAL,
          CTDT_SALEN_TOTAL,
          CTDT_DUPLICADOS,
          CTDT_PASSING,
          CTDT_GENDER_UNKNOW,
          CTDT_GENDER_MALE,
          CTDT_GENDER_FEMALE,
          CTDT_MASK_UNKNOW,
          CTDT_MASK_YES,
          CTDT_MASK_NO,
          CTDT_AGE_UNKNOW,
          CTDT_AGE_KID,
          CTDT_AGE_CHILD,
          CTDT_AGE_TEENANGER,
          CTDT_AGE_YOUNG,
          CTDT_AGE_PRIME,
          CTDT_AGE_MIDDLE,
          CTDT_AGE_MIDDLEAGED,
          CTDT_AGE_OLD,
          CTDT_GLASS_UNKNOW,
          CTDT_GLASS_YES,
          CTDT_GLASS_NO,
          CTDT_PROMEDIO_ENTRADA,
          CTDT_VENTA,
          CTDT_TICKETS,
          CTDT_TC_PROMEDIO,
          CTDT_ARTICULOS,
          CTDT_PIEZAS:string;
     end;

{ TCamaraConteo }

procedure TCamaraConteo.Execute;
var
     continuar:boolean;

     jString:string;
     JArray:TJSONArray;
     JValue,ArrayElement: TJSonValue;

     JsonData:TJSONObject;
     JsonArticulos:TJSONArray;
     JsonElement:TjsonObject;


     function StreamWrite(var Buffer; Size, NItems : NativeUInt;  OutStream : pointer) : NativeUInt;  cdecl;
     begin
          Result := TStream(OutStream).Write(Buffer, Size * NItems);
     end;

     function conteopordia(fecha,url,usuario,password,sitio,dominio:String):boolean;
var
     curl : HCurl;
     body:Pansichar;

     res : TCurlCode;
     stream : TRawByteStream;

     XmlFile : TXMLDocument;
     MainNode,
     MatchElements,
     GenderNode,
     AgreGroup,
     MaskList : IXMLNode;
     i,j : Integer;

     XMLPath : string;

     XML:String;

     seguir:boolean;

     q,q2:TsqlQuery;
     laHora:String;
     aux:String;
     base,base2,base3:TsqlConnection;


begin

     seguir:=true;
     q := nil; q2 := nil; base := nil; base2 := nil; base3 := nil; XmlFile := nil;
     stream := TRawByteStream.Create;
     aux:='<?xml version: "1.0" encoding="UTF-8"?><CountingStatisticsDescription><statisticType>enterExitDuplicate</statisticType><reportType>daily</reportType><timeSpanList><timeSpan><startTime>'+fecha+'T00:00:00</startTime>'+
           '<endTime>'+fecha+'T23:59:59</endTime></timeSpan></timeSpanList><regionID/></CountingStatisticsDescription>';

     body:=Pansichar(utf8Encode(aux));


     curl:=curl_easy_init;

     curl_easy_setopt(curl,CURLOPT_URL,UTF8Encode(url));

     curl_easy_setopt(curl,CURLOPT_POST,1);
     curl_easy_setopt(curl,CURLOPT_USERPWD,'admin:Demor00txx');
     curl_easy_setopt(curl,CURLOPT_HTTPAUTH,CURLAUTH_DIGEST);
     curl_easy_setopt(curl, CURLOPT_WRITEDATA, stream);
     curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, @StreamWrite);
     curl_easy_setopt(curl,CURLOPT_POSTFIELDS,body);

     res := curl_easy_perform(curl);

     if (res = CURLE_OK) then begin
         xml := string(stream.Data);
     end
     else begin
          seguir:=false;
     end;

     if seguir then begin
          XmlFile :=  TXMLDocument.Create(nil);
          try
               XmlFile.LoadFromXML(xml);
               XmlFile.Active := True;

               MainNode := XmlFile.DocumentElement;

               q:=TsqlQuery.Create(nil);
               conexiones.obteneryconectar('JARMICH', base);
               q.SQLConnection:=base;

               q2:=TsqlQuery.Create(nil);
               conexiones.obteneryconectar('SISTEMA', base2);
               q2.SQLConnection:=base2;

               for i:=0 to MainNode.ChildNodes['matchList'].ChildNodes.Count-1 do begin
                    MatchElements := MainNode.ChildNodes['matchList'].ChildNodes[i];
                    lahora:=formatDateTime('hh:00',strTotime( copy( MatchElements.ChildNodes['timeSpan'].ChildNodes['startTime'].Text,pos('T',MatchElements.ChildNodes['timeSpan'].ChildNodes['startTime'].Text)+1,15)));

                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA ('+
                              'CTDT_DOMINIO,'+
                              'CTDT_SITIO,'+
                              'CTDT_FECHA,'+
                              'CTDT_HORA,'+
                              'CTDT_ENTRAN_TOTAL,'+
                              'CTDT_SALEN_TOTAL,'+
                              'CTDT_DUPLICADOS,'+
                              'CTDT_PASSING,'+
                              'CTDT_GENDER_UNKNOW,'+
                              'CTDT_GENDER_MALE,'+
                              'CTDT_GENDER_FEMALE,'+
                              'CTDT_MASK_UNKNOW,'+
                              'CTDT_MASK_YES,'+
                              'CTDT_MASK_NO,'+
                              'CTDT_AGE_UNKNOW,'+
                              'CTDT_AGE_KID,'+
                              'CTDT_AGE_CHILD,'+
                              'CTDT_AGE_TEENANGER,'+
                              'CTDT_AGE_YOUNG,'+
                              'CTDT_AGE_PRIME,'+
                              'CTDT_AGE_MIDDLE,'+
                              'CTDT_AGE_MIDDLEAGED,'+
                              'CTDT_AGE_OLD,'+
                              'CTDT_GLASS_UNKNOW,'+
                              'CTDT_GLASS_YES,'+
                              'CTDT_GLASS_NO,'+
                              'CTDT_PROMEDIO_ENTRADA)'
                    );
                    q.SQL.Add('VALUES ('+
                               ''''+dominio+''','+
                               ''''+sitio+''','+
                               ''''+fecha+''','+
                               ''''+lahora+''','+
                               MatchElements.ChildNodes['enterCount'].Text+','+
                               MatchElements.ChildNodes['exitCount'].Text+','+
                               MatchElements.ChildNodes['duplicatePeopleCount'].Text+','+
                               MatchElements.ChildNodes['peoplePassingCount'].Text+','+
                               MatchElements.ChildNodes['GenderList'].ChildNodes[0].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['GenderList'].ChildNodes[1].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['GenderList'].ChildNodes[2].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['MaskList'].ChildNodes[0].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['MaskList'].ChildNodes[1].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['MaskList'].ChildNodes[2].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[0].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[1].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[2].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[3].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[4].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[5].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[6].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[7].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['AgeGroupList'].ChildNodes[8].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['GlassList'].ChildNodes[0].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['GlassList'].ChildNodes[1].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['GlassList'].ChildNodes[2].ChildNodes[1].Text+','+
                               MatchElements.ChildNodes['enterRate'].Text+')');
                    q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                    q.ExecSQL;
               end;

               q2.Close;
               q2.SQL.Clear;
               q2.SQL.Add('select extract(hour from vent_fecha) CTDT_HORA,sum(vent_totalventa) CTDT_VENTA,COUNT(*) CTDT_TICKETS,sum(vent_totalventa)/COUNT(*) CTDT_PROM');
               q2.SQL.Add('from tventas where cast(vent_fecha as date)='''+fecha+'''');
               q2.SQL.Add('group by extract(hour from vent_fecha)');
               try
                    q2.Open;
               except
                    on e:exception do begin
                         error:='Error en consulta '+e.Message+' '+q2.SQL.Text;
                         Synchronize(informarEstadoEstadoCamara);
                    end;
               end;

               while not q2.Eof do begin
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA,CTDT_VENTA,CTDT_TICKETS,CTDT_TC_PROMEDIO)');
                    q.SQL.Add('values (''MICHELLE'','''+sitio+''','''+fecha+''','''+q2.fieldbyname('CTDT_HORA').AsString+':00:00'','''+q2.fieldbyname('CTDT_VENTA').AsString+''','''+q2.FieldByName('CTDT_TICKETS').AsString+''','''+q2.fieldbyname('CTDT_PROM').asstring+''')');
                    q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                    try
                         q.ExecSQL;
                    except
                         on e:exception do begin
                              error:='Error en consulta '+e.Message+' '+q.SQL.Text;
                              Synchronize(informarEstadoEstadoCamara);
                         end;
                    end;

                    q2.Next;

               end;


               q2.Close;
               q2.SQL.Clear;
               q2.SQL.Add(' select extract(hour from vent_fecha) CTDT_HORA, coalesce(count(*),0) CTDT_MODELOS,  coalesce(sum(detv_cantidad),0) CTDT_PIEZAS');
               q2.sql.add('from tventas A left outer join tdetventas on vent_Sitio=detv_sitio and vent_bodega=detv_bodega and vent_tmov=detv_tmov and vent_nventa=Detv_nventas');
               q2.sql.add('where vent_cancel=''N'' and cast(vent_fecha as date)='''+fecha+''' group by extract(hour from vent_fecha)');

               try
                    q2.Open;
               except
                    on e:exception do begin
                         error:='Error en consulta '+e.Message+' '+q2.SQL.Text;
                         Synchronize(informarEstadoEstadoCamara);
                    end;
               end;

               while not q2.Eof do begin
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('UPDATE OR INSERT INTO TCONTEO_DATA (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA,CTDT_ARTICULOS,CTDT_PIEZAS)');
                    q.SQL.Add('values (''MICHELLE'','''+sitio+''','''+fecha+''','''+q2.fieldbyname('CTDT_HORA').AsString+':00:00'','''+q2.fieldbyname('CTDT_MODELOS').AsString+''','''+q2.FieldByName('CTDT_PIEZAS').AsString+''')');
                    q.SQL.Add('MATCHING (CTDT_DOMINIO,CTDT_SITIO,CTDT_FECHA,CTDT_HORA)');

                    try
                         q.ExecSQL;
                    except
                         on e:exception do begin
                              error:='Error en consulta '+e.Message+' '+q.SQL.Text;
                              Synchronize(informarEstadoEstadoCamara);
                         end;
                    end;

                    q2.Next;

               end;

          except
               on e:Exception do begin
                    error:='Error en parser XML posible error al conectar con la camara '+e.Message;
                    Synchronize(informarEstadoEstadoCamara);
               end;
          end;
     end;

     if Assigned(q) then begin q.Close; freeAndNil(q); end;

     curl_easy_cleanup(curl);
     if Assigned(XmlFile) then freeAndNil(XmlFile);
     if Assigned(q2) then begin q2.Close; FreeAndNil(q2); end;
     if Assigned(base) then begin base.CloseDataSets; base.Close; FreeAndNil(base); end;
     if Assigned(base2) then begin base2.CloseDataSets; base2.Close; FreeAndNil(base2); end;
     if Assigned(stream) then FreeAndNil(stream);
     result:=seguir;




     end;

     function actualizarConteo:boolean;
     var
          q1:Tsqlquery;
          base:TsqlConnection;
          fechabase,
          fechaobjetivo:Tdate;
          continuar:boolean;
          urlCamara,passCamara,usercamara:String;

     begin
          try
               mensaje:='Inicinado actualizacion de conteo';
               Synchronize(informarEstadoestadoCamara);
               continuar:=true;

               q1:=TSqlQuery.Create(nil);
               conexiones.obteneryconectar('JARMICH', base);
               q1.SQLConnection:=base;

          urlCamara:=fmain.configuracionJarmich('CONTEO','URL_CAM_ALYX',true,'http://192.168.1.150/ISAPI/System/Video/inputs/channels/1/counting/search','');
          passCamara:=fmain.configuracionJarmich('CONTEO','USER_CAM_ALYX',true,'admin','');
          usercamara:=fmain.configuracionJarmich('CONTEO','PASS_CAM_ALYX',true,'Demor00txx','');

          if urlCamara='' then begin
               error:='No se encontro la configuracion de la camara de conteo de alyx';
               continuar:=false;
          end;

          if usercamara='' then begin
               error:='No se encontro la configuracion de usuario de la camara de conteo de alyx';
               continuar:=false;
          end;

          if usercamara='' then begin
               error:='No se encontro la configuracion de usuario de la camara de conteo de alyx';
               continuar:=false;
          end;


          if continuar then begin
               q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('select current_date fecha from RDB$DATABASE');

               try
                    q1.Open;
                    fechaobjetivo:=q1.FieldByName('fecha').AsDateTime;
                    //fechaobjetivo:=IncDay(fechaobjetivo,-1);
               except
                    on e:exception do begin
                         error:='Error al obtner fecha del servidor: '+e.Message+': '+q1.SQL.Text;
                         continuar:=false;
                    end;
               end;
          end;

          if continuar  then begin
               q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('select cope_ultimaejecucion  from TCON_PERMANENTE where cope_ID=''CONTADOR'' and cope_ultimaejecucion<= '''+formatdatetime('YYYY-MM-DD',now)+'''');

               try
                    q1.Open;
                    if q1.RecordCount=0 then
                         continuar:=false
                    else
                         fechabase:=q1.FieldByName('cope_ultimaejecucion').AsDateTime;
               except
                    on e:exception do begin
                         error:='Error al obtner las consultas permanentes: '+e.Message+': '+q1.SQL.Text;
                         continuar:=false;
                    end;
               end;
          end;

          if continuar then begin
               while fechabase <= fechaobjetivo do begin

                     mensaje:='Obteniendo informacion de conteo de: '+formatdatetime('yyyy-mm-dd',fechabase);
                     Synchronize(informarEstadoestadoCamara);

                    conteopordia(formatdatetime('yyyy-mm-dd',fechabase),urlCamara,usercamara,passcamara,sitio,'MICHELLE');


                    fechabase:=IncDay(fechabase,1);
               end;

               if continuar then begin
                    q1.close;
                    q1.sql.clear;
                    q1.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION=CAST(CURRENT_TIMESTAMP AS DATE)');
                    q1.sql.add('where COPE_ID=''CONTADOR''');
                    q1.ExecSQL;
               end;

          end;


     except
          on e:exception do begin
               error:='Error al obtener datos de conteo, posible error de conexion con la camara: '+e.Message;
               Synchronize(informarEstadoEstadoCamara);
          end;
     end;

     end;

     function sincronizarConteo(cadena:string):Boolean;
     var
          conex:TIdHTTP;
          parametros:TStringList;
          host:string;
          respuesta:string;
          intentos:integer;

     //Revision de proceso para sincronizar los registros de conteo
     begin
          Result:=false;

          parametros := nil; conex := nil;
          try
                host:='http://ramomichelle.com:97/gastos/sincroConteo.php';

                parametros:=TStringList.create;
                conex:=TIdHTTP.Create(nil);
                //conex.ReadTimeout:=15000;

                try

                     parametros.Add('JSON='+cadena);

                     intentos:=1;
                     while intentos <=15 do begin
                          try
                               respuesta:=conex.Post(host,parametros);
                               Break;
                          except
                               on e:exception do begin
                                    Error:='Error la subir sincronizacion de conteo: intento '+IntToStr(intentos)+' '+e.Message;
                                    Synchronize(informarEstadoestadoCamara);
                                    Inc(intentos);
                               end;
                          end;
                     end;

                     if intentos>3 then begin
                          Error:='Error al subir el tabla de conteo de datos';
                          Synchronize(informarEstadoestadoCamara);
                     end;

                     if respuesta <>'OK'  then begin
                          Result:=false;
                          error:=respuesta;
                          Synchronize(informarEstadoestadoCamara);
                     end
                     else begin
                         Result:=true;
                     end;


                except
                     on e:exception do begin
                          Result:=false;
                          error:='Error al sincronizar Conteo '+e.Message;
                          Synchronize(informarEstadoestadoCamara);

                     end;
                end;

          finally
               FreeAndNil(parametros);
               FreeAndNil(conex);
          end;




     end;


     function prepararSincroConteo:boolean;
     var
          resp: string;
          q1,q2:TsqlQuery;
          seguir:Boolean;
          registro:tregconteo;

          sitio,serie,folio:string;
          database:TsqlConnection;


     begin

          try
               mensaje:='INICIA SINCRONIZACION DE CONTEO';
               Synchronize(informarEstadoestadoCamara);

               seguir:=true;

               if conexiones.obteneryconectar('JARMICH',database) then begin
                    q1:=TsqlQuery.Create(nil);
                    q1.SQLConnection:=database;

                    q2:=TsqlQuery.Create(nil);
                    q2.SQLConnection:=database;

                    continuar:=False;

               end
               else begin
                    continuar:=true;
                    error:='Error al conectar a la base SISTENA, esperando 30 segundos: '+conexiones.error;
                    Synchronize(informarEstadoestadoCamara);
               end;

               //servidor:=fmain.configuracionJarmich('URL_UP_CONTEO', true, 'http://ramomichelle.com:97/conteo/save_conteo.php', '');

               q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('SELECT * FROM TCONTEO_DATA WHERE CTDT_SINCRO=''NO''');

               try
                    q1.open;
               except
                    on e:exception do begin
                         seguir:=false;
                         mensaje:='Error al obtener la lista pendiente de conteo por sincronizar -'+e.Message;
                         Synchronize(informarEstadoestadoCamara);
                    end;
               end;

               JsonArticulos:=TJSONArray.Create;

               while not q1.Eof and seguir do begin

                    registro:=Default(TregConteo);


                    registro.CTDT_DOMINIO:=q1.fieldbyname('CTDT_DOMINIO').AsString;
                    registro.CTDT_SITIO:=q1.fieldbyname('CTDT_SITIO').AsString;
                    registro.CTDT_HORA:=formatdatetime('hh:00:00',q1.fieldbyname('CTDT_HORA').AsDateTime);
                    registro.CTDT_FECHA:=formatDateTime('yyyy-mm-dd',q1.fieldbyname('CTDT_FECHA').AsDateTime);
                    registro.CTDT_ENTRAN_TOTAL:=q1.fieldbyname('CTDT_ENTRAN_TOTAL').AsString;
                    registro.CTDT_SALEN_TOTAL:=q1.fieldbyname('CTDT_SALEN_TOTAL').AsString;
                    registro.CTDT_DUPLICADOS:=q1.fieldbyname('CTDT_DUPLICADOS').AsString;
                    registro.CTDT_PASSING:=q1.fieldbyname('CTDT_PASSING').AsString;
                    registro.CTDT_GENDER_UNKNOW:=q1.fieldbyname('CTDT_GENDER_UNKNOW').AsString;
                    registro.CTDT_GENDER_MALE:=q1.fieldbyname('CTDT_GENDER_MALE').AsString;
                    registro.CTDT_GENDER_FEMALE:=q1.fieldbyname('CTDT_GENDER_FEMALE').AsString;
                    registro.CTDT_MASK_UNKNOW:=q1.fieldbyname('CTDT_MASK_UNKNOW').AsString;
                    registro.CTDT_MASK_YES:=q1.fieldbyname('CTDT_MASK_YES').AsString;
                    registro.CTDT_MASK_NO:=q1.fieldbyname('CTDT_MASK_NO').AsString;
                    registro.CTDT_AGE_UNKNOW:=q1.fieldbyname('CTDT_AGE_UNKNOW').AsString;
                    registro.CTDT_AGE_KID:=q1.fieldbyname('CTDT_AGE_KID').AsString;
                    registro.CTDT_AGE_CHILD:=q1.fieldbyname('CTDT_AGE_CHILD').AsString;
                    registro.CTDT_AGE_TEENANGER:=q1.fieldbyname('CTDT_AGE_TEENANGER').AsString;
                    registro.CTDT_AGE_YOUNG:=q1.fieldbyname('CTDT_AGE_YOUNG').AsString;
                    registro.CTDT_AGE_PRIME:=q1.fieldbyname('CTDT_AGE_PRIME').AsString;
                    registro.CTDT_AGE_MIDDLE:=q1.fieldbyname('CTDT_AGE_MIDDLE').AsString;
                    registro.CTDT_AGE_MIDDLEAGED:=q1.fieldbyname('CTDT_AGE_MIDDLEAGED').AsString;
                    registro.CTDT_AGE_OLD:=q1.fieldbyname('CTDT_AGE_OLD').AsString;
                    registro.CTDT_GLASS_UNKNOW:=q1.fieldbyname('CTDT_GLASS_UNKNOW').AsString;
                    registro.CTDT_GLASS_YES:=q1.fieldbyname('CTDT_GLASS_YES').AsString;
                    registro.CTDT_GLASS_NO:=q1.fieldbyname('CTDT_GLASS_NO').AsString;
                    registro.CTDT_PROMEDIO_ENTRADA:=formatfloat('0.00',q1.fieldbyname('CTDT_PROMEDIO_ENTRADA').Asfloat);
                    registro.CTDT_VENTA:=formatfloat('0.00',q1.fieldbyname('CTDT_VENTA').Asfloat);
                    registro.CTDT_TICKETS:=q1.fieldbyname('CTDT_TICKETS').AsString;
                    registro.CTDT_TC_PROMEDIO:=formatfloat('0.00',q1.fieldbyname('CTDT_TC_PROMEDIO').Asfloat);
                    registro.CTDT_ARTICULOS:=q1.fieldbyname('CTDT_ARTICULOS').AsString;
                    registro.CTDT_PIEZAS:=q1.fieldbyname('CTDT_PIEZAS').AsString;


                    with registro do begin
                         JsonElement:=TJSONObject.Create;
                         with jsonElement do begin
                              addpair('CTDT_DOMINIO',CTDT_DOMINIO);
                              addpair('CTDT_SITIO',CTDT_SITIO);
                              addpair('CTDT_HORA',CTDT_HORA);
                              addpair('CTDT_FECHA',CTDT_FECHA);
                              addpair('CTDT_ENTRAN_TOTAL',CTDT_ENTRAN_TOTAL);
                              addpair('CTDT_SALEN_TOTAL',CTDT_SALEN_TOTAL);
                              addpair('CTDT_DUPLICADOS',CTDT_DUPLICADOS);
                              addpair('CTDT_PASSING',CTDT_PASSING);
                              addpair('CTDT_GENDER_UNKNOW',CTDT_GENDER_UNKNOW);
                              addpair('CTDT_GENDER_MALE',CTDT_GENDER_MALE);
                              addpair('CTDT_GENDER_FEMALE',CTDT_GENDER_FEMALE);
                              addpair('CTDT_MASK_UNKNOW',CTDT_MASK_UNKNOW);
                              addpair('CTDT_MASK_YES',CTDT_MASK_YES);
                              addpair('CTDT_MASK_NO',CTDT_MASK_NO);
                              addpair('CTDT_AGE_UNKNOW',CTDT_AGE_UNKNOW);
                              addpair('CTDT_AGE_KID',CTDT_AGE_KID);
                              addpair('CTDT_AGE_CHILD',CTDT_AGE_CHILD);
                              addpair('CTDT_AGE_TEENANGER',CTDT_AGE_TEENANGER);
                              addpair('CTDT_AGE_YOUNG',CTDT_AGE_YOUNG);
                              addpair('CTDT_AGE_PRIME',CTDT_AGE_PRIME);
                              addpair('CTDT_AGE_MIDDLE',CTDT_AGE_MIDDLE);
                              addpair('CTDT_AGE_MIDDLEAGED',CTDT_AGE_MIDDLEAGED);
                              addpair('CTDT_AGE_OLD',CTDT_AGE_OLD);
                              addpair('CTDT_GLASS_UNKNOW',CTDT_GLASS_UNKNOW);
                              addpair('CTDT_GLASS_YES',CTDT_GLASS_YES);
                              addpair('CTDT_GLASS_NO',CTDT_GLASS_NO);
                              addpair('CTDT_PROMEDIO_ENTRADA',CTDT_PROMEDIO_ENTRADA);
                              addpair('CTDT_VENTA',CTDT_VENTA);
                              addpair('CTDT_TICKETS',CTDT_TICKETS);
                              addpair('CTDT_TC_PROMEDIO',CTDT_TC_PROMEDIO);
                              addpair('CTDT_ARTICULOS',CTDT_ARTICULOS);
                              addpair('CTDT_PIEZAS',CTDT_PIEZAS);
                         end;

                         JsonArticulos.AddElement(JsonElement);
//                         freeAndNil(JsonElement);
                    end;

                    q1.Next;
               end;

               //IdAntiFreeze1.Active := False;
               //IdAntiFreeze1.Destroy;

               if sincronizarConteo(JsonArticulos.ToString) then begin
                    q1.Close;
                    q1.Open;

                    while not q1.Eof do begin
                         q2.Close;
                         q2.sql.Clear;
                         q2.SQL.Add('update tconteo_data set ctdt_sincro=''SI''');
                         q2.SQL.Add('where ctdt_dominio='''+q1.FieldByName('ctdt_dominio').AsString+''' and ctdt_sitio='''+q1.FieldByName('ctdt_sitio').AsString+''' and ctdt_fecha='''+formatdatetime('yyyy-mm-dd',q1.FieldByName('ctdt_fecha').AsDatetime)+''' and ctdt_hora='''+formatdatetime('hh:nn',q1.FieldByName('ctdt_hora').AsDatetime)+'''');
                         try
                              q2.ExecSQL;
                         except
                              on e:exception do begin
                                   mensaje:='Error en al marcar los registros como sincronizados -'+e.Message;
                                   Synchronize(informarEstadoestadoCamara);
                              end;
                         end;

                         q1.next;
                    end;

               end;


          except
               on e:exception do begin
                   mensaje:='Error en el proceso de sincronizacion de vonteo de datos -'+e.Message;
                   Synchronize(informarEstadoestadoCamara);

               end;
          end;
          freeAndNil(JsonArticulos);
          JsonElement:=nil;

          mensaje:='TERMINAL SINCRONIZACION DE CONTEO';
          Synchronize(informarEstadoestadoCamara);

          if Assigned(database) then begin database.Close; database.CloseDataSets; freeandnil(database); end;
          if Assigned(q1) then begin q1.Close; freeandnil(q1); end;
          if Assigned(q2) then begin q2.Close; freeandnil(q2); end;
     end;


begin
      CoInitialize(nil); // Inicializa COM en el hilo
     actualizarConteo;
     prepararSincroConteo;

end;

procedure TCamaraConteo.InformarEstadoEstadoCamara;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoConteo.Lines.Count > 1000 then
      Fmain.memoConteo.Clear;

    if localError <> '' then begin
      fmain.memoConteo.Lines.Add(localError);
      Fmain.memoConteo.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoConteo.Lines.Add(localMensaje);
      Fmain.memoConteo.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

end.
