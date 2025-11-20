unit UHiloSincroEgresos;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,UTnsNames,Winapi.Messages,System.JSON,Vcl.Dialogs,Winapi.ShellAPI,
  Data.DBXJSONCommon,
  vcl.forms,
  IdMultipartFormData,
  system.StrUtils,
  Vcl.StdCtrls,
  system.IOUtils,
  System.Variants,
  IdAntiFreezeBase, Vcl.IdAntiFreeze
  ;

type
     TRegArqueo=record
         ARQ_SITIO:string;
         ARQ_NUM:integer;
         ARQ_FECHA:Tdate;
         ARQ_ESTADO:string;
         ARQ_UNIFICAR_MORRALLA:string;
         ARQ_CAJA1_FONDO:real;
         ARQ_CAJA1_CAPTURADO:Real;
        ARQ_CAJA2_FONDO:Real;
        ARQ_CAJA2_CAPTURADO:Real;
        ARQ_CHICA_FONDO:real;
        ARQ_CHICA_CAPTURADO:Real;
        ARQ_MORRALLA_FONDO:Real;
        ARQ_MORRALLA_CAPTURADO:Real;
        ARQ_FONDOCAJA_FONDO:Real;
        ARQ_FONDOCAJA_CAPTURADO:Real;
        ARQ_USUCREA:string;
        ARQ_FECHACREA:TDateTime;
        ARQ_VENTAEFECTIVO:Real;
        ARQ_PERIODO:Tdate;
        ARQ_DEPOSITOSC2:Real;
        ARQ_NOMBREARQUEO,
        ARQ_CHICA_SINREEMBOLSO,
        ARQ_CAJA1_HOY,
        ARQ_CAJA1_PENDIENTE,
        ARQ_CAJA2_PENDIENTE,
        ARQ_CHICA_PENDIENTE,
        ARQ_MORRALLA_PENDIENTE,
        ARQ_FONDOCAJA_PENDIENTE:string;
        ARQ_CHICA_TOPE,
        ARQ_MORRALLA_TOPE,
        ARQ_FONDOCAJA_TOPE:Real;
        ARQ_TOTALFONDOS:String;
     end;

     TRegComparativo=record
          EGCP_FECHA:string;
          EGCP_SITIO:string;
          EGCP_REGISTROS_EGR:string;
          EGCP_REGISTROS_EGRB:string;
     end;

     TRegArqueoDet=record
          ARQD_SITIO:string;
          ARQD_NUM:integer;
          ARQD_FONDO:string;
          ARQD_TIPO:string;
          ARQD_VALOR:Real;
          ARQD_ORDEN:integer;
          ARQD_CANTIDAD:integer;
     end;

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

     TTSincronizacionEgresos = class(TThread)
     private
     { Private declarations }

          comparativo:Tregcomparativo;
          continuar:boolean;
//          errormsg:String;
          terminarEjecucion:Boolean;
          lstSitio,
          lstFecha,
          lstNum:TlistBox;

          listacp:TStringList;
          error:string;


          arqueo:TRegArqueo;
          arqueoDet:TRegArqueoDet;

          jString:string;
          JArray:TJSONArray;
          JValue,ArrayElement: TJSonValue;

          JsonData:TJSONObject;
          JsonArticulos:TJSONArray;
          JsonElement:TjsonObject;


          url_egresos,
          puerto_egresos,
          carpeta_egresos:string;

          function sincronizarDetalle(cadena,sitio,numero:string):Boolean;
          function sincronizarArqueo(cadena,sitio,numero:string):Boolean;
          function sincronizarComparativo(cadena:String):Boolean;

          function sincronizarConteo(cadena:string):Boolean;

          procedure logControlHilo(const s:string);

     public
          conexiones:TTnsNames;
          vedServidorFotos,
          url_sincro,
          puerto_sincro,
          carpeta_sincro,
          noti_sitio:string;



          database:TSQLConnection;
          databaseS:TSQLConnection;

          directorioApp:string;

          idSincro:string;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;
          procedure DescargarPDFBIN(Sitio,Fecha,Folio,Archivo:string);

     protected
          //database:TSQLConnection;
           //database,
           qryEGRESOBIN,
           qrySINCRO,qrySINCRO2,
           qj,qj2,
           qryNotificacion:TSQLQuery;

           th1:TSQLQuery;

          procedure Execute; override;
//          procedure sincronizarEgresos;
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

procedure TTSincronizacionEgresos.DescargarPDFBIN(Sitio, Fecha, Folio,
  Archivo: string);
var
     base: TSQLConnection;
     qryEGRESOBIN: TSQLQuery;
     ruta:String;

begin
    if conexiones.obteneryconectar('EGRESOBIN', base) then  begin
            ruta:=ExtractFilePath(application.ExeName);

            qryEGRESOBIN:=Tsqlquery.Create(nil);
            qryEGRESOBIN.SQLConnection:=base;
            qryEGRESOBIN.Close;
            qryEGRESOBIN.SQL.Clear;
            qryEGRESOBIN.SQL.Add('select * from TEGRESO where EGR_SITIO='''+Sitio+''' and EGR_FECHA='''+Fecha+''' AND EGR_NUM='''+Folio+''' ');
            try
               qryEGRESOBIN.Open;
            except
                  On e : Exception do begin
                         error:='Error en la Consulta'+
                                'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+
                                   'Sentencia SQL ______________________________'+#13+qryEGRESOBIN.SQL.Text;
                                logControlHilo(error);
                                Synchronize(informarestadoestado);
                  end
            end;
            if (not qryEGRESOBIN.IsEmpty) and (not qryEGRESOBIN.FieldByName('EGR_ADJUNTO').IsNull) then
            begin
                  TBlobField(qryEGRESOBIN.FieldByName('EGR_ADJUNTO')).SaveToFile(ruta+'\Temporales\'+Archivo);
            end;

            qryEGRESOBIN.Close;
            freeandNil(qryEGRESOBIN);
    end;

end;

procedure TTSincronizacionEgresos.Execute;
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
     campoSitio:String;

     mh1:TThread;

     registros:Integer;

     readserver:string;

     hosts:string;
     actual:integer;
         s:string;

    x,y,Max:Integer;
    RutaBlob:string;
    UltId,cad,PHPSQL,Error:string;
    StreamPHP:TMemoryStream;
    seguir:Boolean;
    Registro,Dato,Campo,Valor,ArmandoValor,WherePHP:string;
    Blob: TMemoryStream;
    llave,registro2,consultaselect,consultadelete,wheredelete,che_llave:string;

    PHPResultado,PHPResultado2,SQL:string;

    tablaActual:String;

    vchklSIncroFotos0:Boolean;
    vchklSIncroFotos1:Boolean;
    vchklSIncroFotos2:Boolean;

    lstDescarga: Tstringlist;
    lstIdTabla: Tstringlist;
    lstWherePHP: Tstringlist;

    tmparchivo:string;

    ruta:string;

    qg:TSQLQuery;
    baseg:TSQLConnection;
    qauxiliar:TSQLQuery;

    cuadrarFondos:Boolean;

    Caja1,
    Caja1Deposito:Real;

    continuarAlerta:Boolean;


    function SincronizarFacturas:boolean;
     var
          stream: TIdMultipartFormDataStream;
          resp: string;
          IdAntiFreeze1:TIdAntiFreeze;
          q1,q2:TsqlQuery;
          seguir:Boolean;
          temporal:String;
          http2:Tidhttp;
          servidor:String;

          sitio,serie,folio:string;


     begin

          try
               mensaje:='INICIA SINCRONIZACION DE XML';
               Synchronize(informarestadoestado);

               seguir:=true;

               q1:=TsqlQuery.Create(nil);
               q1.SQLConnection:=qj.SQLConnection;

               q2:=TsqlQuery.Create(nil);
               q2.SQLConnection:=qj.SQLConnection;

               {
               IdAntiFreeze1 := TIdAntiFreeze.Create(nil);
               IdAntiFreeze1.Active := True;
               }

               servidor:=fmain.configuracionJarmich('EGRESOS','URL_UP_XML', true, 'http://ramomichelle.com/felectronica/save_xml.php', '');

  if Assigned(q1) then q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('SELECT * FROM TFAC_ELECTRONICA_XML WHERE FAEX_SINCRO=''NO''');
               try
                    q1.open;
               except
                    on e:exception do begin
                         seguir:=false;
                         mensaje:='Error al obtener la lista pendiente de xml por sincronizar -'+e.Message;
                         Synchronize(informarestadoestado);
                    end;
               end;

               while not q1.Eof and seguir do begin
                    sitio:='';
                    serie:='';
                    folio:='';

                    sitio:=q1.FieldByName('FAEX_SITIO').AsString;
                    serie:=q1.FieldByName('FAEX_SERIE').AsString;
                    folio:=q1.FieldByName('FAEX_FOLIO').AsString;

                    mensaje:='Sincronizando factura :'+serie+'-'+folio;
                    Synchronize(informarestadoestado);

                    temporal := ExtractFilePath(application.ExeName)+'Temporales\' + formatdatetime('"XML"_hhmmsszzzzddmmyyyy', now) + '.xml';

                    try
                         TBlobField(Q1.FieldByName('FAEX_XML')).SaveToFile(temporal);
                    except
                         on e: Exception do begin
                              seguir:=false;
                              mensaje:='Error al guardar el archivo XML fisico -'+e.Message;
                              Synchronize(informarestadoestado);
                         end;
                    end;

                    if seguir then begin
                         try
                              Stream:=TIdMultipartFormDataStream.Create;
                              stream.AddFormField('sitio',sitio).ContentTransfer:='8bit';
                              stream.AddFormField('serie',serie).ContentTransfer:='8bit';
                              stream.AddFormField('folio',folio).ContentTransfer:='8bit';
                              Stream.AddFile('fac_xml',temporal,'text-html');

                              if seguir then begin
                                   try
                                        http2:=Tidhttp.Create(nil);
                                        resp := http2.Post(servidor,stream);

                                        mensaje:=resp;
                                        Synchronize(informarestadoestado);

                                        if resp='OK' then begin
                                             q2.Close;
                                             q2.SQL.Clear;

                                             q2.SQL.Add('UPDATE TFAC_ELECTRONICA_XML SET FAEX_SINCRO=''SI'' WHERE FAEX_SITIO='''+sitio+''' AND FAEX_SERIE='''+serie+''' AND FAEX_FOLIO='''+folio+'''');
                                             try
                                                  q2.ExecSQL;
                                             except
                                                  on e:exception do begin
                                                       mensaje:='Ocurrio un error al marcar el registro como sincronizado -'+e.Message+' - '+q2.SQL.Text;
                                                       Synchronize(informarestadoestado);
                                                  end;
                                             end;
                                        end;

                                        freeAndNil(http2);
                                   except
                                        on e: Exception do begin
                                             mensaje:='Error en la llamada al servidor -'+e.Message;
                                             Synchronize(informarestadoestado);
                                        end;
                                   end;
                              end;

                              stream.Free;
                         except
                              on e:exception do begin
                                   mensaje:='Error al preparar la llamada al servidor - '+e.Message;
                                   Synchronize(informarestadoestado);
                              end;
                         end;
                    end;

                    try
                         deletefile(pchar(temporal));
                    except
                         on e:exception do begin
                              mensaje:='Error al eliminar el archivo temporal - '+e.Message;
                              Synchronize(informarestadoestado);
                         end;
                    end;

                    q1.Next;

               end;

               //IdAntiFreeze1.Active := False;
               //IdAntiFreeze1.Destroy;
               q1.Close;
               freeandnil(q1);

          except
               on e:exception do begin
                   mensaje:='Error en el proceso de sincronizacion de XML -'+e.Message;
                   Synchronize(informarestadoestado);
               end;
          end;

          mensaje:='TERMINAL SINCRONIZACION DE XML';
          Synchronize(informarestadoestado);

     end;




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

function limpiar(cad:string):string;
begin
     if cad <> '' then
     while cad[Length(cad)]=' ' do Delete(cad,Length(cad),1);
     Result:=cad;
end;

function notificarActividad(estado,mensaje:String):Boolean;
var
    conex:TIdHTTP;
    parametros_n:TStringList;
    continuar:Boolean;
    host,puerto,carpeta:string;
    res:string;


begin
     {try
           try
                host:=fmain.configuracionJarmich('EGRESOS','URL_ACTIVIDAD', true, 'http://ramomichelle.com', '');
                puerto:= fmain.configuracionJarmich('EGRESOS','PUERTO_ACTIVIDAD', true, '93', '');
                carpeta:=fmain.configuracionJarmich('EGRESOS','CARPETA_ACTIVIDAD', true, 'jarmich', '');


                host:=host+':'+puerto+'/'+carpeta+'/notificasincroEgreso.php';
                parametros_n:=TStringList.create;
                conex:=TIdHTTP.Create(nil);
                conex.ReadTimeout:=10000;

                parametros_n.Add('SITIO='+noti_sitio);
                parametros_n.Add('ESTADO='+estado);
                parametros_n.Add('MENSAJE='+mensaje);
                res:=conex.Post(host,parametros_n);
           except
                on e:exception do begin
                     //showmessage(e.Message+' 1');
                     Error :='Error al notificar estado al servidor '+e.Message;
                     logControlHilo(error);
                end;
           end;

     finally
          FreeAndNil(parametros_n);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
     }
end;




procedure crearAlerta(tipo, mensaje: string);
      var
           formato:string;
           seguir:boolean;
           id:String;

      begin
           id:='(select coalesce(max(aler_id),0)+1 aler_id from talertas where aler_fecha=current_date)';

           th1.close;
           th1.sql.clear;
           th1.sql.add('insert into talertas (aler_fecha,aler_sitio,aler_id,aler_hora,aler_tipo,aler_mensaje)');
           th1.sql.add(' values (current_date,'''+noti_sitio+''','+id+',current_timestamp,'''+tipo+''','''+mensaje+''')');
           try
                th1.ExecSQL;
           except
                on e:exception do begin
                     error:='Error al insertar una nueva alerta: '+conexiones.error;
                     logControlHilo(error);
                     notificarActividad('ERROR',error);
                     Synchronize(informarestadoestado);
                end;
           end;
           th1.Close;
      end;



      procedure FIM_CrearNotificacion(App, Mensaje, titulo, Tipo, Permiso: string; conexion:TSQLConnection);

          begin
               Delete(Mensaje, 1001, Length(Mensaje));
               Delete(titulo, 101, Length(titulo));



               qryNotificacion.Close;
               qryNotificacion.sql.Clear;
               qryNotificacion.sql.Add('insert into KNOTIFICACION ' +
                       '(KNO_ID,KNO_SITIO,KNO_APP,KNO_MODULO,KNO_MENSAJE,KNO_TITULO,KNO_TIPO,KNO_PERMISO,USERMODIF,IDMODIF) '
                       + ' values ((select coalesce(max(KNO_ID),0)+1 KNO_ID from KNOTIFICACION ),'''
                       + noti_sitio + ''',''' + App + ''',''' +
                    'VEGRESO' + ''',''' + Mensaje + ''',''' + titulo +
                       ''',''' + Tipo + ''',''' + Permiso + ''',''' +
                       noti_sitio +
                       ''',(select * from TRAERCONSECUTIVO(''KNOTIFICAD'',''KNOTIFICACION'')))');

               try
                    qryNotificacion.ExecSQL;
               except
                    On e: Exception do
                    begin
                         error:='Error al insrtar una notificacion local: '+e.Message;
                         logControlHilo(error);
                         notificarActividad('ERROR',error);
                         Synchronize(informarestadoestado);

                    end
               end;

          end;




//function DescargarBlobPHP(TipoSincro,Tabla,SQL,RutaBLOB,Campo:string):TStream;
procedure DescargarBlobPHP(TipoSincro,Tabla,SQL,RutaBLOB,Campo:string; var Blob:TMemoryStream);
var stream:TIdMultipartFormDataStream;
Cadena:string;
IdHTTP1:TIdHTTP;

begin
     try
        IdHTTP1:=TIdHTTP.Create(nil);
        IdHTTP1.ReadTimeout:=15000;
        Stream:=TIdMultipartFormDataStream.Create;
        stream.AddFormField('pTipoSincro',TipoSincro).ContentTransfer:='8bit';
        stream.AddFormField('pTabla',Tabla).ContentTransfer:='8bit';
        stream.AddFormField('pSQL',SQL).ContentTransfer:='8bit';
        stream.AddFormField('pRutaBLOB',RutaBLOB).ContentTransfer:='8bit';
        stream.AddFormField('pCampo',Campo).ContentTransfer:='binary';
        if FileExists(RutaBLOB) then Stream.AddFile('ArchivoBLOB',RutaBLOB,'text-html');
        IdHTTP1.Post(vedServidorFotos+'SincroEgresosv1.php',Stream,Blob);
     except
          on e:exception do begin
               seguir:=false;
               mensaje:='Ocurrio un error al descargar el archivo binario'+#13+#13+
                        'Mensaje del sistema:'+#13+e.Message;
               logControlHilo(mensaje);
               Synchronize(InformarEstadoEstado);

          end;
     end;
     FreeAndNil(idhttp1);
end;

function ArmarValoresPHP(tabla,campo,valor:string):string;
var
   ADOQuery1:TSQLQuery;

begin
     ADOQuery1:=TSQLQuery.Create(nil);
     ADOQuery1.SQLConnection:=qrySINCRO.SQLConnection;

     ADOQuery1.Close; ADOQuery1.SQL.Clear;
     ADOQuery1.SQL.ADD('SELECT R.RDB$FIELD_NAME AS NombreColumna,F.RDB$FIELD_TYPE FROM RDB$RELATION_FIELDS R LEFT JOIN RDB$FIELDS F ON R.RDB$FIELD_SOURCE = F.RDB$FIELD_NAME WHERE R.RDB$RELATION_NAME='''+tabla+''' and R.RDB$FIELD_NAME='''+campo+'''');
     try
        ADOQuery1.Open;
     except
           On e : Exception do begin
              seguir:=false;
              mensaje:='Error en la Consulta'+
                   'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                   'Sentencia SQL ______________________________'+#13+ADOQuery1.SQL.Text;
              logControlHilo(mensaje);

           end
     end;

     if seguir then begin
           Result:=''''+ valor +'''';
           if not ADOQuery1.IsEmpty then begin
               case ADOQuery1.Fields[1].AsInteger of
                    14,37,40: Result := ''''+ valor +'''';
                    7,8,16,9,10,11,27: if valor='' then Result:='NULL' ELSE Result := ''''+ valor +'''';
                    12: if valor='' then Result :='NULL' ELSE Result := ''''+ valor +'''';
                    35: if valor='' then Result :='NULL' ELSE Result := ''''+ valor +'''';
                    13: if valor='' then Result :='NULL' ELSE Result := ''''+ valor +'''';
                    261:begin
                            //if valor='' then Result := 'NULL' else Result := ''''+ valor +'''';
                            Result := ':'+limpiar(Trim(campo));
                        end;
               end;
           end;
     end;

     ADOQuery1.close;
     freeAndnil(ADOQuery1);
end;

function ArmarMatching(tabla:string):string;
var
   ADOQuery1:TSQLQuery;

begin
     ADOQuery1:=TSQLQuery.Create(nil);
     ADOQuery1.SQLConnection:=qrySINCRO.SQLConnection;

     ADOQuery1.Close; ADOQuery1.SQL.Clear;
     ADOQuery1.SQL.ADD('SELECT ');
     ADOQuery1.SQL.ADD('    S.RDB$FIELD_NAME ');
     ADOQuery1.SQL.ADD('FROM ');
     ADOQuery1.SQL.ADD('    RDB$INDEX_SEGMENTS S ');
     ADOQuery1.SQL.ADD('LEFT JOIN ');
     ADOQuery1.SQL.ADD('    RDB$RELATION_CONSTRAINTS C ');
     ADOQuery1.SQL.ADD('        ON S.RDB$INDEX_NAME = C.RDB$INDEX_NAME ');
     ADOQuery1.SQL.ADD('WHERE ');
     ADOQuery1.SQL.ADD('    C.RDB$RELATION_NAME   = '''+tabla+''' AND ');
     ADOQuery1.SQL.ADD('    C.RDB$CONSTRAINT_TYPE = ''PRIMARY KEY'' ');
     ADOQuery1.SQL.ADD('ORDER BY ');
     ADOQuery1.SQL.ADD('    S.RDB$FIELD_POSITION ');
     try
        ADOQuery1.Open;
     except
           On e : Exception do begin
              seguir:=false;
              mensaje:='Error en la Consulta'+
                   'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                   'Sentencia SQL ______________________________'+#13+ADOQuery1.SQL.Text;
              logControlHilo(mensaje);

           end
     end;

     Result:='';

     if seguir then begin
           while NOT ADOQuery1.Eof do begin
                if Result<>'' then
                     Result:=Result + ', '
                else
                     Result:='matching (';
                Result := Result + Trim(ADOQuery1.Fields[0].AsString);
                ADOQuery1.Next
           end;
     end;

     if Result<>'' then
          Result := Result + ') ';

     ADOQuery1.close;
     freeAndnil(ADOQuery1);
end;

function EsCampoLLave(tabla,campo:string):Boolean;
var
   ADOQuery1:TSQLQuery;

begin
     ADOQuery1:=TSQLQuery.Create(nil);
     ADOQuery1.SQLConnection:=qrySINCRO.SQLConnection;

     ADOQuery1.Close; ADOQuery1.SQL.Clear;
     ADOQuery1.SQL.ADD('SELECT ');
     ADOQuery1.SQL.ADD('    S.RDB$FIELD_NAME ');
     ADOQuery1.SQL.ADD('FROM ');
     ADOQuery1.SQL.ADD('    RDB$INDEX_SEGMENTS S ');
     ADOQuery1.SQL.ADD('LEFT JOIN ');
     ADOQuery1.SQL.ADD('    RDB$RELATION_CONSTRAINTS C ');
     ADOQuery1.SQL.ADD('        ON S.RDB$INDEX_NAME = C.RDB$INDEX_NAME ');
     ADOQuery1.SQL.ADD('WHERE ');
     ADOQuery1.SQL.ADD('    C.RDB$RELATION_NAME   = '''+tabla+''' AND ');
     ADOQuery1.SQL.ADD('    C.RDB$CONSTRAINT_TYPE = ''PRIMARY KEY'' AND');
     ADOQuery1.SQL.ADD('RDB$FIELD_NAME = '''+campo+''' ');
     try
        ADOQuery1.Open;
     except
           On e : Exception do begin
              seguir:=false;
              mensaje:='Error en la Consulta'+
                   'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                   'Sentencia SQL ______________________________'+#13+ADOQuery1.SQL.Text;
              logControlHilo(mensaje);

           end
     end;
     if not ADOQuery1.IsEmpty then Result:=True else Result:=False;

     ADOQuery1.close;
     freeAndnil(ADOQuery1);
end;

function UpdateInsertPHP(TipoSincro,Tabla,SQL,RutaBLOB:string):string;
var stream:TIdMultipartFormDataStream;
var LJSONValue: TJSONValue;
    Sender:TObject;
    IdHTTP1:TIdHTTP;

begin
     IdHTTP1:=TIdHTTP.Create(nil);
     IdHTTP1.Disconnect;
     IdHTTP1.ReadTimeout:=30000;
     try
          Stream:=TIdMultipartFormDataStream.Create;
          stream.AddFormField('pTipoSincro',TipoSincro).ContentTransfer:='8bit';
          stream.AddFormField('pTabla',Tabla).ContentTransfer:='8bit';
          stream.AddFormField('pSQL',SQL).ContentTransfer:='8bit';
          stream.AddFormField('pRutaBLOB',RutaBLOB).ContentTransfer:='8bit';
          stream.AddFormField('pCampo','').ContentTransfer:='8bit';
          if FileExists(RutaBLOB) then Stream.AddFile('ArchivoBLOB',RutaBLOB,'text-html');

          Result:=IdHTTP1.Post(vedServidorFotos+'SincroEgresosv1.php',Stream);//SERVIDOR WEB

          if TipoSincro = 'Descarga' then begin
               if (Pos('PHPResult',Result) > 0) then begin
                    Delete(Result,1,9);
                    LJSONValue:=TJSONObject.ParseJSONValue(TEncoding.UTF8.GetBytes(Result),0);
                    Result:=LJSONValue.ToString;
                    Result:='PHPResult'+Result;
               end;
          end;
          Stream.Destroy;

     except
          On e : Exception do begin
               seguir:=false;
               mensaje:='error sqlphp UpdateInsertPHP'+#13+e.Message+#13+Result;
               Result:=mensaje;
               logControlHilo(mensaje);
               Synchronize(InformarEstadoEstado);
          end;
     end;
     IdHTTP1.Disconnect;
     freeAndNil(idhttp1);
end;

function ArmarEncabezado(tabla:string):string;
var
   ADOQuery1:TSQLQuery;

begin
     ADOQuery1:=TSQLQuery.Create(nil);
     ADOQuery1.SQLConnection:=qrySINCRO.SQLConnection;

     ADOQuery1.Close; ADOQuery1.SQL.Clear;
     ADOQuery1.SQL.ADD('SELECT ');
     ADOQuery1.SQL.ADD('    R.RDB$FIELD_NAME, ');
     ADOQuery1.SQL.ADD('    F.RDB$FIELD_TYPE ');
     ADOQuery1.SQL.ADD('FROM ');
     ADOQuery1.SQL.ADD('     RDB$RELATION_FIELDS R');
     ADOQuery1.SQL.ADD(' LEFT JOIN ');
     ADOQuery1.SQL.ADD('     RDB$FIELDS F');
     ADOQuery1.SQL.ADD('         ON R.RDB$FIELD_SOURCE = F.RDB$FIELD_NAME ');
     ADOQuery1.SQL.ADD('WHERE ');
     ADOQuery1.SQL.ADD('    R.RDB$RELATION_NAME='''+tabla+''' ');
     ADOQuery1.SQL.ADD('ORDER BY ');
     ADOQuery1.SQL.ADD('    R.RDB$FIELD_POSITION ');
     try
        ADOQuery1.Open;
     except
           On e : Exception do begin
              seguir:=false;
              mensaje:='Error en la Consulta'+
                   'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                   'Sentencia SQL ______________________________'+#13+ADOQuery1.SQL.Text;
              logControlHilo(mensaje);
           end
     end;
     Result:='';
     while NOT ADOQuery1.Eof do begin
          if Result<>'' then Result:=Result + ', ' else Result:='update or insert into '+tabla+' (';
          Result := Result + Trim(ADOQuery1.Fields[0].AsString);
          ADOQuery1.Next
     end;
     if Result<>'' then
          Result := Result + ') ';

     ADOQuery1.close;
     freeAndnil(ADOQuery1);
end;

function ArmarValores(prefijo,tabla,Tipo,Sincro:string):string;
var qtmp:TSQLQuery;
    ADOQuery1:TSQLQuery;

begin
     ADOQuery1:=TSQLQuery.Create(nil);
     ADOQuery1.SQLConnection:=qrySINCRO.SQLConnection;

     qtmp:=TSQLQuery.Create(nil);
     qtmp:=qrySINCRO;

     ADOQuery1.Close; ADOQuery1.SQL.Clear;
     ADOQuery1.SQL.ADD('SELECT ');
     ADOQuery1.SQL.ADD('    R.RDB$FIELD_NAME AS NombreColumna, ');
     ADOQuery1.SQL.ADD('    F.RDB$FIELD_TYPE ');
     ADOQuery1.SQL.ADD(' FROM ');
     ADOQuery1.SQL.ADD('     RDB$RELATION_FIELDS R ');
     ADOQuery1.SQL.ADD(' LEFT JOIN ');
     ADOQuery1.SQL.ADD('     RDB$FIELDS F ');
     ADOQuery1.SQL.ADD('         ON R.RDB$FIELD_SOURCE = F.RDB$FIELD_NAME ');
     ADOQuery1.SQL.ADD('WHERE ');
     ADOQuery1.SQL.ADD('    R.RDB$RELATION_NAME='''+tabla+''' ');
     ADOQuery1.SQL.ADD('ORDER BY ');
     ADOQuery1.SQL.ADD('    R.RDB$FIELD_POSITION ');
     try
        ADOQuery1.Open;
     except
           On e : Exception do begin
              seguir:=false;
              mensaje:='Error en la Consulta'+
                   'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                   'Sentencia SQL ______________________________'+#13+ADOQuery1.SQL.Text;
              logControlHilo(mensaje);

           end
     end;
     Result:='';
     while NOT ADOQuery1.Eof do begin
          if Result<>'' then
               Result:=Result + ', '
          else
               Result:='values ( ';
          if (Trim(ADOQuery1.Fields[0].Text)=prefijo+'_IDMODIF') and (Tipo='S') then
              Result := Result + '(select * from TRAERCONSECUTIVO(''SISCORH'','''+tabla+'''))'
          else BEGIN
             case ADOQuery1.Fields[1].AsInteger of
                  14,37,40: Result := Result + '''' + qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsString + '''' ;
                  7,8,16,9,10,11,27: if qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsString='' then Result:=Result+'NULL' ELSE Result := Result + '''' + qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsString + '''' ;
                  12: if (qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsString='') then Result:=Result+'NULL' ELSE Result := Result + '''' + FormatDateTime('YYYY-MM-DD',qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsDateTime) + '''' ;
                  35: Result := Result + '''' + FormatDateTime('YYYY-MM-DD hh:nn:ss',qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsDateTime) + '''' ;
                  13: Result := Result + '''' + FormatDateTime('hh:nn:ss',qtmp.fieldByName(limpiar(Trim(ADOQuery1.Fields[0].AsString))).AsDateTime) + '''' ;
                  261:begin
                           if Sincro <> 'PHP' then Result := Result + ':'+limpiar(Trim(ADOQuery1.Fields[0].AsString)) else Result := Result + '?';
                      end;
             end;
          end;
          ADOQuery1.Next;
     end;
     if Result<>'' then
          Result := Result + ') ';

     qtmp:=nil;

     ADOQuery1.close;
     freeAndnil(ADOQuery1);



end;


function configuracionJarmich(master, registro: string; crear: Boolean; valor, comentario: string): string;
var
     base: TSQLConnection;
     q1: TSQLQuery;

begin
     try
          Result := '';
          q1 := TSQLQuery.Create(nil);

          if conexiones.obteneryconectar('JARMICH', base) then  begin
               q1.SQLConnection := base;
               q1.close;
               q1.sql.Clear;
               q1.sql.Add('Select conf_valor from tconfiguracionv2 where conf_master=''' + master + ''' and conf_registro=''' + registro + '''');

               try
                    q1.Open;
                    if q1.IsEmpty then  begin
                         if crear then  begin
                              q1.close;
                              q1.SQL.Clear;
                              q1.sql.add('INSERT INTO TCONFIGURACIONV2 (conf_master,conf_registro,conf_comentario,conf_valor)');
                              q1.sql.add('VALUES(''' + master + ''',''' + registro + ''',''' + comentario + ''',''' + valor + ''')');

                              try
                                   q1.ExecSQL;
                              except
                                   on e: Exception do  begin
                                        mensaje:='Error al crear el registro de configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message;
                                        synchronize(informarEstadoEstado);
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
                    on e: exception do  begin
                         mensaje:='Error al buscar el valor de la configuracion: ' + q1.SQL.Text + ' ' + #13 + e.Message;
                         synchronize(informarEstadoEstado);
                    end;
               end;

               base.CloseDataSets;
               base.Close;
               q1.close;
               FreeAndNil(base);
               FreeAndNil(q1);
          end
          else begin
               mensaje:='No se puede conectar a la base JARMICH: ' + conexiones.error;
               synchronize(informarEstadoEstado);
          end;
     except
          on e: exception do  begin
               mensaje:='Error al obtener configuraciones: ' + registro + ' ' + #13 + e.Message;
               synchronize(informarEstadoEstado);
          end;
     end;
end;


begin
     OutputDebugString('SINCROEGRESOS:::: 1');
     try
           try
                 logControlHilo('Inicia Hilo de Sincronizacion Egresos');
                 mensaje:='Inicia proceso de sincronizacion de Egresos';
                 //notificarActividad('OK','Inicia proceso de sincronizacion de Egresos');
                 Synchronize(informarestadoestado);


                 seguir:=True;

                 continuar:=True;
                 terminarEjecucion:=false;
                 error:='';

                 tablas:=TStringList.Create;

                 logControlHilo('Inicia Validar Conexiones');

                           if conexiones.obteneryconectar('JARMICH',database) then begin

                                qj:=TSQLQuery.Create(nil);
                                qj.SQLConnection:=database;
                                //DATABASE:=nil;


                           end
                           else begin
                                continuar:=false;
                                error:='Error al conectar a la base JARMICH, esperando 30 segundos: '+conexiones.error;
                                logControlHilo(error);
                                notificarActividad('ERROR',error);
                                Synchronize(informarestadoestado);

                           end;


                           if conexiones.obteneryconectar('SISTEMA',database) then begin

                                qrySINCRO:=TSQLQuery.Create(nil);
                                qrySINCRO.SQLConnection:=database;

                                qrySINCRO2:=TSQLQuery.Create(nil);
                                qrySINCRO2.SQLConnection:=database;

                                th1:=TSQLQuery.Create(nil);
                                th1.SQLConnection:=database;


                           end
                           else begin
                                continuar:=false;
                                error:='Error al conectar a la base SISTEMA, esperando 30 segundos: '+conexiones.error;
                                logControlHilo(error);
                                notificarActividad('ERROR',error);
                                Synchronize(informarestadoestado);

                           end;

                           if conexiones.obteneryconectar('EGRESOBIN',database) then begin

                                qryEGRESOBIN:=TSQLQuery.Create(nil);
                                qryEGRESOBIN.SQLConnection:=database;


                           end
                           else begin
                                continuar:=false;
                                error:='Error al conectar a la base EGRESOBIN, esperando 30 segundos: '+conexiones.error;
                                logControlHilo(error);
                                notificarActividad('ERROR',error);
                                Synchronize(informarestadoestado);
                           end;


                           if conexiones.obteneryconectar('KEY',database) then begin
                              qryNotificacion:=TSQLQuery.Create(nil);
                              qryNotificacion.SQLConnection:=database;


                           end
                           else begin
                                continuar:=false;
                                error:='Error al conectar a la base BDKEY, esperando 30 segundos: '+conexiones.error;
                                logControlHilo(error);
                                notificarActividad('ERROR',error);
                                Synchronize(informarestadoestado);

                           end;
                      


                 logControlHilo('Termina crear conexiones');

                 vedServidorFotos:= fmain.configuracionJarmich('EGRESOS','SERVIDOR_EGRESOS', True, 'http://egresos.ramomichelle.com:97/gastos/', 'URL para sincronizar egresos');


                 url_sincro:=configuracionJarmich('EGRESOS','URL_SERVIDOR', true, 'http://egresos.ramomichelle.com','');
                 puerto_sincro:=configuracionJarmich('EGRESOS','URL_PUERTO', true, '97', '');
                 carpeta_sincro:=configuracionJarmich('EGRESOS','URL_CARPETA', true, 'jarmich', '');

                 ruta:=ExtractFilePath(application.ExeName);

                 if continuar then begin
                      PHPSQL:='';
                      PHPResultado:='';
                      seguir:=True;

                      logControlHilo('Inicia Buscar Tablas');
                      qrySINCRO.Close;
                      qrySINCRO.SQL.Clear;
                      qrySINCRO.SQL.Add('select conf_valor from tconfiguracion where conf_master=(SELECT conf_valor from tconfiguracion where conf_registro=''SITIO_LOCAL'') and conf_registro=''IdSincronizacion''');
                      try
                           qrySINCRO.Open;
                           idsincro:=qrySINCRO.fieldbyname('CONF_VALOR').asString;
                      except
                           on e:exception do begin
                                seguir:=false;
                                error:='Ocurrio un error al obtener el id de sincronizacion '+e.Message;
                                logControlHilo(error);
                                notificarActividad('ERROR',error);
                           end;
                      end;
                      OutputDebugString('SINCROEGRESOS:::: 3');


                      if seguir then begin
                            qj.Close;
                            qj.sql.Clear;
                            qj.SQL.Add('select * from tconfiguracion where conf_registro like ''%SINC_EGRESOS%'' order by conf_registro');

                            try
                                 qj.Open;
                            except
                                 on e:Exception do begin
                                      seguir:=false;
                                      mensaje:='Ocurrio un error al obtener la lista de tablas por sincronizar'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                                      logControlHilo(mensaje);
                                      notificarActividad('ERROR',mensaje);
                                      Synchronize(InformarEstadoEstado);
                                 end;
                            end;
                      end;
                      OutputDebugString('SINCROEGRESOS:::: 4');
                      logControlHilo('Termina buscar tablas');

                      if seguir and qj.IsEmpty then begin
                           seguir:=false;
                           mensaje:='No hay tablas para sincronizar';
                           Synchronize(InformarEstadoEstado);
                           notificarActividad('ERROR',mensaje);
                           logControlHilo(mensaje);
                      end;

                      if seguir then begin
                           tablaActual:='';
                           cad:='';

                           logControlHilo('Comienza la subida');

                           while not qj.Eof and seguir do begin
                                tablaActual:=qj.FieldByName('CONF_VALOR').AsString;
                                mensaje:='SINCRONIZANDO TABLA '+tablaActual;
                                logControlHilo(mensaje);
                                Synchronize(InformarEstadoEstado);
                                //notificarActividad('OK',mensaje);

                                qrySINCRO.Close; qrySINCRO.SQL.Clear;
                                qrySINCRO.SQL.Add('select * from '+tablaactual+' where USERMODIF='''+IdSincro+''' and IDMODIF>0 ORDER BY IDMODIF');

                                try
                                     qrySINCRO.Open;
                                     logControlHilo('Ejecuta query '+qrySINCRO.SQL.Text);
                                except
                                     On e : Exception do begin
                                          seguir:=false;
                                          mensaje:='Error al obtener los registros para subir al servidor'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qrySINCRO.SQL.Text;
                                          logControlHilo(mensaje);
                                          Synchronize(InformarEstadoEstado);
                                          notificarActividad('ERROR',mensaje);
                                     end
                                end;

                                if seguir then begin

                                     if not qrySINCRO.IsEmpty then begin
                                          mensaje:='SI HAY REGISTRO '+tablaActual;
                                          logControlHilo(mensaje);
                                          Synchronize(InformarEstadoEstado);
                                          Y:=0;

                                          while (not qrySINCRO.Eof) and (seguir) do begin
                                               logControlHilo('Preparando registro');
                                               RutaBlob:='';
                                               //tmparchivo:='JMtmpComprobante_'+qrySINCRO.FieldByName('EGR_SITIO').AsString+'_'+formatdatetime('yyyy-mm-dd',qrySINCRO.FieldByName('EGR_FECHA').AsDateTime)+'_'+qrySINCRO.FieldByName('EGR_NUM').AsString+'_'+FormatDateTime('ddmmyyyhhnnss',Now)+'.pdf';
                                               try
                                                    if (tablaActual='TEGRESO') {and  not qrySINCRO.FieldByName('EGR_ADJUNTO').IsNull }then begin
                                                         tmparchivo:='JMtmpComprobante_'+qrySINCRO.FieldByName('EGR_SITIO').AsString+'_'+formatdatetime('yyyy-mm-dd',qrySINCRO.FieldByName('EGR_FECHA').AsDateTime)+'_'+qrySINCRO.FieldByName('EGR_NUM').AsString+'_'+FormatDateTime('ddmmyyyhhnnss',Now)+'.pdf';
                                                    //   if fmain.buscarConfiguracion('EGRESO','Sincro.Tipo.PDF',true,'NO','Sincronizacion BDEGRESOBIN') = 'SI' then
                                                    //   begin}
                                                            DescargarPDFBIN(qrySINCRO.FieldByName('EGR_SITIO').AsString,FormatDateTime('yyyy-mm-dd',qrySINCRO.FieldByName('EGR_FECHA').AsDateTime),qrySINCRO.FieldByName('EGR_NUM').AsString,tmparchivo);
                                                    //   end else
                                                    //   begin
                                                    //        if not qrySINCRO.FieldByName('EGR_ADJUNTO').IsNull then
                                                    //             TBlobField(qrySINCRO.FieldByName('EGR_ADJUNTO')).SaveToFile(ruta+'\Temporales\'+tmparchivo);
                                                    //  end;
                                                          RutaBlob:=ruta+'\Temporales\'+tmparchivo;
                                                          if not FileExists(RutaBlob) then RutaBlob:='';
                                                    end;

                                                    if (tablaActual='TFINANZAS_RESUMEN') and  not qrySINCRO.FieldByName('FIRE_ADJUNTO').IsNull then begin
                                                         TBlobField(qrySINCRO.FieldByName('FIRE_ADJUNTO')).SaveToFile(ruta+'\Temporales\'+tmparchivo);
                                                         RutaBlob:=ruta+'\Temporales\'+tmparchivo;
                                                    end;

                                                    logControlHilo('Termina archivo adjunto');
                                               except
                                                    on e:Exception do begin
                                                         mensaje:='Error al crear archivo adjunto: '+e.Message;
                                                         logControlHilo(mensaje);
                                                         notificarActividad('ERROR',mensaje);
                                                         Synchronize(InformarEstadoEstado);
                                                         seguir:=false;
                                                    end;
                                               end;

                                               StreamPHP:=TMemoryStream.Create;

                                               y:=y+1;
                                               mensaje:='SINCRONIZANDO TABLA '+tablaActual+' REGISTRO '+FormatFloat('0',y)+' de '+IntToStr(qrySINCRO.RecordCount);
                                               Synchronize(InformarEstadoEstado);

                                               PHPSQL:=ArmarEncabezado(tablaActual)+ArmarValores(cad,tablaActual,'S','PHP')+ArmarMatching(tablaActual);
                                               logControlHilo('Armar encabezado');


                                               if (PHPSQL <> '') and seguir then begin
                                                     // COPIAR LO QUE TIENE EL MODULO EN JARMICH SUBIDA
                                                       if Pos('EGR_ADJUNTO',PHPSQL) = 0 then
                                                       begin
                                                           if tablaActual = 'TEGRESO' then PHPSQL := StringReplace(PHPSQL,') values', ',EGR_ADJUNTO) values', [rfReplaceAll]);//Forzamos el campo adjunto porque no lo toma en cuenta
                                                           if tablaActual = 'TEGRESO' then PHPSQL := StringReplace(PHPSQL,') matching', ',?) matching', [rfReplaceAll]);//Forzamos el campo adjunto porque no lo toma en cuenta
                                                       end;
                                                       // COPIAR LO QUE TIENE EL MODULO EN JARMICH SUBIDA
                                                    PHPSQL := StringReplace(PHPSQL,' ', '~', [rfReplaceAll]);//Reemplasamos espacios en blanco por ~ (Ctrl+Alt+Tecla de +*]) ya que el php falla al mandarle espacios en blanco por variable

                                                    logControlHilo('inicia Carga');
                                                    PHPResultado:=UpdateInsertPHP('Subida',tablaActual,PHPSQL,RutaBlob);
                                                    logControlHilo('Termina Carga');

                                                    if (Pos('error sqlphp',PHPResultado) > 0) then begin
                                                         seguir:=false;
                                                         mensaje:='Error al enviar PHP'+#13+PHPResultado;
                                                         logControlHilo(mensaje);
                                                         notificarActividad('ERROR',mensaje);
                                                         Synchronize(InformarEstadoEstado);
                                                    end
                                                    else begin
                                                         UltId:=qrySINCRO.fieldbyname('IDMODIF').AsString;

                                                         qrySINCRO2.Close; qrySINCRO2.SQL.Clear;
                                                         qrySINCRO2.SQL.Add('update '+tablaActual+' ');
                                                         qrySINCRO2.SQL.Add('set IDMODIF=0 ');
                                                         qrySINCRO2.SQL.Add('WHERE USERMODIF='''+idsincro+''' AND IDMODIF = '+UltId);

                                                         try
                                                              qrySINCRO2.ExecSQL;
                                                         except
                                                              On e : Exception do begin
                                                                    seguir:=false;
                                                                    mensaje:='Error al actualizar el USERMODIF'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qrySINCRO2.SQL.Text;
                                                                    logControlHilo(mensaje);
                                                                    notificarActividad('ERROR',mensaje);
                                                                    Synchronize(InformarEstadoEstado);
                                                              end;
                                                         end;
                                                         logControlHilo('Registro Sincronizado');
                                                    end;
                                               end;

                                               if FileExists(RutaBlob) then begin
                                                    DeleteFile(PWideChar(RutaBlob));
                                                    logControlHilo('Eliminar adjunto');
                                               end;

                                               StreamPHP.Free;
                                               qrySINCRO.Next;


                                               //Avisar al guardian que no se pase de lanza
                                               try
                                                  qg := TSQLQuery.Create(nil);
                                                  if conexiones.obteneryconectar('JARMICH', baseg) then begin
                                                       qg.SQLConnection := baseg;
                                                       qg.close;
                                                       qg.sql.Clear;
                                                       qg.sql.Add('UPDATE OR INSERT INTO TCONFIGURACION (CONF_REGISTRO,CONF_VALOR,CONF_DESCRIPCION)');
                                                       qg.SQL.Add('VALUES (''ULTIMO_EGRESO'','''+formatdatetime('dd/mm/yyyy hh:nn:ss',Now)+''',''COMPROBACION DE EJECUCION'')');
                                                       try
                                                            qg.ExecSQL;
                                                       except
                                                            on e: exception do begin
                                                                 mensaje:='Error al guardar el registro para el guardian en el hilo de egresos: '+e.Message+' - '+qg.SQL.Text;
                                                                 logControlHilo(mensaje);
                                                                 Synchronize(InformarEstadoEstado);
                                                            end;
                                                       end;
                                                  end;
                                                  baseg.CloseDataSets;
                                                  baseg.Close;
                                                  qg.close;
                                                  FreeAndNil(baseg);
                                                  FreeAndNil(qg);
                                                  logControlHilo('Guardian Avisado');
                                               except
                                                  on e:exception do begin
                                                       mensaje:='Error al guardar el registro para el guardian en el hilo de egresos: '+e.Message+' - '+qg.SQL.Text;
                                                       logControlHilo(mensaje);
                                                       Synchronize(InformarEstadoEstado);
                                                  end;
                                               end;
                                          end;
                                     end
                                     else begin
                                          mensaje:='NO HAY REGISTRO '+tablaActual;
                                          Synchronize(InformarEstadoEstado);
                                     end;

                                end;
                                qj.Next;

                           end;

                           if seguir then begin
                                 mensaje:='�DATOS AL SERVIDOR FINALIZADO!';
                                 logControlHilo(mensaje);
                                 //notificarActividad('OK',mensaje);
                                 Synchronize(InformarEstadoEstado);
                                 logControlHilo('Termina subir datos');
                           end;
                           OutputDebugString('SINCROEGRESOS:::: 5');

                           qj.Close;
                           try
                                qj.Open;
                           except
                               on e:Exception do begin
                                    mensaje:='Ocurrio un error al recargar la lista de tablas para sincronizar';
                                    seguir:=False;
                                    logControlHilo(mensaje);
                                    Synchronize(InformarEstadoEstado);
                               end;
                           end;

                           mensaje:='COMIENZA DESCARGA DE DATOS';
                           logControlHilo(mensaje);
//                           notificarActividad('OK',mensaje);

                           lstDescarga:=Tstringlist.Create;
                           lstWherePHP:=Tstringlist.Create;
                           //seguir:=true;

                           //DESCARGA DE REGISTROS
                           while not qj.Eof and seguir do begin
                                tablaActual:=qj.FieldByName('CONF_VALOR').AsString;
                                mensaje:='DESCARGANDO TABLA '+tablaActual;
                                Synchronize(InformarEstadoEstado);

                                lstDescarga.clear;
                                lstWherePHP.Clear;

                                Max:=0;

                                cad:='';

                                {qrySINCRO.Close; qrySINCRO.SQL.Clear;
                                //qrySINCRO.SQL.Add('SELECT MAX(IDMODIF) FROM '+tablaActual+' WHERE USERMODIF<>'''+IdSincro+''' ');
                                qrySINCRO.SQL.Add('SELECT MAX(IDMODIF) FROM '+tablaActual);

                                try
                                     qrySINCRO.Open;
                                except
                                     On e : Exception do begin
                                          seguir:=False;
                                          mensaje:='Error al obtener el maximo IDMODIF'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qrySINCRO.SQL.Text;
                                          logControlHilo(mensaje);
                                          notificarActividad('OK',mensaje);
                                     end
                                end;
                                }
                                OutputDebugString('SINCROEGRESOS:::: 6');

                                if seguir then begin

                                     {
                                     if (qrySINCRO.Fields[0].Value <> Null) then begin
                                          Max:=qrySINCRO.Fields[0].Value;
                                     end;
                                     }

                                     if tablaActual='TEGRESO_TIPO' then CampoSitio:='EGT_SITIO' else
                                     if tablaActual='TEGRESO_TIPO_DETALLE' then CampoSitio:='ETD_SITIO' else
                                     if tablaActual='TEGRESO' then CampoSitio:='EGR_SITIO' else
                                     if tablaActual='TEGRESO_DETALLE' then CampoSitio:='EGD_SITIO' else
                                     if tablaActual='TEGRESO_REEMBOLSO' then CampoSitio:='ERE_SITIO';
                                     if tablaActual='TFINANZAS_RESUMEN' then CampoSitio:='FIRE_SITIO';

                                     //PHPSQL:='select * from '+tablaActual+' where '+campositio+'='''+IdSincro+''' and USERMODIF=''00000'' and  IDMODIF>'+InttoStr(Max)+' ORDER BY IDMODIF';
                                     PHPSQL:='select * from '+tablaActual+' where '+CampoSitio+' ='''+IdSincro+''' and USERMODIF=''00000'' and IDMODIF>0 ORDER BY IDMODIF';

                                     if PHPSQL <> '' then begin
                                          PHPSQL := StringReplace(PHPSQL,' ', '~', [rfReplaceAll]);//Reemplasamos espacios en blanco por ~ (Ctrl+Alt+Tecla de +*]) ya que el php falla al mandarle espacios en blanco por variable
                                          PHPResultado:=UpdateInsertPHP('Descarga',tablaActual,PHPSQL,'');

                                          if (Pos('error sqlphp',PHPResultado) > 0) or (Pos('Warning',PHPResultado) > 0)then begin
                                               seguir:=false;
                                               mensaje:='Error al descargar PHP '+#13+PHPResultado;
                                               logControlHilo(mensaje);
                                               notificarActividad('ERROR',mensaje);
                                          end;
                                          if (Pos('Warning',PHPResultado) > 0) then begin
                                               seguir:=false;
                                               mensaje:='Error al descargar PHP '+#13+PHPResultado;
                                               logControlHilo(mensaje);
                                               notificarActividad('ERROR',mensaje);
                                          end;
                                     end;
                                end;
                                OutputDebugString('SINCROEGRESOS:::: 7');

                                if (Pos('PHPResult',PHPResultado) > 0) and seguir then begin

                                     lstSitio:=TlistBox.Create(fmain.TabSheet9);
                                     lstFecha:=TlistBox.Create(fmain.TabSheet9);
                                     lstNum:=TlistBox.Create(fmain.TabSheet9);

                                     lstSitio.Parent:= fmain.TabSheet9;
                                     lstFecha.Parent:= fmain.TabSheet9;
                                     lstNum.Parent:= fmain.TabSheet9;

                                     lstSitio.Visible:=false;
                                     lstFecha.Visible:=false;
                                     lstNum.Visible:=false;

                                     repeat
                                          lstSitio.Items.Clear;
                                          lstFecha.items.Clear;
                                          lstNum.items.Create;


                                          ArmandoValor:='';
                                          WherePHP:='';
                                          Registro:='['+Copy(PHPResultado,Pos('{',PHPResultado)+1,(Pos('}',PHPResultado)-Pos('{',PHPResultado))-1)+',]';

                                          OutputDebugString('SINCROEGRESOS:::: 8');
                                          repeat
                                               if ArmandoValor<>'' then ArmandoValor:=ArmandoValor + ', ' else ArmandoValor:='values ( ';
                                               Dato:=Copy(Registro,Pos('"',Registro),(Pos(',',Registro)-Pos('"',Registro)));
                                               Campo:=AnsiLeftStr(Dato,Pos(':',Dato)-1);
                                               Valor:=AnsiRightStr(Dato,length(Dato)-Pos(':',Dato));
                                               Campo := StringReplace(Campo,'"', '', [rfReplaceAll]);
                                               Valor := StringReplace(Valor,'"', '', [rfReplaceAll]);

                                               if (tablaActual = 'TEGRESO') or (tablaActual = 'TFINANZAS_RESUMEN') then begin
                                                    if EsCampoLLave(tablaActual,Campo) then begin
                                                         if WherePHP<>'' then WherePHP:=WherePHP + '~and~' else WherePHP:='where~';
                                                            WherePHP := WherePHP + Campo+'~=~'''+Valor+'''';


                                                         if Campo = 'EGR_SITIO' then lstSitio.Items.Add(Valor);
                                                         if Campo = 'EGR_FECHA' then lstFecha.Items.Add(Valor);
                                                         if Campo = 'EGR_NUM' then lstNum.Items.Add(Valor);


                                                     end;
                                               end;

                                               //PRUEBA DE FORZAR EL CAMPO
                                               if Campo = 'EGR_ADJUNTO' then Valor:=':EGR_ADJUNTO'; //PARA QUE LO BORRE LA ÁRTE DE ABAJO

                                               //if Campo='USERMODIF' then Valor := StringReplace(Valor,IdSincro,'00000', [rfReplaceAll] );
                                               Valor := ArmarValoresPHP(tablaActual,Trim(Campo),Valor);
                                               ArmandoValor := ArmandoValor + Valor;
                                               Delete(Registro,Pos('"',Registro),(Pos(',',Registro)-Pos('"',Registro))+1);
                                          until Pos(':',Registro) = 0;

                                          ArmandoValor := StringReplace(ArmandoValor,'x1php', '[', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x2php', ']', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x3php', '{', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x4php', '}', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x5php', ',', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x6php', ':', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x7php', '"', [rfReplaceAll]);
                                          ArmandoValor := StringReplace(ArmandoValor,'x8php', '/', [rfReplaceAll]);

                                          if ArmandoValor <> '' then ArmandoValor := ArmandoValor + ') ';
                                          Delete(PHPResultado,Pos('{',PHPResultado),(Pos('}',PHPResultado)-Pos('{',PHPResultado))+2);
                                          lstDescarga.Add(ArmarEncabezado(tablaActual)+ArmandoValor+ArmarMatching(tablaActual));
                                          lstWherePHP.Add(WherePHP);
                                     until Pos('{',PHPResultado) = 0;



                                     OutputDebugString('SINCROEGRESOS:::: 9');

                                     for y := 0 to lstDescarga.Count-1 do begin

                                          Blob := TMemoryStream.Create;
                                          mensaje:='DESCARGANDO TABLA '+tablaActual+' REGISTRO '+FormatFloat('0',y+1)+' de '+IntToStr(lstDescarga.Count);
                                          Synchronize(InformarEstadoEstado);

                                          qrySINCRO.Close;qrySINCRO.SQL.Clear;
                                          qryEGRESOBIN.Close;qryEGRESOBIN.SQL.Clear;
                                          qrySINCRO.SQL.Add(lstDescarga[y]);

                                          if tablaActual = 'TEGRESO' then begin
                                               PHPSQL:='select~EGR_ADJUNTO~from~TEGRESO~'+lstWherePHP[y];
                                               DescargarBlobPHP('DescargarBLOB',tablaActual,PHPSQL,'','EGR_ADJUNTO',Blob);
                                               Blob.Position:=0;
                                               if Blob.size > 0 then begin
                                                  if fmain.buscarConfiguracion('EGRESO','Sincro.Tipo.PDF',true,'NO','Sincronizacion BDEGRESOBIN') = 'SI' then begin
                                                       qryEGRESOBIN.Close;
                                                       qryEGRESOBIN.SQL.Clear;
                                                       qryEGRESOBIN.SQL.Add('update or insert into TEGRESO '+
                                                                         '(EGR_SITIO,EGR_FECHA,EGR_NUM,EGR_ARCHIVO,EGR_ADJUNTO,USERMODIF,IDMODIF) '+
                                                                         ' values ('''+lstSitio.Items.Strings[y]+''','''+lstFecha.Items.Strings[y]+''','''+lstNum.Items.Strings[y]+''','''+lstSitio.Items.Strings[y]+lstFecha.Items.Strings[y]+'_'+lstNum.Items.Strings[y]+'.pdf'+''',:EGR_ADJUNTO,''00000'',0) '+
                                                                         'matching (EGR_SITIO,EGR_FECHA,EGR_NUM)');
                                                       qryEGRESOBIN.ParamByName('EGR_ADJUNTO').LoadFromStream(Blob, ftBlob);
                                                       //qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,':EGR_ADJUNTO,', '', [rfReplaceAll]);
                                                       //qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,'EGR_ADJUNTO,', '', [rfReplaceAll]);

                                                       qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,''':EGR_ADJUNTO'',','', [rfReplaceAll]); // REVISAR COMA PARA ETAPAS POSTERIORES
                                                       qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,'EGR_ADJUNTO,', '', [rfReplaceAll]);

                                                  end
                                                  else
                                                       qrySINCRO.ParamByName('EGR_ADJUNTO').LoadFromStream(Blob, ftBlob);

                                               end
                                               else begin
                                                 if fmain.buscarConfiguracion('EGRESO','Sincro.Tipo.PDF',true,'NO','Sincronizacion BDEGRESOBIN') = 'NO' then
                                                 begin
                                                       qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,':EGR_ADJUNTO', 'NULL', [rfReplaceAll]);
                                                 end else
                                                  begin
                                                       qryEGRESOBIN.Close;
                                                       qryEGRESOBIN.SQL.Clear;
                                                       qryEGRESOBIN.SQL.Add('update or insert into TEGRESO '+
                                                                       '(EGR_SITIO,EGR_FECHA,EGR_NUM,EGR_ARCHIVO,EGR_ADJUNTO,USERMODIF,IDMODIF) '+
                                                                       ' values ('''+lstSitio.Items.Strings[y]+''','''+lstFecha.Items.Strings[y]+''','''+lstNum.Items.Strings[y]+''','''+lstSitio.Items.Strings[y]+lstFecha.Items.Strings[y]+'_'+lstNum.Items.Strings[y]+'.pdf'+''',NULL,''00000'',0) '+
                                                                       'matching (EGR_SITIO,EGR_FECHA,EGR_NUM)');
                                                     //qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,''':EGR_ADJUNTO'',','', [rfReplaceAll]); // REVISAR COMA PARA ETAPAS POSTERIORES
                                                     //qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,'EGR_ADJUNTO,', '', [rfReplaceAll]);

                                                     qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,''':EGR_ADJUNTO'',','', [rfReplaceAll]); // REVISAR COMA PARA ETAPAS POSTERIORES
                                                     qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,'EGR_ADJUNTO,', '', [rfReplaceAll]);



                                                  end;

                                               end;
                                          end;

                                          if tablaActual = 'TFINANZAS_RESUMEN' then begin
                                               PHPSQL:='select~FIRE_ADJUNTO~from~TFINANZAS_RESUMEN~'+lstWherePHP[y];
                                               //Blob.LoadFromStream(DescargarBlobPHP('DescargarBLOB',tablaActual,PHPSQL,'','FIRE_ADJUNTO'));
                                               DescargarBlobPHP('DescargarBLOB',tablaActual,PHPSQL,'','FIRE_ADJUNTO',Blob);
                                               Blob.Position:=0;
                                               if Blob.size > 0 then begin
                                                    qrySINCRO.ParamByName('FIRE_ADJUNTO').LoadFromStream(Blob, ftBlob);
                                               end
                                               else begin
                                                    qrySINCRO.SQL.Text := StringReplace(qrySINCRO.SQL.Text,':FIRE_ADJUNTO', 'NULL', [rfReplaceAll]);
                                               end;
                                          end;


                                          try
                                               qrySINCRO.ExecSQL;
                                          except
                                               On e : Exception do begin
                                                      mensaje:='Error al actualizar el registro descargado '+#13+'Mensaje del sistema: '+e.message+' Sentencia SQL: '+qrySINCRO.SQL.Text;
                                                      logControlHilo(mensaje);
                                                      notificarActividad('ERROR',mensaje);
                                               end
                                          end;
                                          if qryEGRESOBIN.SQL.Text <> '' then
                                          begin
                                                //Bloqueo temporal por registros fantasmas de egresobin 10/06/2025
                                                {
                                                try
                                                   qryEGRESOBIN.ExecSQL;
                                                except
                                                     On e : Exception do begin
                                                            mensaje:='(qryEGRESOBIN) Error en la Consulta'+
                                                             'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+#13+
                                                             'Sentencia SQL ______________________________'+#13+qryEGRESOBIN.SQL.Text;
                                                            logControlHilo(mensaje);
                                                     end
                                                end;
                                                }
                                          end;

                                          Blob.Free;


                                          //Avisar al guardian que no se pase de lanza
                                               try
                                                  qg := TSQLQuery.Create(nil);
                                                  if conexiones.obteneryconectar('JARMICH', baseg) then begin
                                                       qg.SQLConnection := baseg;
                                                       qg.close;
                                                       qg.sql.Clear;
                                                       qg.sql.Add('UPDATE OR INSERT INTO TCONFIGURACION (CONF_REGISTRO,CONF_VALOR,CONF_DESCRIPCION)');
                                                       qg.SQL.Add('VALUES (''ULTIMO_EGRESO'','''+formatdatetime('dd/mm/yyyy hh:nn:ss',Now)+''',''COMPROBACION DE EJECUCION'')');
                                                       try
                                                            qg.ExecSQL;
                                                       except
                                                            on e: exception do begin
                                                                 mensaje:='Error al guardar el registro para el guardian en el hilo de egresos: '+e.Message+' - '+qg.SQL.Text;
                                                                 logControlHilo(mensaje);
                                                                 Synchronize(InformarEstadoEstado);
                                                            end;
                                                       end;
                                                  end;
                                                  baseg.CloseDataSets;
                                                  baseg.Close;
                                                  qg.close;
                                                  FreeAndNil(baseg);
                                                  FreeAndNil(qg);
                                               except
                                                  on e:exception do begin
                                                       mensaje:='Error al guardar el registro para el guardian en el hilo de egresos: '+e.Message+' - '+qg.SQL.Text;
                                                       logControlHilo(mensaje);
                                                       Synchronize(InformarEstadoEstado);
                                                  end;
                                               end;



                                          {
                                          qrySINCRO2.Close; qrySINCRO2.SQL.Clear;
                                          qrySINCRO2.SQL.Add('update TCONSECUTIVO ');
                                          qrySINCRO2.SQL.Add('set CONS_VALOR='''+FormatFloat('0',Max+y+1)+''' ');
                                          qrySINCRO2.SQL.Add('WHERE CONS_SITIO=''EGRESO'' AND CONS_NOMBRE = '''+tablaActual+'''');
                                          try
                                               qrySINCRO2.ExecSQL;
                                          except
                                               On e : Exception do begin
                                                    seguir:=false;
                                                    mensaje:='Error al actualizar el consecutivo local '+#13+e.Message+' Sentencia SQL: '+qrySINCRO2.SQL.Text;
                                                    logControlHilo(mensaje);
                                                    notificarActividad('ERROR',mensaje);
                                               end;
                                          end;
                                          }
                                     end;
                                     OutputDebugString('SINCROEGRESOS:::: 10');

                                     //NUEVO 08/09/2021
                                     qrySINCRO.Close;
                                     qrySINCRO.SQL.Clear;
                                     qrySINCRO.SQL.Add('SELECT coalesce(MAX(IDMODIF),0) FROM '+tablaActual+' where USERMODIF=''00000''');

                                     try
                                          qrySINCRO.Open;
                                     except
                                          On e : Exception do begin
                                               mensaje:='Ourrio un error al obtener el Maximo IDMODIF local'+#13+#13+
                                               'Mensaje del sistema:'+e.Message+#13+#13+
                                               'Sentencia SQL: '+qrySINCRO.SQL.Text;
                                               seguir:=False;
                                               logControlHilo(mensaje);
                                               Synchronize(InformarEstadoEstado);
                                          end
                                     end;

                                     if seguir and qrySINCRO.Fields[0].Value > 0 then begin
                                         Max:=qrySINCRO.Fields[0].Value;
                                         ////MARCAMOS EN EL SERVIDOR EL REGISTRO QUE DESCARGAMMOS
                                         PHPSQL:='update '+tablaActual+' set IDMODIF=0 where '+CampoSitio+' ='''+IdSincro+''' and USERMODIF=''00000'' and IDMODIF<='''+FormatFloat('0',Max)+''' ';
                                         PHPSQL := StringReplace(PHPSQL,' ', '~', [rfReplaceAll]);//Reemplasamos espacios en blanco por ~ (Ctrl+Alt+Tecla de +*]) ya que el php falla al mandarle espacios en blanco por variable
                                         PHPResultado:=UpdateInsertPHP('Subida',tablaActual,PHPSQL,'');
                                         if (Pos('error sqlphp',PHPResultado) > 0) or (Pos('Warning',PHPResultado) > 0) then begin

                                              mensaje:='Ocurrio un error al llamar al PHP'+#13+phpResultado;
                                              seguir:=False;
                                              logControlHilo(mensaje);
                                              Synchronize(InformarEstadoEstado);
                                         end;

                                         if seguir then begin
                                              qrySINCRO.Close;
                                              qrySINCRO.SQL.Clear;
                                              qrySINCRO.SQL.Add('update '+tablaActual+' set IDMODIF=0 where '+CampoSitio+' ='''+IdSincro+''' and USERMODIF=''00000'' and IDMODIF<='''+FormatFloat('0',Max)+''' ');

                                              try
                                                   qrySINCRO.ExecSQL;
                                              except
                                                   On e : Exception do begin
                                                        mensaje:='Error en la Consulta al actualizar el idmodif local'+
                                                        'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+
                                                        'Sentencia SQL ______________________________'+#13+qrySINCRO.SQL.Text;

                                                        seguir:=False;
                                                        logControlHilo(mensaje);
                                                        Synchronize(InformarEstadoEstado);
                                                   end
                                              end;
                                         end;

                                     end;
                                     OutputDebugString('SINCROEGRESOS:::: 11');

                                     freeAndNil(lstSitio);
                                     freeAndNil(lstFecha);
                                     freeAndNil(lstNum);

                                end;

                                qj.Next;

                           end;

                           FreeAndNil(lstDescarga);
                           FreeAndNil(lstWherePHP);

                           if seguir  then begin
                                mensaje:='�DESCARGA FINALIZADA!'+#13+'Sincronizaci�n Finalizada!';
                                Synchronize(informarestadoestado);
                                //notificarActividad('OK',mensaje);
                           end;
                      end;
                 end;
           except
                on e:EXception do begin
 //                    showmessage(e.Message+' 8');
                     seguir:=false;
                     error:='Error en la ejecucion del hilo de consultas sincronizacion de egresos: '+e.Message;
                     logControlHilo(mensaje);
                end;
           end;
           logControlHilo('Termina Parte 1');

           {
           if seguir then
                notificarActividad('OK','TERMINA SINCRONIZACION EGRESOS');
                }
           mensaje:='Siguiente Paso';
           Synchronize(informarestadoestado);


           //*************************    Validacion de registros de binarios
           seguir:=True;

           qrySINCRO.Close;
           qrySINCRO.SQL.Clear;
           qrySINCRO.SQL.Add('SELECT COUNT(*)CONTEO FROM TEGRESO');

           try
               qrySINCRO.Open;
           except
               on e:exception do begin
                    mensaje:='Error al consultar el numero de reguistros de la tabla TEGRESO'+
                                                        'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+
                                                        'Sentencia SQL ______________________________'+#13+qrySINCRO.SQL.Text;
                    Synchronize(informarestadoestado);
                    seguir:=false;
               end;
           end;

           if seguir then begin
                   qryEGRESOBIN.Close;
                   qryEGRESOBIN.SQL.Clear;
                   qryEGRESOBIN.SQL.Add('SELECT COUNT(*)CONTEO FROM TEGRESO');
                   try
                       qryEGRESOBIN.Open;
                   except
                       on e:exception do begin
                            mensaje:='Error al consultar el numero de reguistros de la tabla TEGRESO BINARIOS'+
                                                                'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+
                                                                'Sentencia SQL ______________________________'+#13+qrySINCRO.SQL.Text;
                            Synchronize(informarestadoestado);
                            seguir:=false;
                       end;
                   end;
           end;

           if seguir then begin
                   qj.Close;
                   qj.SQL.Clear;
                   qj.SQL.Add('UPDATE OR INSERT INTO TJM_EGRESO_COMPARATIVO (EGCP_FECHA,EGCP_SITIO,EGCP_REGISTROS_EGR,EGCP_REGISTROS_EGRB)');
                   qj.SQL.Add('values (current_date,'''+noti_sitio+''','''+qrySINCRO.FieldByName('CONTEO').asString+''','''+qryEGRESOBIN.FieldByName('CONTEO').asString+''')');
                   qj.SQL.add('MATCHING(EGCP_FECHA,EGCP_SITIO)');
                   try
                       qj.ExecSQL;
                   except
                       on e:exception do begin
                            mensaje:='Error al guardar en la tabla de comparativo de egresos'+
                                                                'Mensaje del Manejador de Base de Datos _______'+#13+e.Message+
                                                                'Sentencia SQL ______________________________'+#13+qrySINCRO.SQL.Text;
                            Synchronize(informarestadoestado);
                            seguir:=false;
                       end;
                   end;
           end;

           if seguir then begin
                   qj.Close;
                   qj.SQL.Clear;
                   qj.SQL.Add('select * from TJM_EGRESO_COMPARATIVO where EGCP_SINCRO=''NO''');

                   try
                       qj.Open;
                   except
                       on e:Exception do begin
                            mensaje:='Ocurrio un error al obtener la lista de tablas por sincronizar'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                            logControlHilo(mensaje);
                            notificarActividad('ERROR',mensaje);
                            Synchronize(InformarEstadoEstado);
                            seguir:=false;
                       end;
                   end;
           end;

           while seguir and not qj.Eof do begin
               JsonArticulos:=TJSONArray.Create;

               comparativo:=Default(TregComparativo);

               with comparativo do begin
                    EGCP_FECHA:=formatdatetime('yyyy-mm-dd',qj.fieldbyname('EGCP_FECHA').asDateTime);
                    EGCP_SITIO:=qj.fieldbyname('EGCP_SITIO').asString;
                    EGCP_REGISTROS_EGR:=qj.fieldbyname('EGCP_REGISTROS_EGR').asString;
                    EGCP_REGISTROS_EGRB:=qj.fieldbyname('EGCP_REGISTROS_EGRB').asString;

                    JsonElement:=TJSONObject.Create;

                    with jsonElement do begin
                         addpair('EGCP_FECHA',EGCP_FECHA);
                         addpair('EGCP_SITIO',EGCP_SITIO);
                         addpair('EGCP_REGISTROS_EGR',EGCP_REGISTROS_EGR);
                         addpair('EGCP_REGISTROS_EGRB',EGCP_REGISTROS_EGRB);
                    end;
                    JsonArticulos.AddElement(JsonElement);
               end;
               qj.Next;
           end;

           if seguir then
               sincronizarComparativo(JsonArticulos.ToString);

           //********************************************


           FreeAndNil(listacp);

           database.Close;
           database.CloseDataSets;

           qrySINCRO.Close;
           qrySINCRO2.Close;
           qj.Close;

           FreeAndNil(qj);
           FreeAndNil(qrySincro);
           FreeAndNil(qrysincro2);

           FreeAndNil(qryEgresoBin);


           seguir:=True;
           OutputDebugString('SINCROEGRESOS:::: 12');

           logControlHilo('Sincronizacion de Arqueo');

           //SINCRONIZAR ARQUEO
           if seguir then begin
                 mensaje:='Sincroniza arqueo';
                 Synchronize(informarestadoestado);

                 try
                       mensaje:='Inicia proceso de sincronizacion de Arqueos';
                       //notificarActividad('OK','Inicia proceso de sincronizacion de ARQUEOS');
                       Synchronize(informarestadoestado);

                       continuar:=True;
                       terminarEjecucion:=false;
                       error:='';

                       logControlHilo('Inicia conexion de arqueo');
                       if conexiones.validar('DEFAULT','DEFAULT') then begin
                            while continuar do begin
                                 if conexiones.obteneryconectar('SISTEMA',database) then begin

                                      qj:=TSQLQuery.Create(nil);
                                      qj.SQLConnection:=database;

                                      qj2:=TSQLQuery.Create(nil);
                                      qj2.SQLConnection:=database;

                                      continuar:=False;

                                 end
                                 else begin
                                      continuar:=true;
                                      error:='Error al conectar a la base SISTENA, esperando 30 segundos: '+conexiones.error;
                                      notificarActividad('ERROR',error);
                                      Synchronize(informarestadoestado);
                                      Sleep(30000);
                                 end;
                            end;

                            continuar:=true;
                       end;
                       logControlHilo('Terminal conexion de arqueo');



                       //Cuadre de fondos
                       if continuar then begin
                            mensaje:='INICIANDO CUADRE DE FONDOS';
                            Synchronize(informarestadoestado);

                            cuadrarFondos:=true;

                            qj.Close;
                            qj.SQL.Clear;

                            qj.Close;
                            qj.SQL.Clear;
                            qj.SQL.Add('SELECT CONF_VALOR FROM TCONFIGURACION WHERE CONF_MASTER='''+noti_sitio+''' AND CONF_REGISTRO=''MOVIENDO_FONDOS''');

                            try
                              qj.open;

                              cuadrarFondos:=qj.IsEmpty or (qj.FieldByName('CONF_VALOR').AsString='NO');                                                               
                            except
                                 on e:exception do begin
                                      mensaje:='Ocurrio un error al consultar la bandera de mover fondos'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                                      logControlHilo(mensaje);
                                      Synchronize(InformarEstadoEstado);
                                      seguir:=false;
                                 end;
                            end;

                            if cuadrarFondos then begin
                                 qj.Close;
                                 qj.SQL.Clear;

                                 caja1:=0;
                                 caja1deposito:=0;


                                 qj.Close; qj.SQL.Clear;
                                 qj.SQL.Add('/* CUADRE DE FONDOS */');
                                 qj.SQL.Add('select ''Caja.1'' FONDO, round(sum(monto),2) MONTO_CALCULADO, (select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Caja.1'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select ''Caja.1'' a, COALESCE(SUM(VENP_MONTO),0) monto from tventapagos LEFT OUTER JOIN TVENTAS on');
                                 qj.SQL.Add('VENP_SITIO = VENT_SITIO AND');
                                 qj.SQL.Add('VENP_BODEGA = VENT_BODEGA AND');
                                 qj.SQL.Add('VENP_NVENTA = VENT_NVENTA AND');
                                 qj.SQL.Add('VENP_TMOV = VENT_TMOV');
                                 qj.SQL.Add('where venp_tmov LIKE (''C1%'') AND');
                                 qj.SQL.Add('VENT_fecha>=(select conf_valor from tconfiguracion');
                                 qj.SQL.Add('where conf_master = ''C'' and conf_registro=''Fecha.Inicializador'') and');
                                 qj.SQL.Add('venp_tpago=''EFECTIVO'' and');
                                 qj.SQL.Add('VENT_CANCEL=''N''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(-egr_monto) monto from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''2'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Caja.1.Deposito'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Caja.1.Deposito'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select ''Caja.1'' a, COALESCE(SUM(VENP_MONTO),0) monto from tventapagos LEFT OUTER JOIN TVENTAS on');
                                 qj.SQL.Add('VENP_SITIO = VENT_SITIO AND');
                                 qj.SQL.Add('VENP_BODEGA = VENT_BODEGA AND');
                                 qj.SQL.Add('VENP_NVENTA = VENT_NVENTA AND');
                                 qj.SQL.Add('VENP_TMOV = VENT_TMOV');
                                 qj.SQL.Add('where venp_tmov LIKE (''C1%'') AND');
                                 qj.SQL.Add('VENT_fecha>=(select conf_valor from tconfiguracion');
                                 qj.SQL.Add('where conf_master = ''C'' and conf_registro=''Fecha.Inicializador'') and');
                                 qj.SQL.Add('venp_tpago=''EFECTIVO'' and');
                                 qj.SQL.Add('VENT_CANCEL=''N''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(-egr_monto) monto from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''2'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Caja.1.hoy'' a, -COALESCE(SUM(VENP_MONTO),0) monto from tventapagos LEFT OUTER JOIN TVENTAS on');
                                 qj.SQL.Add('VENP_SITIO = VENT_SITIO AND');
                                 qj.SQL.Add('VENP_BODEGA = VENT_BODEGA AND');
                                 qj.SQL.Add('VENP_NVENTA = VENT_NVENTA AND');
                                 qj.SQL.Add('VENP_TMOV = VENT_TMOV');
                                 qj.SQL.Add('where venp_tmov LIKE (''C1%'') AND');
                                 qj.SQL.Add('VENT_fecha>=CAST(''TODAY'' AS TIMESTAMP) and');
                                 qj.SQL.Add('venp_tpago=''EFECTIVO'' and');
                                 qj.SQL.Add('VENT_CANCEL=''N''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Caja.2'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Caja.2'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select ''Caja.2'' a, COALESCE(SUM(VENP_MONTO),0) monto from tventapagos LEFT OUTER JOIN TVENTAS on');
                                 qj.SQL.Add('VENP_SITIO = VENT_SITIO AND');
                                 qj.SQL.Add('VENP_BODEGA = VENT_BODEGA AND');
                                 qj.SQL.Add('VENP_NVENTA = VENT_NVENTA AND');
                                 qj.SQL.Add('VENP_TMOV = VENT_TMOV');
                                 qj.SQL.Add('where venp_tmov LIKE (''C2%'') AND');
                                 qj.SQL.Add('VENT_fecha>=(select conf_valor from tconfiguracion');
                                 qj.SQL.Add('where conf_master = ''C'' and conf_registro=''Fecha.Inicializador'') and');
                                 qj.SQL.Add('venp_tpago=''EFECTIVO'' and');
                                 qj.SQL.Add('VENT_CANCEL=''N''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(-egr_monto) monto from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''1'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUCION DE MORRALLA*/');
                                 qj.SQL.Add('where egr_tipocaja=''3'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUAICON DE FONDO CAJA*/');
                                 qj.SQL.Add('where egr_tipocaja=''4'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUCION DE CAJA CHICA*/');
                                 qj.SQL.Add('where egr_tipocaja=''0'' and egr_idtipo=''3'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Caja.2.Deposito'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Caja.2.Deposito'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select ''Caja.2'' a, COALESCE(SUM(VENP_MONTO),0) monto from tventapagos LEFT OUTER JOIN TVENTAS on');
                                 qj.SQL.Add('VENP_SITIO = VENT_SITIO AND');
                                 qj.SQL.Add('VENP_BODEGA = VENT_BODEGA AND');
                                 qj.SQL.Add('VENP_NVENTA = VENT_NVENTA AND');
                                 qj.SQL.Add('VENP_TMOV = VENT_TMOV');
                                 qj.SQL.Add('where venp_tmov LIKE (''C2%'') AND');
                                 qj.SQL.Add('VENT_fecha>=(select conf_valor from tconfiguracion');
                                 qj.SQL.Add('where conf_master = ''C'' and conf_registro=''Fecha.Inicializador'') and');
                                 qj.SQL.Add('venp_tpago=''EFECTIVO'' and');
                                 qj.SQL.Add('VENT_CANCEL=''N''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(-egr_monto) monto from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''1'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUCION DE MORRALLA*/');
                                 qj.SQL.Add('where egr_tipocaja=''3'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUAICON DE FONDO CAJA*/');
                                 qj.SQL.Add('where egr_tipocaja=''4'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''gastos'' a, sum(egr_monto) monto from tegreso /*DEVOLUCION DE CAJA CHICA*/');
                                 qj.SQL.Add('where egr_tipocaja=''0'' and egr_idtipo=''3'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Caja.Chica'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Caja.Chica'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, -egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''0'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''1'' and egr_idtipo=''0'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Morralla'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Morralla'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, -egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''3'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''1'' and egr_idtipo=''1'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select ''Fondo.Caja'' FONDO, round(sum(monto),2) MONTO_CALCULADO,(select conf_valor from tconfiguracion where conf_master = ''FONDO'' and conf_registro=''Fondo.Caja'') MONTO_ACTUAL from (');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, -egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''4'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add('union');
                                 qj.SQL.Add('select egr_fecha, egr_num, egr_idtipo, egr_concepto, egr_detalle, egr_monto monto, egr_estado, egr_eliminado');
                                 qj.SQL.Add('from tegreso');
                                 qj.SQL.Add('where egr_tipocaja=''1'' and egr_idtipo=''2'' and egr_estado=''A'' and egr_eliminado=''NO''');
                                 qj.SQL.Add(')');

                                  try
                                     qj.Open;
                                     //logControlHilo(qj.SQL.Text);

                                  except
                                        On e : Exception do begin
                                             mensaje:='Ocurrio un error al consultar el cuadre de fondos'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                                             logControlHilo(mensaje);
                                             Synchronize(InformarEstadoEstado);
                                             seguir:=false;
                                        end;
                                  end;

                                  caja1:=0;
                                  caja1Deposito:=0;

                                  if not qj.IsEmpty then begin
                                       try
                                            while not qj.Eof do begin

                                                 if qj.FieldByName('FONDO').AsString='Caja.1' then
                                                      caja1:=qj.FieldByName('MONTO_ACTUAL').AsFloat;

                                                 if qj.FieldByName('FONDO').AsString='Caja.1.Deposito' then
                                                      caja1Deposito:=qj.FieldByName('MONTO_ACTUAL').AsFloat;

                                                 continuarAlerta:=true;
                                                 if formatfloat('0.00', qj.FieldByName('MONTO_CALCULADO').AsFloat) <>formatfloat('0.00', qj.FieldByName('MONTO_ACTUAL').AsFloat) then begin


                                                      {
                                                      if qj.FieldByName('FONDO').AsString='Caja.1.Deposito' then begin
                                                           if caja1<>Caja1Deposito then
                                                                continuarAlerta:=false;
                                                      end;
                                                      }


                                                      if continuarAlerta  then begin

                                                            if fmain.conteoDescuadre>=0 then begin
                                                                     fmain.conteoDescuadre:=0;
                                                                     crearAlerta('28','Descuadre del fondo: '+qj.FieldByName('FONDO').AsString+', Calculado: '+qj.FieldByName('MONTO_CALCULADO').AsString+', Monto Actual: '+qj.FieldByName('MONTO_ACTUAL').AsString);
                                                                     FIM_CrearNotificacion('APPNOTI',
                                                                           'Descuadre del fondo: '+qj.FieldByName('FONDO').AsString+', Calculado: '+formatfloat(',0.00',qj.FieldByName('MONTO_CALCULADO').AsFloat)+', Monto Actual: '+formatfloat(',0.00',qj.FieldByName('MONTO_ACTUAL').AsFloat),
                                                                           'Descuadre de Fondo',
                                                                           'I',
                                                                           'N30.005.02',
                                                                           nil);

                                                                     qauxiliar:=Tsqlquery.Create(nil);
                                                                     qauxiliar.SQLConnection:=qj.SQLConnection;

                                                                     qauxiliar.Close;
                                                                     qauxiliar.SQL.Clear;
                                                                     qauxiliar.SQL.Add('UPDATE TCONFIGURACION SET CONF_VALOR='''+qj.FieldByName('MONTO_CALCULADO').AsString+''' WHERE CONF_MASTER=''FONDO'' AND CONF_REGISTRO='''+qj.FieldByName('FONDO').AsString+''' ');
                                                                     qauxiliar.ExecSQL;

                                                                     mensaje:='Cuadrando';
                                                                     Synchronize(informarestadoestado);

                                                                     freeandnil(qauxiliar);
                                                            end
                                                            else begin
                                                                 inc(fmain.conteoDescuadre);
                                                                 mensaje:='Descuadre detectado, conteo de espera actual '+inttostr(fmain.conteoDescuadre)+' de 4';
                                                                 Synchronize(informarestadoestado);
                                                            end;
                                                      end;
                                                 end;

                                                 qj.Next;
                                            end;
                                      except
                                             On e : Exception do begin
                                                  mensaje:='Ocurrio un error al insertar una notificacion local: '+e.Message;
                                                  logControlHilo(mensaje);
                                                  Synchronize(InformarEstadoEstado);
                                                  seguir:=false;
                                             end;
                                      end;

                                  end;
                            end
                            else begin
                                 mensaje:='Cuadre de fondos deshabilitado por bandera de cierre de tienda';
                                 Synchronize(informarestadoestado);
                            end;


                            mensaje:='TERMINA CUADRE DE FONDOS';
                            Synchronize(informarestadoestado);
                       end;
                       //***************************************************

                       if continuar then begin
                            qj.Close;
                            qj.SQL.Clear;
                            qj.SQL.Add('select * from tarqueo where arq_estado=''C'' and arq_sinc=''N''');
                            try
                                 qj.Open;
                            except
                                 on e:Exception do begin
                                      mensaje:='Ocurrio un error al obtener la lista de tablas por sincronizar'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                                      logControlHilo(mensaje);
                                      notificarActividad('ERROR',mensaje);
                                      Synchronize(InformarEstadoEstado);
                                      seguir:=false;
                                 end;
                            end;


                            while not qj.Eof do begin

                                  JsonArticulos:=TJSONArray.Create;

                                  with arqueo do begin
                                       ARQ_SITIO:=qj.fieldbyname('ARQ_SITIO').asString;
                                       ARQ_NUM:=qj.fieldbyname('ARQ_NUM').asinteger;
                                       ARQ_FECHA:=qj.fieldbyname('ARQ_FECHA').asDateTime;
                                       ARQ_ESTADO:=qj.fieldbyname('ARQ_ESTADO').asString;
                                       ARQ_UNIFICAR_MORRALLA:=qj.fieldbyname('ARQ_UNIFICAR_MORRALLA').asString;
                                       ARQ_CAJA1_FONDO:=qj.fieldbyname('ARQ_CAJA1_FONDO').asFloat;
                                       ARQ_CAJA1_CAPTURADO:=qj.fieldbyname('ARQ_CAJA1_CAPTURADO').asFloat;
                                       ARQ_CAJA2_FONDO:=qj.fieldbyname('ARQ_CAJA2_FONDO').asFloat;
                                       ARQ_CAJA2_CAPTURADO:=qj.fieldbyname('ARQ_CAJA2_CAPTURADO').asFloat;
                                       ARQ_CHICA_FONDO:=qj.fieldbyname('ARQ_CHICA_FONDO').asFloat;
                                       ARQ_CHICA_CAPTURADO:=qj.fieldbyname('ARQ_CHICA_CAPTURADO').asFloat;
                                       ARQ_MORRALLA_FONDO:=qj.fieldbyname('ARQ_MORRALLA_FONDO').asFloat;
                                       ARQ_MORRALLA_CAPTURADO:=qj.fieldbyname('ARQ_MORRALLA_CAPTURADO').asFloat;
                                       ARQ_FONDOCAJA_FONDO:=qj.fieldbyname('ARQ_FONDOCAJA_FONDO').asFloat;
                                       ARQ_FONDOCAJA_CAPTURADO:=qj.fieldbyname('ARQ_FONDOCAJA_CAPTURADO').asFloat;
                                       ARQ_USUCREA:=qj.fieldbyname('ARQ_USUCREA').asString;
                                       ARQ_FECHACREA:=qj.fieldbyname('ARQ_FECHACREA').asDateTime;
                                       ARQ_VENTAEFECTIVO:=qj.fieldbyname('ARQ_VENTAEFECTIVO').asFloat;
                                       ARQ_PERIODO:=qj.fieldbyname('ARQ_PERIODO').asDatetime;
                                       ARQ_DEPOSITOSC2:=qj.fieldbyname('ARQ_DEPOSITOSC2').asFloat;
                                       ARQ_NOMBREARQUEO:=qj.fieldbyname('ARQ_NOMBREARQUEO').asString;
                                       ARQ_CHICA_SINREEMBOLSO:=qj.fieldbyname('ARQ_CHICA_SINREEMBOLSO').AsString;
                                       ARQ_CAJA1_HOY:=qj.fieldbyname('ARQ_CAJA1_HOY').AsString;                                       ;
                                       ARQ_CAJA1_PENDIENTE:=qj.fieldbyname('ARQ_CAJA1_PENDIENTE').asString;
                                       ARQ_CAJA2_PENDIENTE:=qj.fieldbyname('ARQ_CAJA2_PENDIENTE').asString;
                                       ARQ_CHICA_PENDIENTE:=qj.fieldbyname('ARQ_CHICA_PENDIENTE').asString;
                                       ARQ_MORRALLA_PENDIENTE:=qj.fieldbyname('ARQ_MORRALLA_PENDIENTE').asString;
                                       ARQ_FONDOCAJA_PENDIENTE:=qj.fieldbyname('ARQ_FONDOCAJA_PENDIENTE').asString;
                                       ARQ_CHICA_TOPE:=qj.fieldbyname('ARQ_CHICA_TOPE').asFloat;
                                       ARQ_MORRALLA_TOPE:=qj.fieldbyname('ARQ_MORRALLA_TOPE').asFloat;
                                       ARQ_FONDOCAJA_TOPE:=qj.fieldbyname('ARQ_FONDOCAJA_TOPE').asFloat;
                                       ARQ_TOTALFONDOS:=qj.fieldbyname('ARQ_TOTALFONDOS').asString;


                                       JsonElement:=TJSONObject.Create;
                                       with jsonElement do begin
                                             addpair('ARQ_SITIO',ARQ_SITIO);
                                             addpair('ARQ_NUM',inttostr(ARQ_NUM));
                                             addpair('ARQ_FECHA',formatDateTime('yyyy-mm-dd',ARQ_FECHA));
                                             addpair('ARQ_ESTADO',ARQ_ESTADO);
                                             addpair('ARQ_UNIFICAR_MORRALLA',ARQ_UNIFICAR_MORRALLA);
                                             addpair('ARQ_CAJA1_FONDO',formatFloat('0.00',ARQ_CAJA1_FONDO));
                                             addpair('ARQ_CAJA1_CAPTURADO',formatFloat('0.00',ARQ_CAJA1_CAPTURADO));
                                             addpair('ARQ_CAJA2_FONDO',formatFloat('0.00',ARQ_CAJA2_FONDO));
                                             addpair('ARQ_CAJA2_CAPTURADO',formatFloat('0.00',ARQ_CAJA2_CAPTURADO));
                                             addpair('ARQ_CHICA_FONDO',formatFloat('0.00',ARQ_CHICA_FONDO));
                                             addpair('ARQ_CHICA_CAPTURADO',formatFloat('0.00',ARQ_CHICA_CAPTURADO));
                                             addpair('ARQ_MORRALLA_FONDO',formatFloat('0.00',ARQ_MORRALLA_FONDO));
                                             addpair('ARQ_MORRALLA_CAPTURADO',formatFloat('0.00',ARQ_MORRALLA_CAPTURADO));
                                             addpair('ARQ_FONDOCAJA_FONDO',formatFloat('0.00',ARQ_FONDOCAJA_FONDO));
                                             addpair('ARQ_FONDOCAJA_CAPTURADO',formatFloat('0.00',ARQ_FONDOCAJA_CAPTURADO));
                                             addpair('ARQ_USUCREA',ARQ_USUCREA);
                                             addpair('ARQ_FECHACREA',formatDateTime('yyyy-mm-dd hh:nn:ss',ARQ_FECHACREA));
                                             addpair('ARQ_VENTAEFECTIVO',formatFloat('0.00',ARQ_VENTAEFECTIVO));
                                             addpair('ARQ_PERIODO',formatDateTime('yyyy-mm-dd',ARQ_PERIODO));
                                             addpair('ARQ_DEPOSITOSC2',formatFloat('0.00',ARQ_DEPOSITOSC2));
                                             addpair('ARQ_NOMBREARQUEO',ARQ_NOMBREARQUEO);
                                             addpair('ARQ_CHICA_SINREEMBOLSO',ARQ_CHICA_SINREEMBOLSO);
                                             addpair('ARQ_CAJA1_HOY',ARQ_CAJA1_HOY);
                                             addpair('ARQ_CAJA1_PENDIENTE',ARQ_CAJA1_PENDIENTE);
                                             addpair('ARQ_CAJA2_PENDIENTE',ARQ_CAJA2_PENDIENTE);
                                             addpair('ARQ_CHICA_PENDIENTE',ARQ_CHICA_PENDIENTE);
                                             addpair('ARQ_MORRALLA_PENDIENTE',ARQ_MORRALLA_PENDIENTE);
                                             addpair('ARQ_FONDOCAJA_PENDIENTE',ARQ_FONDOCAJA_PENDIENTE);
                                             addpair('ARQ_CHICA_TOPE',formatFloat('0.00',ARQ_CHICA_TOPE));
                                             addpair('ARQ_MORRALLA_TOPE',formatFloat('0.00',ARQ_MORRALLA_TOPE));
                                             addpair('ARQ_FONDOCAJA_TOPE',formatFloat('0.00',ARQ_FONDOCAJA_TOPE));
                                             addpair('ARQ_TOTALFONDOS',ARQ_TOTALFONDOS);

                                       end;
                                       JsonArticulos.AddElement(JsonElement);
                                       //freeAndNil(jsonElement);

                                  end;

                                  if sincronizarArqueo(JsonArticulos.ToString,qj.FieldByName('arq_sitio').AsString,qj.FieldByName('arq_num').AsString) then begin

                                       qj2.Close;
                                       qj2.SQL.Clear;
                                       qj2.SQL.Add('SELECT * from tarqueo_det where arqd_sitio='''+qj.FieldByName('arq_sitio').AsString+''' and arqd_num='''+qj.FieldByName('arq_num').AsString+'''');
                                       try
                                            qj2.Open;
                                       except
                                            on e:Exception do begin
                                                 mensaje:='Ocurrio un error al obtener la lista de tablas por sincronizar'+#13+'Mensaje del sistema: '+e.Message+#13+'Sentencia SQL: '+qj.SQL.Text;
                                                 notificarActividad('ERROR',mensaje);
                                                 Synchronize(InformarEstadoEstado);
                                                 seguir:=false;



                                            end;
                                       end;

                                       JsonArticulos:=TJSONArray.Create;
                                       while not qj2.eof and seguir do begin
                                            with arqueoDet do begin
                                                 ARQD_SITIO:=qj2.FieldByName('ARQD_SITIO').AsString;
                                                 ARQD_NUM:=qj2.FieldByName('ARQD_NUM').AsInteger;
                                                 ARQD_FONDO:=qj2.FieldByName('ARQD_FONDO').AsString;
                                                 ARQD_TIPO:=qj2.FieldByName('ARQD_TIPO').AsString;
                                                 ARQD_VALOR:=qj2.FieldByName('ARQD_VALOR').AsFloat;
                                                 ARQD_ORDEN:=qj2.FieldByName('ARQD_ORDEN').AsInteger;
                                                 ARQD_CANTIDAD:=qj2.FieldByName('ARQD_CANTIDAD').AsInteger;

                                                  JsonElement:=TJSONObject.Create;
                                                  with jsonElement do begin
                                                       addpair('ARQD_SITIO',ARQD_SITIO);
                                                       addpair('ARQD_NUM',inttostr(ARQD_NUM));
                                                       addpair('ARQD_FONDO',ARQD_FONDO);
                                                       addpair('ARQD_TIPO',ARQD_TIPO);
                                                       addpair('ARQD_VALOR',formatfloat('0.00',ARQD_VALOR));
                                                       addpair('ARQD_ORDEN',IntToStr(ARQD_ORDEN));
                                                       addpair('ARQD_CANTIDAD',IntToStr(ARQD_CANTIDAD));
                                                  end;
                                                  JsonArticulos.AddElement(JsonElement);
                                            end;
                                            qj2.Next;
                                       end;

                                       if sincronizardetalle(JsonArticulos.toString,qj.FieldByName('arq_sitio').AsString,qj.FieldByName('arq_num').AsString) then begin
                                            qj2.Close;
                                            qj2.SQL.Clear;
                                            qj2.SQL.Add('UPDATE TARQUEO SET ARQ_SINC=''S'' where arq_sitio='''+qj.FieldByName('arq_sitio').AsString+''' and arq_num='''+qj.FieldByName('arq_num').AsString+'''');
                                            qj2.ExecSQL;
                                       end
                                       else
                                       seguir:=false;

                                  end;

                                 qj.Next;
                            end;
                       end;
                 except
                      on e:Exception do begin
                           mensaje:='Ocurrio un error durante la sincronizacion de arqueo';
                           logControlHilo(mensaje);
                           Synchronize(InformarEstadoEstado);
                      end;
                 end;


                 SincronizarFacturas;


                 mensaje:='Termina Sincronizacion de Arqueo, esperando siguiente ciclo';
                 Synchronize(informarestadoestado);



          end;
          OutputDebugString('SINCROEGRESOS:::: 13');
          logControlHilo('Termina Sincronizacion de Arqueo');



           FreeAndNil(tablas);

           qj.Close;
           qj2.close;
           FreeAndNil(qj);
           FreeAndNil(qj2);

           qryNotificacion.Close;
           qryNotificacion.sql.Clear;
           qryNotificacion.Destroy;


           FreeAndNil(database);

           th1.Close;
           freeandnil(th1);


     finally
          Synchronize(informarEstadoestado);
          logControlHilo('Activar Timer');

          Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,0,0);
                    end
           );


     end;
end;

procedure TTSincronizacionEgresos.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := error;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.msincEgreso.Lines.Count > 1000 then
      Fmain.msincEgreso.Clear;

    if localError <> '' then begin
      fmain.msincEgreso.Lines.Add(FormatDateTime('DD/MM/YYYY hh:nn:ss', now));
      fmain.msincEgreso.Lines.Add(localError);
      Fmain.msincEgreso.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.msincEgreso.Lines.Add(localMensaje);
      Fmain.msincEgreso.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;


procedure TTSincronizacionEgresos.logControlHilo(const s: string);
var
  directorio, archivo, linea: string;
begin
  try
    // 1) Construimos la ruta base como string
    directorio := IncludeTrailingPathDelimiter(directorioApp) + 'LOGS\JARMICH';

    // 2) Creamos el directorio completo si no existe
    if not TDirectory.Exists(directorio) then
      TDirectory.CreateDirectory(directorio);

    // 3) Archivo fijo para este hilo
    archivo := IncludeTrailingPathDelimiter(directorio) + 'sincroEgresos.txt';

    // 4) Preparamos la línea de log con fecha, tabulador y mensaje
    linea := FormatDateTime('dd/MM/yyyy hh:nn:ss', Now)
      + #9 + s + sLineBreak + sLineBreak;

    // 5) Usamos AppendAllText que abre, escribe y cierra en un paso
    TFile.AppendAllText(archivo, linea, TEncoding.UTF8);

  except
    on E: Exception do
      // Opcional: mostrar o gestionar internamente el error
      Application.MessageBox(
        PChar('Error al escribir log de sincronización:' + sLineBreak +
              E.ClassName + ': ' + E.Message),
        'TTSincronizacionEgresos',
        MB_OK or MB_ICONERROR
      );
  end;
end;

function TTSincronizacionEgresos.sincronizarArqueo(cadena,sitio,numero: string): Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    respuesta:string;
    intentos:integer;

begin
     Result:=True;
     logControlHilo('Inicia Sincronizacion de Arqueo');
     try
           host:=url_sincro+':'+puerto_sincro+'/'+carpeta_sincro+'/sincroArqueo.php';

           mensaje:='Sincronizando arqueo en : '+host;
           Synchronize(InformarEstadoEstado);

           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=15000;

           try

                parametros.Add('JSON='+cadena);
                parametros.Add('SITIO='+sitio);
                parametros.Add('NUM='+numero);

                intentos:=1;
                while intentos <=15 do begin
                     try
                          respuesta:=conex.Post(host,parametros);
                          Break;
                     except
                          on e:exception do begin
                               Error:='Error la subir sincronizacion: intento '+IntToStr(intentos)+' '+e.Message;
                               Inc(intentos);
                               logControlHilo('Error al enviar datos a PHP');
                               Synchronize(informarEstadoestado);
                          end;
                     end;
                end;

                if intentos>3 then begin
                     Error:='Error al subir el encabezado del arqueo de 3 intentos';
                     Synchronize(informarEstadoestado);
                end;

                if respuesta <>'OK'  then begin
                     Result:=false;
                     error:=respuesta;
                     Synchronize(informarEstadoestado);
                end;

           except
                on e:exception do begin
                     Result:=false;
                     error:='Error al sincronizar ARQUEO '+e.Message;
                     logControlHilo('Error en el envio de sincronizacion');
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
     logControlHilo('Termina sicronizacion de arqueo');



end;

function TTSincronizacionEgresos.sincronizarComparativo(cadena:string): Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    respuesta:string;
    intentos:integer;

begin
     Result:=True;
     logControlHilo('Inicia Sincronizacion de Arqueo');
     try
           host:=url_sincro+':'+puerto_sincro+'/gastos/sincroComparativo.php';
           mensaje:='Sincronizando comparativo : '+host;
           Synchronize(InformarEstadoEstado);

           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=15000;

           try

                parametros.Add('JSON='+cadena);

                intentos:=1;
                while intentos <=15 do begin
                     try
                          respuesta:=conex.Post(host,parametros);
                          Break;
                     except
                          on e:exception do begin
                               Error:='Error la subir sincronizacion de comparativo de egresos: intento '+IntToStr(intentos)+' '+e.Message;
                               Inc(intentos);
                               logControlHilo('Error al enviar datos a PHP');
                               Synchronize(informarEstadoestado);
                          end;
                     end;
                end;

                if intentos>15 then begin
                     Error:='Error al subir comparativo de egresos';
                     Synchronize(informarEstadoestado);
                end;

                if respuesta <>'OK'  then begin
                     Result:=false;
                     error:=respuesta;
                     Synchronize(informarEstadoestado);
                end;

           except
                on e:exception do begin
                     Result:=false;
                     error:='Error al sincronizar comparativo '+e.Message;
                     logControlHilo('Error en el envio de sincronizacion de comparativo');
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
     logControlHilo('Termina sicronizacion de comparativo');



end;

function TTSincronizacionEgresos.sincronizarConteo(cadena: string): Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    respuesta:string;
    intentos:integer;

begin
     Result:=True;
     logControlHilo('Inicia Sincronizacion de Conteo');
     try
           host:=url_sincro+':'+puerto_sincro+'/gastos'+'/sincroConteo.php';

           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=15000;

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
                               Inc(intentos);
                               logControlHilo('Error al enviar datos a PHP');
                               Synchronize(informarEstadoestado);
                          end;
                     end;
                end;

                if intentos>3 then begin
                     Error:='Error al subir el tabla de conteo de datos';
                     Synchronize(informarEstadoestado);
                end;

                if respuesta <>'OK'  then begin
                     Result:=false;
                     error:=respuesta;
                     Synchronize(informarEstadoestado);
                end;

           except
                on e:exception do begin
                     Result:=false;
                     error:='Error al sincronizar Conteo '+e.Message;
                     logControlHilo('Error en el envio de sincronizacion de camara de conteo');
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
     logControlHilo('Termina sicronizacion de Conteo');
     freeandnil(conex);

end;


function TTSincronizacionEgresos.sincronizarDetalle(cadena,sitio,numero: string): Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    respuesta:string;
    intentos:integer;

begin
     Result:=True;
     logControlHilo('Inicia sincronizacion de detalle de arqueo');
     try
           host:=url_sincro+':'+puerto_sincro+'/'+carpeta_sincro+'/sincroDetalleArqueo.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=15000;

           try

                parametros.Add('JSON='+cadena);
                parametros.Add('SITIO='+sitio);
                parametros.Add('NUM='+numero);

                intentos:=1;
                while intentos <=15 do begin
                     try
                          respuesta:=conex.Post(host,parametros);
                          Break;
                     except
                          on e:exception do begin
                               Error:='Error la subir sincronizacion: intento '+IntToStr(intentos)+' '+e.Message;
                               Inc(intentos);
                               logControlHilo(error);
                               Synchronize(informarEstadoestado);
                          end;
                     end;
                end;

                if intentos>3 then begin
                     Error:='Error al subir el resurtido despues de 3 intentos';
                     Synchronize(informarEstadoestado);
                end;

                if respuesta <>'OK'  then begin
                     Result:=false;
                     error:=respuesta;
                     logControlHilo(error);
                     Synchronize(informarEstadoestado);
                end;

           except
                on e:exception do begin
                     Result:=false;
                     error:='Error al sincronizar detalle de arqueo '+e.Message;
                     logControlHilo(error);
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     logControlHilo('Termina sincronizacion de detalle de arqueo');




     Synchronize(informarEstadoestado);
end;


end.
