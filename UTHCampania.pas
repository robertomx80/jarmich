unit UTHCampania;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData,
    System.Net.HttpClient, System.Net.HttpClientComponent,System.Net.URLClient,
    System.NetEncoding,
    system.ZLib,
     Data.FMTBcd,
       Data.DBXCommon,math
    ;


type
  THCampania = class(TThread)
  private
    { Private declarations }
    error,mensaje:String;
    servidorEgresos:String;

    procedure InformarEstadoCampania;
    procedure InformarEstadoGancho;

  public
     conexiones:TTnsnames;
     sitio:string;

  private
     procedure buscarSitioBloques(sitio:string);
     function descargarBloques(id:string):boolean;

     function DescomprimirTexto(const Comprimido: TBytes): string;

     function ProcesarArticulosJSON:boolean;

     function crearEstuctura:boolean;

  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ THCampania }
type
     TArticulo = record
          Codigo: string;
          Ubicacion: string;
          Gancho: Integer;
     end;

function THCampania.DescomprimirTexto(const Comprimido: TBytes): string;
var
  InputStream, OutputStream: TMemoryStream;
  cadenas3:TstringList;
begin
  InputStream := TMemoryStream.Create;
  OutputStream := TMemoryStream.Create;

  try
    InputStream.WriteBuffer(Comprimido[0], Length(Comprimido));
    InputStream.Position := 0;
    ZDecompressStream(InputStream, OutputStream);
    SetString(Result, PChar(OutputStream.Memory), OutputStream.Size div SizeOf(Char));
    cadenas3:=Tstringlist.Create;

    cadenas3.Text:=result;

    cadenas3.SaveToFile('hola3.txt');
  finally
    InputStream.Free;
    OutputStream.Free;
  end;
end;


function THCampania.ProcesarArticulosJSON:boolean;
var
     JSONArray: TJSONArray;
     JSONValue: TJSONValue;
     JSONObject: TJSONObject;
     i: Integer;
     Articulo: TArticulo;

     qj,qj2:Tsqlquery;
     baseJ:TsqlConnection;

     qS:Tsqlquery;
     baseS:TsqlConnection;
     jsonStr:String;

     BlobStream: TStream;
     Bytes: TBytes;

     trans:TdbxTransaction;

     HTTP: TIdHTTP;
     Params: TStringList;
     Response: string;
     JsonVal: TJSONValue;
     JsonObj: TJSONObject;
     JsonArr: TJSONArray;
     ItemObj: TJSONObject;

     ARUJS_ID,ARUJS_SITIO:string;

begin
     try

          HTTP := TIdHTTP.Create(nil);
          Params := TStringList.Create;

          qJ:=Tsqlquery.Create(nil);
          qJ2:=Tsqlquery.Create(nil);
          qS:=Tsqlquery.Create(nil);
          baseJ:=TsqlConnection.Create(nil);
          baseS:=TsqlConnection.Create(nil);

          mensaje:='PRoCESANDO JSONS';
          Synchronize(InformarEstadoGancho);
          HTTP.Request.ContentType := 'application/x-www-form-urlencoded; charset=UTF-8';

          if not conexiones.obteneryconectar('JARMICH',baseJ) then begin
               mensaje:='Error al conectar con la base JARMICH :'+conexiones.error;
               Synchronize(InformarEstadoGancho);
               exit;
          end;
          qJ.SQLConnection:=baseJ;
          qJ2.SQLConnection:=baseJ;

          if not conexiones.obteneryconectar('SISTEMA',baseS) then begin
               mensaje:='Error al conectar con la base JARMICH :'+conexiones.error;
               Synchronize(InformarEstadoGancho);

               exit;
          end;

          qS.SQLConnection:=baseS;

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('select * from TARTI_UBICACION_JSON where ARUP_PROCESADO=''N'' and current_timestamp >= ARUJ_FECHA');

          try
               qj.Open;


               while not qj.Eof do begin
                    BlobStream := qj.CreateBlobStream(qj.FieldByName('ARUJ_JSON'), bmRead);
                    SetLength(Bytes, BlobStream.Size);
                    BlobStream.ReadBuffer(Bytes[0], BlobStream.Size);
                    JsonStr:=DescomprimirTexto(Bytes);

                    JSONValue := TJSONObject.ParseJSONValue(JsonStr);


                    if not Assigned(JSONValue) then begin
                         mensaje:='Ocurrio un error al hacer parser del JSON';
                         Synchronize(InformarEstadoGancho);
                         Exit;
                    end;

                    JSONArray := JSONValue as TJSONArray;

                    trans:=baseS.BeginTransaction;

                    for i := 0 to JSONArray.Count - 1 do  begin
                         JSONObject := JSONArray.Items[i] as TJSONObject;

                         Articulo.Codigo := JSONObject.GetValue<string>('ARUP_ARTICULO');
                         Articulo.Ubicacion := JSONObject.GetValue<string>('ARUP_UBICACION');
                         Articulo.Gancho := JSONObject.GetValue<Integer>('ARUP_GANCHO');

                         qS.Close;
                         qS.SQL.Clear;
                         qS.SQL.Add('UPDATE OR INSERT INTO TARTI_UBICACION_PISO (ARUP_ARTICULO,ARUP_UBICACION,ARUP_GANCHO,ARUP_FECHA_ACTUALIZACION)');
                         qS.SQL.Add('VALUES (:ARUP_ARTICULO,:ARUP_UBICACION,:ARUP_GANCHO,CURRENT_TIMESTAMP)');
                         qS.SQL.Add('MATCHING (ARUP_ARTICULO)');

                         qS.ParamByName('ARUP_ARTICULO').AsString     := articulo.Codigo;
                         qS.ParamByName('ARUP_UBICACION').AsString := articulo.Ubicacion;
                         qS.ParamByName('ARUP_GANCHO').AsString := inttostr(articulo.Gancho);


                         try
                              qS.ExecSQL;

                         except
                              on e:exception do begin
                                   mensaje:='Ocurrio un error al actualizar TARTI_UBICACION_PISO: '+qS.SQL.Text+' '+e.Message+#13+'ROLL BACK APLICADO';
                                   Synchronize(InformarEstadoGancho);
                                   baseS.RollbackFreeAndNil(trans);
                                   exit;

                              end;
                         end;

                    end;
                    mensaje:='Guardado TARTI_UBICACION_PISO ID: '+qj.FieldByName('ARUJ_ID').AsString+#13+'COMMIT APLICADO';
                    Synchronize(InformarEstadoGancho);


                    baseS.CommitFreeAndNil(trans);

                    //Avisar que el archivo ya fue procesado
                    try

                         params.Clear;
                         params.Add('SITIO='+self.sitio);
                         params.Add('ID='+qj.FieldByName('ARUJ_ID').AsString);


                         Response:='';
                         HTTP.Request.ContentType :='application/x-www-form-urlencoded';
                         response:=http.Post('http://ramomichelle.com:93/jarmich/bloques/marcarSitioProcesado.php', Params);

                         if response='OK' then begin
                              mensaje:='Marcando como procesado';
                              synchronize(InformarEstadoGancho);

                              qj2.Close;
                              qj2.SQL.Clear;
                              qj2.SQL.Add('UPDATE TARTI_UBICACION_JSON SET ARUP_PROCESADO=''S'' WHERE ARUJ_ID='''+qj.FieldByName('ARUJ_ID').AsString+'''');
                              TRY
                                   QJ2.ExecSQL
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar el registro como Procesado: '+e.Message+' - '+qj2.sql.Text;
                                        Synchronize(InformarEstadoGancho);
                                   end;
                              end;
                         end
                         else begin
                              mensaje:=response;
                              synchronize(InformarEstadoGancho);

                              qj2.Close;
                              qj2.SQL.Clear;
                              qj2.SQL.Add('UPDATE TARTI_UBICACION_JSON SET ARUP_PROCESADO=''X'' WHERE ARUJ_ID='''+qj.FieldByName('ARUJ_ID').AsString+'''');

                              TRY
                                   QJ2.ExecSQL
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar el registro como Procesado: '+e.Message+' - '+qj2.sql.Text;
                                        Synchronize(InformarEstadoGancho);
                                   end;
                              end;
                         end;
                    except
                         on e:exception do begin
                              qj2.Close;
                              qj2.SQL.Clear;
                              qj2.SQL.Add('UPDATE TARTI_UBICACION_JSON SET ARUP_PROCESADO=''X'' WHERE ARUJ_ID='''+qj.FieldByName('ARUJ_ID').AsString+'''');

                              TRY
                                   QJ2.ExecSQL
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar el registro como Procesado: '+e.Message+' - '+qj2.sql.Text;
                                        Synchronize(InformarEstadoGancho);
                                   end;
                              end;
                         end;
                    end;


                    qj.Next;

               end;
          except
               on e:exception do begin
                    mensaje:='Ocurrio un error al buscar registros de ubicaciones pendientes por procesar: '+qj.SQL.Text+' - '+e.Message;
                    Synchronize(InformarEstadoGancho);
               end;
          end;



          //Buscar registros que no se pudieron confirmar en el servidor
          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('select * from TARTI_UBICACION_JSON where ARUP_PROCESADO=''X'' and current_timestamp >= ARUJ_FECHA');

          try
               qj.Open;

               while not qj.Eof do begin

                    //Avisar que el archivo ya fue procesado
                    try
                         params.Clear;
                         params.Add('SITIO='+self.sitio);
                         params.Add('ID='+qj.FieldByName('ARUJ_ID').AsString);

                         Response:='';
                         HTTP.Request.ContentType :='application/x-www-form-urlencoded';
                         response:=http.Post('http://ramomichelle.com:93/jarmich/bloques/marcarSitioProcesado.php', Params);

                         if response='OK' then begin
                              mensaje:='Marcando como procesado';
                              synchronize(InformarEstadoGancho);

                              qj2.Close;
                              qj2.SQL.Clear;
                              qj2.SQL.Add('UPDATE TARTI_UBICACION_JSON SET ARUP_PROCESADO=''S'' WHERE ARUJ_ID='''+qj.FieldByName('ARUJ_ID').AsString+'''');
                              TRY
                                   QJ2.ExecSQL
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al marcar el registro como Procesado: '+e.Message+' - '+qj2.sql.Text;
                                        Synchronize(InformarEstadoGancho);
                                   end;
                              end;
                         end

                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al marcar els servidor como  Procesado: '+e.Message+' - '+qj2.sql.Text;
                              Synchronize(InformarEstadoGancho);
                         end;
                    end;

                    qj.Next;

               end;
          except
               on e:exception do begin
                    mensaje:='Ocurrio un error al buscar registros de ubicaciones pendientes por procesar: '+qj.SQL.Text+' - '+e.Message;
                    Synchronize(InformarEstadoGancho);
               end;
          end;








     finally
          freeandnil(params);
          freeAndNil(http);

          JSONValue.Free;

          baseS.Close;
          freeAndNil(baseS);

          qS.Close;
          freeAndNil(qS);

          baseJ.Close;
          freeAndNil(baseJ);

          qJ.Close;
          freeAndNil(qJ);

          qJ2.Close;
          freeAndNil(qJ2);
     end;

     mensaje:='TERMINA PROCESANDO JSONS';
     Synchronize(InformarEstadoGancho);


end;

function THCampania.crearEstuctura: boolean;
const
  SQLCreateTable =
    'CREATE TABLE TARTI_UBICACION_JSON (' +
    '  ARUJ_ID INTEGER NOT NULL,' +
    '  ARUJ_FECHA TIMESTAMP NOT NULL,' +
    '  ARUJ_JSON BLOB sub_type 1 segment size 30 COLLATE NONE,' +
    '  ARUP_USUARIO VARCHAR(15) CHARACTER SET NONE NOT NULL COLLATE NONE,' +
    '  ARUP_PROCESADO VARCHAR(1) CHARACTER SET NONE DEFAULT ''N'' COLLATE NONE' +
    ')';
  SQLAddPK =
    'ALTER TABLE TARTI_UBICACION_JSON ' +
    'ADD PRIMARY KEY (ARUJ_ID)';
  SQLCreateIdx =
    'CREATE INDEX IDX_TARTI_UBICACION_JSON ' +
    'ON TARTI_UBICACION_JSON (ARUJ_FECHA)';


  SQLCreateTableJ =
    'CREATE TABLE TARTI_UBICACION_PISO ('+
    'ARUP_ARTICULO VARCHAR (15) CHARACTER SET NONE NOT NULL COLLATE NONE,'+
    'ARUP_UBICACION VARCHAR (200) CHARACTER SET NONE NOT NULL COLLATE NONE,'+
    'ARUP_GANCHO INTEGER DEFAULT 0 NOT NULL,'+
    'ARUP_FECHA_ACTUALIZACION TIMESTAMP)';


  SQLAddPKJ ='ALTER TABLE TARTI_UBICACION_PISO ADD CONSTRAINT PK_TARTI_UBICACION_PISO PRIMARY KEY (ARUP_ARTICULO)';

  SQLCreateIdxJ1 ='CREATE INDEX IDX_ARUP_FECHA ON TARTI_UBICACION_PISO (ARUP_FECHA_ACTUALIZACION)';
  SQLCreateIdxJ2 ='CREATE INDEX IDX_ARUP_UBICACION ON TARTI_UBICACION_PISO (ARUP_UBICACION)';



var
     q:TsqlQuery;
     base:TsqlConnection;

begin
     mensaje:='Creando estructura para sistema de ubicacion';
     synchronize(InformarEstadoGancho);

     base:=TsqlConnection.Create(nil);
     q:=TsqlQuery.Create(nil);

     result:=true;

     try
          if conexiones.obteneryconectar('JARMICH',base) then begin
               q.Close;
               q.SQLConnection := base;

               try
                    q.SQL.Text := SQLCreateTable;
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := SQLAddPK;
                    q.ExecSQL;
               except
                    on E: Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := SQLCreateIdx;
                    q.ExecSQL;
               except
                    on E: Exception do begin
                    end;
               end;

          end
          else begin
               mensaje:='Error al conectar con la base JARMICH: '+conexiones.error;
               synchronize(InformarEstadoGancho);
          end;


          if conexiones.obteneryconectar('SISTEMA',base) then begin

               q.Close;
               q.SQLConnection := base;

               try
                    q.SQL.Text := SQLCreateTableJ;
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := SQLAddPKJ;
                    q.ExecSQL;
               except
                    on E: Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := SQLCreateIdxJ1;
                    q.ExecSQL;
               except
                    on E: Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := SQLCreateIdxJ2;
                    q.ExecSQL;
               except
                    on E: Exception do begin
                    end;
               end;

               try
                    q.Close;
                    q.SQL.Clear;
                    q.SQL.Add('drop view VCOMPBODEGA');
                    q.ExecSQL;
               except
               end;

                try
                    q.SQL.Text :=
                          'CREATE VIEW VCOMPBODEGA ( '+
                          '    SITIO, ARTICULO, DESCRIPCION, PRDT_PRECIO, BOD_ALMACEN, ALM_DISPONIBLE, ALM_ENVIADA, '+
                          '    ALM_EXIS_FINAL, ALM_PRDT_TOTAL, BOD_VENTAS, VEN_DISPONIBLE, VEN_ENVIADA, VEN_EXIS_FINAL, '+
                          '    VEN_PRDT_TOTAL, LINEA, SUBLINEA, PROVEEDOR, PROV_NOMBRE, ANTIGUEDAD, MONEDERO, DESCUENTO, '+
                          '    VENTAS, VALOR_VENTAS, COSTO_VENTAS, FECHA_ULT_VENTA, CODIGO_ALTERNO, COMISION, PEDIMENTO, '+
                          '    UBICACION, USU_MODI_UBI, FECHA_MODI_UBI, APLICAMONEDERO, FACTPROMOCION, ARUP_UBICACION, '+
                          '    ARUP_GANCHO, XSURTIR) AS  '+
                          'SELECT BOD.EXIS_SITIO, ARTI_ARTICULO, ARTI_DESCRIPCION, '+
                          '       CAST(PRDT_PRECIO AS NUMERIC(6,2)) PRDT_PRECIO, '+
                          '       BOD.EXIS_BODEGA, BOD.EXIS_DISPONIBLE, BOD.EXIS_ENVIADA, '+
                          '       BOD.EXIS_DISPONIBLE+BOD.EXIS_ENVIADA BOD_FINAL, '+
                          '       CAST((BOD.EXIS_DISPONIBLE+BOD.EXIS_ENVIADA)*PRDT_PRECIO AS NUMERIC(6,2)) PRDT_TOTAL, '+
                          '       VEN.EXIS_BODEGA, VEN.EXIS_DISPONIBLE, VEN.EXIS_ENVIADA, '+
                          '       VEN.EXIS_DISPONIBLE+VEN.EXIS_ENVIADA VEN_FINAL, '+
                          '       CAST((VEN.EXIS_DISPONIBLE+VEN.EXIS_ENVIADA)*PRDT_PRECIO AS NUMERIC(6,2)) PRDT_TOTAL2, '+
                          '       ARTI_CLAS1, ARTI_CLAS2, ARTI_PROVEEDOR, PROV_NOMBRE, ARTI_FECHA_ENT, ARTI_PUNTOS, '+
                          '       CASE PRDT_PRECIO WHEN 0 THEN CAST(0.00 AS NUMERIC(6,2)) ELSE CAST(PRDT_DESCUENTO/PRDT_PRECIO*100 AS NUMERIC(6,2)) END PRDT_DESCUENTO, '+
                          '       ARAD_VENTAS, CAST(ARAD_VALOR_VENTAS AS NUMERIC(10,2)) ARAD_VALOR_VENTAS, '+
                          '       CAST(ARAD_COSTO_VENTAS AS NUMERIC(10,2)) ARAD_COSTO_VENTAS, ARAD_FECHA_ULT_VENTA, '+
                          '       ARTI_CODIGO_ALTERNO, ARTI_COMISIONDIRECTA, ARTI_PEDIMENTO, UBI.EXIS_UBICACION, '+
                          '       UBI.EXIS_USU_MODI_UBI, UBI.EXIS_FECHA_MODI_UBI, ARTI_APLICAMONEDERO, ARTI_FACPROMO, '+
                          '       ARUP_UBICACION, ARUP_GANCHO, '+
                          '       CASE WHEN (ARUP_GANCHO - VEN.EXIS_DISPONIBLE) > BOD.EXIS_DISPONIBLE THEN BOD.EXIS_DISPONIBLE ELSE ARUP_GANCHO - VEN.EXIS_DISPONIBLE END '+#13+
                          'FROM TARTICULO LEFT OUTER JOIN TEXISTENCIA BOD ON '+
                          '     BOD.EXIS_ARTICULO = ARTI_ARTICULO AND BOD.EXIS_BODEGA IN (''BODEGA'',''GRANEL'') '+
                          '     LEFT OUTER JOIN TEXISTENCIA VEN ON '+
                          '     VEN.EXIS_ARTICULO = ARTI_ARTICULO AND VEN.EXIS_BODEGA IN (''VENTA'') '+
                          '     LEFT OUTER JOIN TPRECIO_DET ON ARTI_ARTICULO = PRDT_ARTICULO '+
                          '     LEFT OUTER JOIN TARTI_ADDS ON ARTI_ARTICULO = ARAD_ARTICULO '+
                          '     LEFT OUTER JOIN TPROVEEDOR ON ARTI_PROVEEDOR = PROV_PROVEEDOR '+
                          '     LEFT OUTER JOIN TEXISTENCIA UBI ON '+
                          '         UBI.EXIS_BODEGA = (SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_MASTER=''PRINCIPAL'' AND CONF_REGISTRO=''BODEGA_UBICA'') AND '+
                          '         UBI.EXIS_ARTICULO = ARTI_ARTICULO '+
                          '     LEFT OUTER JOIN TARTI_UBICACION_PISO ON ARTI_ARTICULO = ARUP_ARTICULO '+
                          'WHERE PRDT_LISTA=''GENERAL''  '+
                          '  AND ARAD_SITIO=(SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_MASTER=''PRINCIPAL'' AND CONF_REGISTRO=''SITIO_LOCAL'') ';
                    q.ExecSQL;
                except
                    on E:Exception do begin
                    end;
                end;

          end
          else begin
               mensaje:='Error al conectar con la base SISTEMA: '+conexiones.error;
               synchronize(InformarEstadoGancho);
          end;


           if conexiones.obteneryconectar('KEY',base) then begin

               q.Close;
               q.SQLConnection := base;

               try
                    q.SQL.Text := 'DELETE FROM KCAMPO_VISTA WHERE KCV_TABLA=''VCOMPBODEGA''';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text:='update KMODULO set KMO_PADRE=''REPINVENTARIO'', KMO_ORDEN=14 where KMO_MODULO=''VENTAXARTIC''';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                         mensaje:=e.message;
                         mensaje:='1';
                    end;
               end;




                try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''SITIO'',''SITIO'',64,0,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 2
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ARTICULO'',''ARTICULO'',94,1,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 3
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''DESCRIPCION'',''DESCRIPCION'',304,2,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 4
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''PRDT_PRECIO'',''PRECIO'',118,3,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 5
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''BOD_ALMACEN'',''BOD_ALMACEN'',95,4,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 6
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ALM_DISPONIBLE'',''EXISTENCIA ALMACEN'',110,5,''#,##0'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 7
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ALM_ENVIADA'',''ALM_ENVIADA'',90,6,''#,##0'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 8
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ALM_EXIS_FINAL'',''ALM_EXIS_FINAL'',106,7,''#,##0'',''ftFloat'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 9
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ALM_PRDT_TOTAL'',''ALM_PRDT_TOTAL'',118,8,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 10
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''BOD_VENTAS'',''BOD_VENTAS'',86,9,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 11
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VEN_DISPONIBLE'',''EXISTENCIA VENTA'',110,10,''#,##0'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 12
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VEN_ENVIADA'',''VEN_ENVIADA'',90,11,''#,##0'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 13
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VEN_EXIS_FINAL'',''VEN_EXIS_FINAL'',106,12,''#,##0'',''ftFloat'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 14
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VEN_PRDT_TOTAL'',''VEN_PRDT_TOTAL'',118,13,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 15
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''LINEA'',''LINEA'',64,14,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 16
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''SUBLINEA'',''SUBLINEA'',65,15,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 17
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''PROVEEDOR'',''PROVEEDOR'',81,16,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 18
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''PROV_NOMBRE'',''PROV_NOMBRE'',604,17,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 19
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''ANTIGUEDAD'',''ANTIGUEDAD'',208,18,'''',''ftTimeStamp'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 20
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''MONEDERO'',''MONEDERO'',94,19,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 21
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''DESCUENTO'',''DESCUENTO'',118,20,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 22
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VENTAS'',''VENTAS'',64,21,''#,##0.00'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 23
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''VALOR_VENTAS'',''VALOR_VENTAS'',118,22,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 24
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''COSTO_VENTAS'',''COSTO_VENTAS'',118,23,''#,##0.00'',''ftFMTBcd'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 25
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''FECHA_ULT_VENTA'',''FECHA_ULT_VENTA'',208,24,'''',''ftTimeStamp'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 26
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''CODIGO_ALTERNO'',''CODIGO_ALTERNO'',124,25,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 27
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''COMISION'',''COMISION'',65,26,''#,##0.00'',''ftSingle'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 28
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''PEDIMENTO'',''PEDIMENTO'',244,27,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 29
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''UBICACION'',''UBICACION'',150,28,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;

                 // 30
                 try
                   q.SQL.Text :=
                     'INSERT INTO KCAMPO_VISTA ' +
                     '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                     'VALUES ' +
                     '(''VCOMPBODEGA'',''USU_MODI_UBI'',''USU_MODI_UBI'',97,29,'''',''ftString'',''SI'')';
                   q.ExecSQL;
                 except end;


                 //31
                 q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''FECHA_MODI_UBI'',''FECHA_MODI_UBI'',208,30,'''',''ftTimeStamp'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

                 //32
                    q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''APLICAMONEDERO'',''APLICAMONEDERO'',118,31,'''',''ftString'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

                 //33
                    q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''FACTPROMOCION'',''FACTPROMOCION'',110,32,'''',''ftString'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

                 //34
                    q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''XSURTIR'',''PZAS X SURTIR'',118,35,''#,##0'',''ftSingle'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

                 //35

                    q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''ARUP_UBICACION'',''UBICACION_PISO'',150,33,'''',''ftString'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

                 //36
                    q.SQL.Text :=
                      'INSERT INTO KCAMPO_VISTA ' +
                      '(KCV_TABLA,KCV_CAMPO,KCV_DESCRIPCION,KCV_TAMANIO,KCV_ORDEN,KCV_FORMATO,KCV_TIPO,KCV_VISIBLE) ' +
                      'VALUES ' +
                      '(''VCOMPBODEGA'',''ARUP_GANCHO'',''STOCK X GANCHO'',70,34,'''',''ftString'',''SI'')';
                    try
                         q.ExecSQL;
                    except end;

               //FILTRO

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                                   '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                                   'VALUES'+
                                   '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VEN_EXIS_FINAL'','''',0,''G'',13,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VEN_PRDT_TOTAL'','''',0,''G'',14,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''LINEA'','''',0,''G'',15,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''SUBLINEA'','''',0,''G'',16,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''PROVEEDOR'','''',0,''G'',17,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                                        q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''BOD_ALMACEN'','''',0,''G'',5,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''PRDT_PRECIO'','''',0,''G'',4,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''COSTO_VENTAS'','''',0,''G'',24,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''DESCRIPCION'','''',0,''G'',3,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''PROV_NOMBRE'','''',0,''G'',18,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ANTIGUEDAD'','''',0,''G'',19,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''MONEDERO'','''',0,''G'',20,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ALM_DISPONIBLE'',''1'',4,''G'',6,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try  q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ALM_ENVIADA'','''',0,''G'',7,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ALM_EXIS_FINAL'','''',0,''G'',8,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''BOD_VENTAS'','''',0,''G'',10,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VEN_DISPONIBLE'',''2'',5,''G'',11,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''APLICAMONEDERO'','''',0,''G'',32,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''CODIGO_ALTERNO'','''',0,''G'',26,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''FECHA_MODI_UBI'','''',0,''G'',31,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''PEDIMENTO'','''',0,''G'',28,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''FACTPROMOCION'','''',0,''G'',33,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VENTAS'','''',0,''G'',22,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''DESCUENTO'','''',0,''G'',21,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VEN_ENVIADA'','''',0,''G'',12,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ARUP_UBICACION'',''AD'',13,''G'',34,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ALM_PRDT_TOTAL'','''',0,''G'',9,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ARUP_GANCHO'','''',0,''G'',35,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''USU_MODI_UBI'','''',0,''G'',30,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''XSURTIR'','''',0,''G'',36,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''VALOR_VENTAS'','''',0,''G'',23,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''SITIO'','''',0,''G'',1,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''ARTICULO'','''',0,''G'',2,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''UBICACION'','''',0,''G'',29,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''SI'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''COMISION'','''',0,''G'',27,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;
               except
                    on E:Exception do begin
                    end;
               end;

               try
                    q.SQL.Text := 'INSERT INTO KFILTRO'+
                    '  (KFI_USUARIO,KFI_MODULO,KFI_FILTRO,KFI_CAMPO,KFI_VALORCAD,KFI_VALORNUM,KFI_TIPO,KFI_ORDEN,KFI_NOTA,KFI_FECHA,KFI_EDITABLE,KFI_VISIBLE)'+
                    'VALUES'+
                    '  (''ROBERTO'',''VCOMPBODEGA'',''RESURTIR BLOQUE'',''FECHA_ULT_VENTA'','''',0,''G'',25,''Es necesario modificar �nicamente el campo "UBICACI�N", ingresando el nombre de la clasificaci�n correspondiente al bloque a surtir.'',''07/01/2025 12:50:49'',''NO'',''NO'')';
                    q.ExecSQL;

               except
                    on E:Exception do begin
                    end;
               end;


          end
          else begin
               mensaje:='Error al conectar con la base JARMICH: '+conexiones.error;
               synchronize(InformarEstadoGancho);
          end;

     finally
          q.Free;
          base.Free;
     end;
     mensaje:='Fin Creando estructura para sistema de ubicacion';
     synchronize(InformarEstadoGancho);

end;

function THCampania.descargarBloques(id:string):boolean;
var
     HttpClient: TNetHTTPClient;
     Response: IHTTPResponse;
     JsonValue: TJSONValue;
     JsonObj: TJSONObject;
     JsonArr: TJSONArray;
     Item: TJSONValue;
     I: Integer;
     Aurl:String;
      FormData: TStringList;
      B64: string;
      Bytes: TBytes;
      MS: TMemoryStream;
      q:TsqlQuery;
      base:TsqlConnection;
      BlobStream: TMemoryStream;

begin
     HttpClient := TNetHTTPClient.Create(nil);
     q:=TsqlQuery.Create(nil);
     base:=tsqlConnection.Create(nil);

     result:=False;

     try
          formData:=TstringList.Create;
          formData.Add('ID='+id);
          Aurl:='http://ramomichelle.com:93/jarmich/bloques/buscarbloques.php';
          Response := HttpClient.POST(AURL,formdata);

          if Response.StatusCode <> 200 then begin
               mensaje:='HTTP error '+inttostr(Response.StatusCode)+' '+Response.StatusText;
               Synchronize(InformarEstadoCampania);
               exit
          end;


          JsonValue := TJSONObject.ParseJSONValue(Response.ContentAsString());

          if not Assigned(JsonValue) then begin
               mensaje:='Respuesta inv�lida: no es JSON';
               Synchronize(InformarEstadoCampania);
               exit;
          end;

          try
               if JsonValue is TJSONObject then begin
                    JsonObj := JsonValue as TJSONObject;

                    if JsonObj.GetValue('error') <> nil then  begin
                         mensaje:='Error del servidor: '+JsonObj.GetValue<string>('error');
                         Synchronize(InformarEstadoCampania);
                         Exit;
                    end
                    else begin
                         mensaje:='Respuesta recibida, pero no es un array de datos';
                         Synchronize(InformarEstadoCampania);
                         Exit;
                    end;
               end
               else
               if JsonValue is TJSONArray then  begin

                    JsonArr := JsonValue as TJSONArray;



                    if not conexiones.obteneryconectar('JARMICH',base) then begin
                         mensaje:='Ocurrio un error al conectar con la base JARMICH: '+conexiones.error;
                         Synchronize(InformarEstadoCampania);
                         exit;
                    end;

                    q.SQLConnection:=base;

                    for I := 0 to JsonArr.Count - 1 do   begin

                         Item := JsonArr.Items[I];

                         if Item is TJSONObject then begin
                              JsonObj := Item as TJSONObject;

                              q.close;
                              q.sql.clear;
                              q.sql.add('SELECT ARUJ_ID from TARTI_UBICACION_JSON WHERE ARUJ_ID='''+JsonObj.GetValue<Integer>('id').ToString+'''');

                              try
                                   q.open;
                              except
                                   on e:exception do begin
                                        mensaje:='Ocurrio un error al consultar el registro de bloque existente: '+e.Message+' - '+q.SQL.Text;
                                        Synchronize(InformarEstadoCampania);
                                        exit;
                                   end;
                              end;

                              if q.IsEmpty then begin
                                   q.SQL.Text :='INSERT INTO TARTI_UBICACION_JSON ' +
                                                '(ARUJ_ID, ARUJ_FECHA, ARUJ_JSON, ARUP_USUARIO) ' +
                                                'VALUES (:ID, :FECHA, :JSON, :USUARIO)';

                                   q.ParamByName('ID').AsString     := JsonObj.GetValue<Integer>('id').ToString;
                                   q.ParamByName('FECHA').AsDateTime := ISO8601ToDate( Item.GetValue<string>('fecha') );
                                   q.ParamByName('USUARIO').AsString := JsonObj.GetValue<string>('usuario');

                                   B64     := Item.GetValue<string>('datos');
                                   Bytes := TNetEncoding.Base64.DecodeStringToBytes(B64);
                                   BlobStream := TMemoryStream.Create;

                                   try
                                        if Length(Bytes) > 0 then
                                             BlobStream.WriteBuffer(Bytes[0], Length(Bytes));

                                        BlobStream.Position := 0;

                                        q.ParamByName('JSON').LoadFromStream(BlobStream, ftBlob);
                                   except
                                        on e:exception do begin
                                             mensaje:='Error procesando BLOB';
                                             Synchronize(InformarEstadoCampania);
                                        end;
                                   end;

                                   TRY
                                        q.ExecSQL;
                                        result:=true;
                                   except
                                        on e:exception do begin
                                             mensaje:='Error insertando registro: '+q.SQL.Text+' '+e.message;
                                             Synchronize(InformarEstadoCampania);

                                        end;
                                   end;
                              end
                              else
                                   result:=true;

                              BlobStream.Free;
                         end;
                    end;

               end
               else begin
                    mensaje:='El formato del JSON no es v�lido';
                    Synchronize(InformarEstadoCampania);
               end;

          finally
               JsonValue.Free;
          end;
     finally
          HttpClient.Free;
          freeAndNil(formData);

          q.close;
          freeAndNil(q);

          base.Close;
          freeAndNil(base);
     end;
end;

procedure THCampania.buscarSitioBloques(sitio:string);
var
     HTTP: TIdHTTP;
     Params: TStringList;
     Response: string;
     JsonVal: TJSONValue;
     JsonObj: TJSONObject;
     JsonArr: TJSONArray;
     ItemObj: TJSONObject;
     i: Integer;
     ARUJS_ID,ARUJS_SITIO:string;

begin
     HTTP := TIdHTTP.Create(nil);
     Params := TStringList.Create;

     mensaje:='Buscando BLOQUES de SITIO';
     Synchronize(InformarEstadoGancho);

     try
          HTTP.Request.ContentType := 'application/x-www-form-urlencoded; charset=UTF-8';

          Params.Add('SITIO=' + sitio);

          try
               Response := HTTP.Post('http://ramomichelle.com:93/jarmich/bloques/buscarSitioBloques.php', Params);

               mensaje:='Buscanso bloques de este sitio';
               synchronize(InformarEstadoGancho);

               JsonVal := TJSONObject.ParseJSONValue(Response);

               if not Assigned(JsonVal) then  begin
                    mensaje:='la respueta no es un JSN Valido: '+response;
                    synchronize(InformarEstadoGancho);
                    exit;
               end;

               try
                    if JsonVal.TryGetValue<TJSONObject>('error', JsonObj) then begin
                    end
                    else  begin

                         JsonArr := (JsonVal as TJSONObject).GetValue<TJSONArray>('records');

                         if (JsonArr = nil) then begin
                              mensaje:='BLOQUES: No hay registros nuevos';
                              synchronize(InformarEstadoGancho);
                              Exit;
                         end
                         else
                         if JsonArr.Count = 0 then begin
                              mensaje:='BLOQUES: No hay registros nuevos';
                              synchronize(InformarEstadoGancho);
                              Exit;
                         end;


                         for i := 0 to JsonArr.Count - 1 do begin

                              ItemObj := JsonArr.Items[i] as TJSONObject;
                              ARUJS_ID:=ItemObj.GetValue<String>('ARUJS_ID');

                              if descargarBloques(ARUJS_ID) then begin
                                   params.Clear;
                                   params.Add('SITIO='+sitio);
                                   params.Add('ID='+ARUJS_ID);

                                   try
                                        Response:='';
                                         HTTP.Request.ContentType :='application/x-www-form-urlencoded';
                                        response:=http.Post('http://ramomichelle.com:93/jarmich/bloques/marcarSitioBloques.php', Params);
                                        if response='OK' then begin
                                             mensaje:='Marcando como sincronizado';
                                             synchronize(InformarEstadoGancho);
                                        end
                                        else begin
                                             mensaje:=response;
                                             synchronize(InformarEstadoGancho);
                                        end;

                                   except
                                        on e:exception do begin
                                             mensaje:='Error en la llamada al endpoint para marcar el registro como sincronizado: '+e.message+' - '+Response;
                                             synchronize(InformarEstadoGancho);

                                        end;
                                   end;

                                   //Avisar que se sincronizo


                              end;

                         end;
                    end;
               finally
                    JsonVal.Free;
               end;
          except
               on e:exception do begin
                    error:='Ocurrio un error en la llamada al endpoin: '+e.Message;
                    synchronize(InformarEstadoGancho);

               end;

          end;
     finally
          Params.Free;
          HTTP.Free;
     end;

end;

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
     mensaje:='Inicia el hilo de revision de datos de campa�a';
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
                    error:='Error al obtener el ultimo IDModif de la tabla de camapa�as: ' + e.message+' '+q.SQL.Text;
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
                         error:='Ocurrio un error al tratar de descargar la lista de camapa�as: '+e.Message;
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
                              error:='Error en el ciclo de guardado de camapa�as: '+e.Message;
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
                         error:='Ocurrio un error al descargar la lista de usuarios de camapa�as: '+e.Message;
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
                                                  error:='Error al marcar los usuario de camapa�a en el servidor: '+e.Message;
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
                              error:='Error en el ciclo de guardado de usuarios de camap�as: '+e.Message;
                              Synchronize(InformarEstadoCampania);
                         end;
                    end;
               end;
          end;

          //Validar campa�as descargadas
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
                         error:='Error al obtener el ultimo IDModif de la tabla de camapa�as: ' + e.message+' '+q.SQL.Text;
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
                                        error:='Error al marcar los usuario de camapa�a en el servidor: '+e.Message;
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
                    notificarPush(sitio,'JARMICH','Error al obtener el ultimo idmodif de KDOCUMENTACION '+q.SQL.Text+' ' +e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                              notificarPush(sitio,'JARMICH','Error al descargar json del servidor para kdocumentacion '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                    notificarPush(sitio,'JARMICH','Error en el servidor de php: '+readServer,'Documentaci�n','N30.004.02','APPNOTI');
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

                                                            notificarPush(sitio,'JARMICH','Error al guardar el blinario del documento, C�digo:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versi�n: '+ArrayElement.GetValue<String>('DOC_VERSION')+' Aritmetich error or String Truncation','Documentaci�n','N30.004.02','APPNOTI');
                                                            //q.SQLConnection.Commit(TD);


                                                            repetir:=false;
                                                            intentos:=0;
                                                       except
                                                            on e:exception do begin
                                                                 continuar:=false;
                                                                 repetir:=false;
                                                                 error:='Ocurrio un error al descargar el archivo: '+e.Message;
                                                                 Synchronize(InformarEstadoCampania);
                                                                 notificarPush(sitio,'JARMICH','Error al guardar el binario del documento, C�digo:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versi�n: '+ArrayElement.GetValue<String>('DOC_VERSION'),'Documentaci�n','N30.004.02','APPNOTI');
                                                                 q.SQLConnection.Rollback(TD);
                                                            end;
                                                       end;
                                                  end;

                                                  repetir:=false;

                                             except
                                                  on e:Exception do begin
                                                       error:='Ocurrio un error al actualizar el coumento: '+e.Message;
                                                       Synchronize(InformarEstadoCampania);
                                                       notificarPush(sitio,'JARMICH','Error descargar el binario del documento, C�digo:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versi�n: '+ArrayElement.GetValue<String>('DOC_VERSION')+' '+q.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                                             notificarPush(sitio,'JARMICH','Error al o actualizar o guardar el registro del documento, C�digo:'+ArrayElement.GetValue<String>('DOC_CODIGO')+' Versi�n: '+ArrayElement.GetValue<String>('DOC_VERSION'),'Documentaci�n','N30.004.02','APPNOTI');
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
                         notificarPush(sitio,'JARMICH','Error al obtener el idmodif de kdocumento_menu '+q.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                              notificarPush(sitio,'JARMICH','Erro al obtener json de kdocumento_menu '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
                              continuar:=false;
                         end;
                    end;
               end;

               if continuar then begin
                    if pos('ERROR', readServer) > 0 then begin
                         Delete(readServer, 1, Length('ERROR:'));
                         error:='Ocurrio un error del lado del servidor KDOCUMENTO_MENU: '+readServer;
                         Synchronize(InformarEstadoCampania);
                         notificarPush(sitio,'JARMICH','Error en el servidor de PHP '+readserver,'Documentaci�n','N30.004.02','APPNOTI');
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
                                                  notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_SITIOS, C�digo:'+ArrayElement.GetValue<String>('KDM_CODIGO')+' Versi�n: '+ArrayElement.GetValue<String>('KDM_VERSION')+' '+q2.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
                                             end;
                                        end;
                                   except
                                        on e: Exception do begin
                                             continuar:=false;
                                             error:='Error al insertar o actualizar el registro de kdocumento_menu: '+q.SQL.Text+' '+e.Message;
                                             Synchronize(InformarEstadoCampania);
                                             notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_MENU, Usuario: '+_usuario+' C�digo:'+_codigo+' Versi�n: '+_version+' '+ q2.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');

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
                                   notificarPush(sitio,'JARMICH','Error al guardar el registro de KDOCUMENTO_MENU '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                         notificarPush(sitio,'JARMICH','Error al obtener los registros de kdocumentos_vistas para subir al servidor','Documentaci�n','N30.004.02','APPNOTI');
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
                                   notificarPush(sitio,'JARMICH','Error al subir informacion de kdocumentos_vistas ','Documentaci�n','N30.004.02','APPNOTI');
                                   continuar:=false;
                              end;
                         end;

                         if continuar then begin
                              if pos('ERROR', readServer) > 0 then begin
                                   Delete(readServer, 1, Length('ERROR:'));
                                   error:='Ocurrio un error del lado del servidor KDOCUMENTO_VISTAS: '+readServer;
                                   Synchronize(InformarEstadoCampania);
                                   notificarPush(sitio,'JARMICH','Error al subir registro de kdocumentos_vitas en el php: '+readServer,'Documentaci�n','N30.004.02','APPNOTI');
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
                                             notificarPush(sitio,'JARMICH','Error al acutalizar el IDMODIF de kdocumentos_vistas '+q2.SQL.text+' ' +e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                    notificarPush(sitio,'JARMICH','Error al obtener los registos de kdocumentos_sitios para subir al servidor '+q.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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
                              notificarPush(sitio,'JARMICH','Error al subbir los  registos de kdocumentos_sitios  '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
                              continuar:=false;
                         end;
                    end;

                    if continuar then begin
                         if pos('ERROR', readServer) > 0 then begin
                              Delete(readServer, 1, Length('ERROR:'));
                              error:='Ocurrio un error del lado del servidor KDOCUMENTO_SITIO: '+readServer;
                              Synchronize(InformarEstadoCampania);
                              notificarPush(sitio,'JARMICH','Error en el servidor de PHP al subir los registos de kdocumentos_sitios  '+readserver,'Documentaci�n','N30.004.02','APPNOTI');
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
                                        notificarPush(sitio,'JARMICH','Error al actualizar el idmodif de kdocumentos_sitios '+q2.SQL.Text+' '+e.Message,'Documentaci�n','N30.004.02','APPNOTI');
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


          // BLOQUES
          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++


          //if crearEstuctura then begin
               buscarSitioBloques(sitio);
               ProcesarArticulosJSON;
          //end;


          //descargarBloques(sitio);
          {parametros.Clear;
          parametros.Add('SITIO='+sitio);
          url:='http://ramomichelle.com:93/bloques/buscarbloques.php';
          readserver := servr.Post(url, parametros);
          mensaje:=readserver;
          Synchronize(InformarEstadoCampania);
          }





          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++
          //+++++++++++++++++++++++++++++++
          // BLOQUES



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

     mensaje:='Terniba el hilo de revision de datos de campa�a';
     Synchronize(InformarEstadoCampania);

     Synchronize(nil,procedure
          begin
               fmain.AddLogMain('Terminando hilo '+self.ClassName);
               fmain.hiloTerminado(self.ClassName,incSecond(now,40),10);
          end
     );



     conexiones:=nil;

end;

procedure THCampania.InformarEstadoCampania;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoCampania.Lines.Count > 1000 then
      Fmain.memoCampania.Clear;

    if localError <> '' then begin
      fmain.memoCampania.Lines.Add(localError);
      Fmain.memoCampania.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoCampania.Lines.Add(localMensaje);
      Fmain.memoCampania.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

procedure THCampania.InformarEstadoGancho;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoGancho.Lines.Count > 1000 then
      Fmain.memoGancho.Clear;

    if localError <> '' then begin
      fmain.memoGancho.Lines.Add(localError);
      Fmain.memoGancho.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoGancho.Lines.Add(localMensaje);
      Fmain.memoGancho.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

end.
