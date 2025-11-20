unit UTHAgente;

interface

uses
  System.Classes,curl.Lib, Curl.Interfaces,XMLDoc, XMLIntf,dateUtils,
  system.JSON, IdAntiFreezeBase, Vcl.IdAntiFreeze,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,Winapi.shlobj,Data.DB, Data.SqlExpr,
  Data.DBXFirebird,UTnsnames,IdMultipartFormData;

type

  TINDIC_AVANCE=record
          IA_SITIO,
          IA_FECHAHORA,
          IA_AV_VENTA,
          IA_AV_TICKET,
          IA_AV_PZASXTICKET,
          IA_AV_TPROM,
          IA_AV_TCONVERSION,
          IA_AV_PROSPECTOS:String;
     end;

     TINDIC_METAS=record
          IM_SITIO,
          IM_FECHA,
          IM_MT_VENTA,
          IM_MT_TICKET,
          IM_MT_PZASXTICKET,
          IM_MT_TPROM,
          IM_MT_TCONVERSION
          :String;
     end;


  THAgente = class(TThread)
  private
    { Private declarations }
    mensaje:String;
    strError:String;

    procedure InformarEstadoRanking;
    procedure SincronizarIndicadores;
    procedure CrearTablasIndicadores;
    procedure guardarCadena;
    function EnviarDatosAlEndpoint(const ASitio, AFecha, AMetaVenta, AMetaTicket, AMetaPzasxTicket,
                                  AMetaTProm, AMetaTConversion, AAvanceVenta, AAvanceTicket,
                                  AAvancePzasxTicket, AAvanceTProm, AAvanceTConversion,
                                  AAvanceProspectos: String): Boolean;
    function GenerarCadenaCalculada(const ASitio, AFecha: String; const AMetas: TINDIC_METAS; const AAvance: TINDIC_AVANCE): String;
    function CompararCadenasCalculadas(const ACadena1, ACadena2: String): Boolean;
  public
     conexiones:TTNsNames;
     sitio:String;
     ultimaCadenaCalculada: String; // Variable para almacenar la cadena larga de valores calculados
  protected
    procedure Execute; override;
  end;

implementation
uses umain;

{ THAgente }

const
     TINDIC_METAS_SQL1='CREATE TABLE TINDIC_METAS ('+
                   'IM_SITIO VARCHAR (10) CHARACTER SET NONE DEFAULT '''' NOT NULL COLLATE NONE, '+
                   'IM_FECHA DATE DEFAULT CURRENT_DATE NOT NULL, '+
                   'IM_MT_VENTA DECIMAL (18, 3) NOT NULL, '+
                   'IM_MT_TICKET DECIMAL (18, 3) NOT NULL, '+
                   'IM_MT_PZASXTICKET DECIMAL (18, 3) NOT NULL, '+
                   'IM_MT_TPROM DECIMAL (18, 3) NOT NULL, '+
                   'IM_MT_TCONVERSION DECIMAL (18, 3) NOT NULL, '+
                   'IM_FCH_MODI TIMESTAMP DEFAULT CURRENT_TIMESTAMP  NOT NULL, '+
                   'IM_SINCRO VARCHAR (2) CHARACTER SET NONE DEFAULT ''NO'' NOT NULL COLLATE NONE)';

     TINDIC_METAS_SQL2='ALTER TABLE TINDIC_METAS ADD CONSTRAINT PK_TINDIC_METAS PRIMARY KEY (IM_SITIO, IM_FECHA)';
     TINDIC_METAS_SQL3='CREATE INDEX FK_META_SITIO ON TINDIC_METAS (IM_SITIO)';
     TINDIC_METAS_SQL4='CREATE INDEX IDX_IM_FCH_MODI ON TINDIC_METAS (IM_FCH_MODI)';
     TINDIC_METAS_SQL5='CREATE INDEX IDX_IM_SITIO_FECHA ON TINDIC_METAS (IM_SITIO, IM_FECHA)';





     TINDIC_AVANCE_SQL1='CREATE TABLE TINDIC_AVANCE ('+#13+
                        'IA_SITIO VARCHAR (10) CHARACTER SET NONE DEFAULT '''' NOT NULL COLLATE NONE,'+#13+
                        'IA_FECHAHORA TIMESTAMP DEFAULT CURRENT_TIMESTAMP  NOT NULL,'+#13+
                        'IA_AV_VENTA DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_AV_TICKET DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_AV_PZASXTICKET DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_AV_TPROM DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_AV_TCONVERSION DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_AV_PROSPECTOS DECIMAL (18, 3) NOT NULL,'+#13+
                        'IA_FCH_MODI TIMESTAMP DEFAULT CURRENT_TIMESTAMP  NOT NULL,'+#13+
                        'IA_SINCRO VARCHAR (2) CHARACTER SET NONE DEFAULT ''NO'' NOT NULL COLLATE NONE)';
     TINDIC_AVANCE_SQL2='ALTER TABLE TINDIC_AVANCE ADD CONSTRAINT PK_TINDIC_AVANCE PRIMARY KEY (IA_SITIO, IA_FECHAHORA)';
     TINDIC_AVANCE_SQL3='CREATE INDEX FK_AVANCE_SITIO ON TINDIC_AVANCE (IA_SITIO)';
     TINDIC_AVANCE_SQL4='CREATE INDEX IDX_IA_FCH_MODI ON TINDIC_AVANCE (IA_FCH_MODI)';
     TINDIC_AVANCE_SQL5='CREATE INDEX IDX_IA_SITIO_FECHAHORA ON TINDIC_AVANCE (IA_SITIO, IA_FECHAHORA)';




procedure THAgente.Execute;
var
     base,base2,base3: TSQLConnection;
     q,q1,qj,qj2: TSQLQuery;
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


     registroAvance:TINDIC_AVANCE;
     registrometas:TINDIC_METAS;


     listav:TstringList;
     I: Integer;
     vpms:real;

     FechaUltimaEjec: TDateTime;
     HoraUltimaEjec: Variant;
     HoraInicio, HoraFin: Integer;

     FechaHoraInicio, FechaHoraFin, FechaHoraActual: TDateTime;
     FechaIteracion: TDateTime;
     Dia, Hora: Integer;
     guardar:Boolean;

begin
     error:=false;

     mensaje:='Inicia procedimiento de agente';
     synchronize(informarEstadoRanking);

     q := TSQLQuery.Create(nil);
     q1 := TSQLQuery.Create(nil);
     qj2 := TSQLQuery.Create(nil);
     qj := TSQLQuery.Create(nil);


     seguir := true;

     if conexiones.obteneryconectar('JARMICH', base) then begin
          qj.SQLConnection := base;
          qj2.SQLConnection := base;

     end
     else begin
          seguir:=false;
          mensaje:='Ocurrio un error al contectarse con la base JARMICH, '+conexiones.error;
          synchronize(informarEstadoRanking);
     end;

     if conexiones.obteneryconectar('SISTEMA', base2) then begin
          q.SQLConnection := base2;
          q1.SQLConnection := base2;

     end
     else begin
          seguir:=false;
          mensaje:='Ocurrio un error al contectarse con la base JARMICH, '+conexiones.error;
          synchronize(informarEstadoRanking);
     end;


     if seguir then begin
          mensaje:='Conexiones creadas';
          synchronize(informarEstadoRanking);

          // Crear tablas de indicadores si no existen
          CrearTablasIndicadores;
          mensaje:='Tablas de indicadores creadas';
          synchronize(informarEstadoRanking);

          fechaobjetivo:=now;
          fechaBase:=now;



          //crear configuracion
          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('INSERT INTO TCONFIGURACION');
          qj.SQL.Add('(CONF_MASTER,CONF_REGISTRO,CONF_COMENTARIO,CONF_VALOR,SINCRONIZADO)');
          qj.SQL.Add('VALUES');
          qj.SQL.Add('(''PRINCIPAL'',''PZASXTICKET_COORP'',''Piezas x Ticket Coorporativo'',''2.5'',''N'')');
          try
               qj.ExecSQL;
          except
          end;

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('INSERT INTO TCONFIGURACION');
          qj.SQL.Add('(CONF_MASTER,CONF_REGISTRO,CONF_COMENTARIO,CONF_VALOR,SINCRONIZADO)');
          qj.SQL.Add('VALUES');
          qj.SQL.Add('(''PRINCIPAL'',''TC_COORP'',''Tasa de Conversión Coorporativo''''35'',''N'')');
          try
               qj.ExecSQL;
          except
          end;

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('ALTER TABLE TCON_PERMANENTE ADD COPE_HORA TIME');
          try
               qj.ExecSQL;
          except
          end;

          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('INSERT INTO TCON_PERMANENTE');
          qj.SQL.Add('(COPE_ID,COPE_ORDEN,COPE_NOMBRE,COPE_DESCRIPCION,COPE_TABLA,COPE_ULTIMAEJECUCION,COPE_BASED)');
          qj.SQL.Add('VALUES');
          qj.SQL.Add('(''AGENTE_AV'',1600,''Agente Avance'',''Avance de Indicadores'',''ESPECIAL'',''09/01/2025'',''ESPECIAL'');');
          try
               qj.ExecSQL;
          except
          end;


          mensaje:='Configuraciones creadas';
          synchronize(informarEstadoRanking);


          //Buscar las consultar permanente
          qj.Close;
          qj.SQL.Clear;
          qj.SQL.Add('select current_date fecha from RDB$DATABASE');

          try
               qj.Open;
               fechaobjetivo:=qj.FieldByName('fecha').AsDateTime;
               fechaobjetivo:=IncDay(fechaobjetivo-1);


          except
               on e:exception do begin
                    mensaje:='Error al obtener la fecha del servidor: '+e.Message;
                    seguir:=false;
               end;
          end;

          if seguir then  begin
               qj.Close;
               qj.SQL.Clear;
               qj.SQL.Add('select cope_ultimaejecucion  from TCON_PERMANENTE where cope_ID=''AGENTE'' and cope_ultimaejecucion<= ''' + formatdatetime('YYYY-MM-DD', now) + '''');

               try
                    qj.Open;

                    if qj.RecordCount = 0 then begin
                         seguir := false;
                         mensaje:='No se encontro el registro de la consulta permantente';
                         synchronize(informarEstadoRanking);
                    end
                    else
                         fechabase := qj.FieldByName('cope_ultimaejecucion').AsDateTime;
               except
                    on e: exception do begin
                         seguir := false;
                         mensaje:='Error al buscar la consulta permanente de agente: '+qj.SQL.Text+' '+e.Message;
                         synchronize(informarEstadoRanking);
                    end;
               end;
          end;
          mensaje:='Procesar dias pendientes';
          synchronize(informarEstadoRanking);

          //obtener la informacion                                                                                                                                                             '
          while fechabase <= fechaobjetivo do begin
               seguir:=true;
                mensaje:='Procesando: '+formatdatetime('dd/mm/yyyyy',fechabase);
                synchronize(informarEstadoRanking);

                q.close;
                q.sql.clear;
                q.sql.Add('select SITI_SITIO SITIO,'+#13+
                          ' MT.MEVE_META MT_VENTA, MT.MEVE_TICKET MT_TICKET,'+#13+
                          ' CFG1.CONF_VALOR MT_PZASXTICKET,'+#13+
                          ' MT.MEVE_META / MT.MEVE_TICKET MT_TPROM,'+#13+
                          ' CFG2.CONF_VALOR MT_TCONVERSION,'+#13+
                          'VENTAS.VENTA AV_VENTA, VENTAS.TICKETS AV_TICKET,'+#13+
                          ' CAST(DETVEN.CANTIDAD as float) / VENTAS.TICKETS AV_PZASXTICKET,'+#13+
                          ' VENTAS.VENTA / VENTAS.TICKETS AV_TPROM'+#13+
                          'from TSITIO'+#13+
                          'left outer join TMETAS_VENTA MT on'+#13+
                          '     MEVE_SITIO = SITI_SITIO and MEVE_MES = '''+formatdatetime('yyyymmdd',fechabase)+''''+#13+
                          'left outer join TCONFIGURACION CFG1 on'+#13+
                          '     CFG1.CONF_MASTER = ''PRINCIPAL'' and CFG1.CONF_REGISTRO = ''PZASXTICKET_COORP'''+#13+
                          'left outer join TCONFIGURACION CFG2 on'+#13+
                          '     CFG2.CONF_MASTER = ''PRINCIPAL'' and CFG2.CONF_REGISTRO = ''TC_COORP'''+#13+
                          'left outer join ('+#13+
                          '     select max(VENT_SITIO) VENT_SITIO, COUNT(*) TICKETS, SUM(VENT_TOTALVENTA) VENTA from TVENTAS'+#13+
                          '     where VENT_FECHA between '''+formatdatetime('yyyy-mm-dd',fechabase)+' 00:00:00'' and '''+formatdatetime('yyyy-mm-dd',fechabase)+' 23:59:59'' and'+#13+
                          '            VENT_CANCEL = ''N'' ) as VENTAS on'+#13+
                          '     VENTAS.VENT_SITIO = SITI_SITIO'+#13+
                          'left outer join ('+#13+
                          '     select max(VENT_SITIO) VENT_SITIO, sum(DETV_CANTIDAD) CANTIDAD from TVENTAS left outer join TDETVENTAS on'+#13+
                          '            VENT_SITIO = DETV_SITIO and'+#13+
                          '            VENT_BODEGA = DETV_BODEGA and'+#13+
                          '            VENT_NVENTA = DETV_NVENTAS and'+#13+
                          '            VENT_TMOV = DETV_TMOV'+#13+
                          '     where VENT_FECHA between '''+formatdatetime('yyyy-mm-dd',fechabase)+' 00:00:00'' and '''+formatdatetime('yyyy-mm-dd',fechabase)+' 23:59:59'' and'+#13+
                          '           VENT_CANCEL = ''N'' ) as DETVEN on'+#13+
                          '     DETVEN.VENT_SITIO = SITI_SITIO'+#13+
                          'where SITI_SITIO = ( select CONF_VALOR from TCONFIGURACION'+#13+
                          '                     where CONF_REGISTRO = ''SITIO_LOCAL'' )');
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
                    qj.Close;
                    qj.SQL.Clear;
                    qj.SQL.Add('UPDATE OR INSERT INTO TINDIC_METAS (IM_SITIO,IM_FECHA,IM_MT_VENTA,IM_MT_TICKET,IM_MT_PZASXTICKET,IM_MT_TPROM,IM_MT_TCONVERSION)');
                    qj.SQL.Add('values ('''+q.FieldByName('SITIO').AsString+''','''+formatdatetime('yyyy-mm-dd',fechabase)+''','''+q.FieldByName('MT_VENTA').AsString+''','''+q.FieldByName('MT_TICKET').AsString+''','''+q.FieldByName('MT_PZASXTICKET').AsString+''','''+q.FieldByName('MT_TPROM').AsString+''','''+q.FieldByName('MT_TCONVERSION').AsString+''')');
                    qj.SQL.Add('MATCHING (IM_SITIO,IM_FECHA)');

                    try
                         qj.ExecSQL;
                    except
                         on e:exception do begin
                              mensaje:='Ocurrio un error al guardar los registros de TINDIC_METAS'+#13+
                                   'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                   'Sentencia SQL: '+#13+qj.sql.Text;
                                   synchronize(informarEstadoRanking);
                                   seguir:=false;
                         end;
                    end;
                end;

                fechabase := IncDay(fechabase, 1);
          end;
          qj.SQL.Text := 'UPDATE TCON_PERMANENTE ' +   'SET COPE_ULTIMAEJECUCION = :FECHA WHERE COPE_ID = :COPE_ID';
          qj.ParamByName('FECHA').AsDate := fechabase ;
          qj.ParamByName('COPE_ID').AsString := 'AGENTE';
          try
               qj.ExecSQL;
          except
               on e:exception do begin
                    mensaje:='Ocurrio un error al actualizar la fecha de la consulta permanente'+#13+
                                        'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                        'Sentencia SQL: '+#13+qj.sql.Text;
                    synchronize(informarEstadoRanking);
                    seguir:=false;
               end;
          end;


          mensaje:='Termina procesar dias anteriores';
          synchronize(informarEstadoRanking);

          seguir:=true;
          //Agente Avances
          qj.SQL.Text := 'SELECT COPE_ULTIMAEJECUCION, COPE_HORA ' +    'FROM TCON_PERMANENTE ' + 'WHERE COPE_ID = :COPE_ID';
          qj.ParamByName('COPE_ID').AsString := 'AGENTE_AV';

          try
               qj.Open;
          except
               on e:exception do begin
                    mensaje:='Error al buscar la consulta permanente de avance de agente: '+qj.SQL.Text+': '+e.Message;
                    synchronize(informarEstadoRanking);
                    seguir:=false;
               end;
          end;


          if seguir and (not qj.IsEmpty) then   begin

               FechaUltimaEjec := qj.FieldByName('COPE_ULTIMAEJECUCION').AsDateTime;
               HoraUltimaEjec := qj.FieldByName('COPE_HORA').Value;

               // Determinar fecha-hora de inicio
               if VarIsNull(HoraUltimaEjec) then   begin

                    // Si COPE_HORA es NULL, empezar desde las 00:00:00 de COPE_ULTIMAEJECUCION
                    FechaHoraInicio := EncodeDateTime(YearOf(FechaUltimaEjec),
                                          MonthOf(FechaUltimaEjec),
                                          DayOf(FechaUltimaEjec),
                                          0, 0, 0, 0);
               end
               else  begin
                    // Si tiene hora, combinar fecha y hora
                    FechaHoraInicio := Trunc(FechaUltimaEjec) +
                    Frac(qj.FieldByName('COPE_HORA').AsDateTime);
               end;

               // Fecha-hora actual como punto final
               FechaHoraActual := Now;

               // Iterar desde FechaHoraInicio hasta FechaHoraActual
               FechaIteracion := FechaHoraInicio;

               while Trunc(FechaIteracion) <= Trunc(FechaHoraActual) do  begin
                    // Determinar hora de inicio para este día

                    if Trunc(FechaIteracion) = Trunc(FechaHoraInicio) then
                         HoraInicio := HourOf(FechaHoraInicio)
                    else
                         HoraInicio := 0;

                    // Determinar hora final para este día
                    if Trunc(FechaIteracion) = Trunc(FechaHoraActual) then
                         HoraFin := HourOf(FechaHoraActual)
                    else
                         HoraFin := 23;

                    // Ciclo por cada hora del día actual
                    for Hora := HoraInicio to HoraFin do begin
                         // Construir la fecha-hora completa para procesar
                         guardar:=false;

                         FechaHoraFin := EncodeDateTime(YearOf(FechaIteracion),
                                         MonthOf(FechaIteracion),
                                         DayOf(FechaIteracion),
                                         Hora, 0, 0, 0);


                         q.Close;
                         q.SQL.Clear;
                         {q.SQL.Add('select '+#13+
                                   '  V.VENT_SITIO as SITIO,'+#13+
                                   '  CAST('''+formatdatetime('yyyy-mm-dd hh:nn:ss',FechaHoraFin)+''' as TIMESTAMP) as FECHA_HORA,'+#13+
                                   '  COUNT(DISTINCT V.VENT_NVENTA) as TICKETS,'+#13+
                                   '  SUM(DISTINCT(V.VENT_TOTALVENTA)) as TOTAL_VENTA,'+#13+
                                   '  SUM(D.DETV_CANTIDAD) as TOTAL_PIEZAS'+#13+
                                   'from TVENTAS V'+#13+
                                   'left outer join TDETVENTAS D on'+#13+
                                   '  D.DETV_SITIO = V.VENT_SITIO and'+#13+
                                   '  D.DETV_BODEGA = V.VENT_BODEGA and'+#13+
                                   '  D.DETV_NVENTAS = V.VENT_NVENTA and'+#13+
                                   '  D.DETV_TMOV = V.VENT_TMOV'+#13+
                                   'where CAST(V.VENT_FECHA AS DATE)= '''+formatdatetime('yyyy-mm-dd',FechaHoraFin)+''''+#13+
                                   'AND EXTRACT(HOUR FROM V.VENT_FECHA)='''+formatdatetime('hh',FechaHoraFin)+''' AND '+#13+
                                   '       V.VENT_CANCEL = ''N'''+#13+
                                   'GROUP BY VENT_SITIO, CAST(V.VENT_FECHA AS DATE)');
                                   }

                       q.SQL.Add('select '+#13+
          '  V.VENT_SITIO as SITIO,'+#13+
          '  CAST('''+formatdatetime('yyyy-mm-dd hh:nn:ss',FechaHoraFin)+''' as TIMESTAMP) as FECHA_HORA,'+#13+
          '  COUNT(V.VENT_NVENTA) as TICKETS,'+#13+
          '  SUM(V.VENT_TOTALVENTA) as TOTAL_VENTA,'+#13+
          '  COALESCE(SUM(PIEZAS_POR_VENTA), 0) as TOTAL_PIEZAS'+#13+
          'from TVENTAS V'+#13+
          'left outer join ('+#13+
          '  SELECT DETV_SITIO, DETV_BODEGA, DETV_NVENTAS, DETV_TMOV, '+#13+
          '         SUM(DETV_CANTIDAD) as PIEZAS_POR_VENTA'+#13+
          '  FROM TDETVENTAS'+#13+
          '  GROUP BY DETV_SITIO, DETV_BODEGA, DETV_NVENTAS, DETV_TMOV'+#13+
          ') D on'+#13+
          '  D.DETV_SITIO = V.VENT_SITIO and'+#13+
          '  D.DETV_BODEGA = V.VENT_BODEGA and'+#13+
          '  D.DETV_NVENTAS = V.VENT_NVENTA and'+#13+
          '  D.DETV_TMOV = V.VENT_TMOV'+#13+
          'where CAST(V.VENT_FECHA AS DATE) = '''+formatdatetime('yyyy-mm-dd',FechaHoraFin)+''''+#13+
          '  AND EXTRACT(HOUR FROM V.VENT_FECHA) = '+formatdatetime('hh',FechaHoraFin)+#13+
          '  AND V.VENT_CANCEL = ''N'''+#13+
          'GROUP BY V.VENT_SITIO');


                         try
                              q.Open;
                         except
                              on e:exception do begin
                                   mensaje:='Error en consulta: '+q.sql.Text+' '+e.Message;
                                   synchronize(informarEstadoRanking);
                              end;
                         end;

                         qj2.close;
                         qj2.sql.clear;
                         qj2.sql.add('select sum(CTDT_ENTRAN_TOTAL) AV_PROSPECTOS from TCONTEO_DATA '+
                                     'where CTDT_FECHA = '''+formatdatetime('yyyy-mm-dd ',FechaHoraFin)+''' and CTDT_HORA='''+formatdatetime('hh:00:00',fechahorafin)+'''');

                         try
                              qj2.Open;
                         except
                              on e:exception do begin
                                   mensaje:='Error en consulta: '+qj2.sql.Text+' '+e.Message;
                                   synchronize(informarEstadoRanking);
                              end;
                         end;

                         registroAvance:=Default(TINDIC_AVANCE);

                         with registroAvance do begin

                              if not q.IsEmpty then begin
                                   IA_SITIO:=q.FieldByName('SITIO').AsString;
                                   IA_FECHAHORA:=formatdatetime('yyyy-mm-dd hh:00:00',q.FieldByName('FECHA_HORA').AsDateTime);
                                   IA_AV_VENTA:=q.FieldByName('TOTAL_VENTA').AsString;
                                   IA_AV_TICKET:=q.FieldByName('TICKETS').AsString;;
                                   IA_AV_PZASXTICKET:=q.FieldByName('TOTAL_PIEZAS').AsString;
                                   guardar:=true;
                              end;

                              if not qj2.IsEmpty then begin
                                   if qj2.FieldByName('AV_PROSPECTOS').AsString<>'' then
                                        IA_AV_PROSPECTOS:=qj2.FieldByName('AV_PROSPECTOS').AsString;

                                   if IA_AV_PROSPECTOS='' then IA_AV_PROSPECTOS:='0';

                                   if IA_AV_PROSPECTOS<>'0' then
                                        guardar:=true;
                              end;


                              IA_AV_TPROM:='0';
                              IA_AV_TCONVERSION:='0';

                              if IA_AV_VENTA='' then IA_AV_VENTA:='0';
                              if IA_AV_TICKET=''then IA_AV_TICKET:='0';
                              if IA_AV_PZASXTICKET='' then IA_AV_PZASXTICKET:='0';
                              if IA_AV_TPROM='' then IA_AV_TPROM:='0';
                              if IA_AV_TCONVERSION='' then IA_AV_TCONVERSION:='0';


                              // Solo guardar en TINDIC_AVANCE si ya se guardó en TINDIC_METAS (datos diferentes)
                              if guardar then begin
                                   if IA_SITIO='' then IA_SITIO:=sitio;
                                   if IA_FECHAHORA='' then IA_FECHAHORA:=formatdatetime('yyyy-mm-dd hh:00:00',Fechahorafin);

                                   qj.Close;
                                   qj.SQL.Clear;
                                   qj.SQL.Add('UPDATE OR INSERT INTO TINDIC_AVANCE (IA_SITIO,IA_FECHAHORA,IA_AV_VENTA,IA_AV_TICKET,IA_AV_PZASXTICKET,IA_AV_TPROM,IA_AV_TCONVERSION,IA_AV_PROSPECTOS,IA_FCH_MODI,IA_SINCRO)');
                                   qj.SQL.Add('values ('''+IA_SITIO+''','''+IA_FECHAHORA+''','''+IA_AV_VENTA+''','''+IA_AV_TICKET+''','''+IA_AV_PZASXTICKET+''','''+IA_AV_TPROM+''','''+IA_AV_TCONVERSION+''','''+IA_AV_PROSPECTOS+''',current_timestamp,''NO'')');
                                   qj.SQL.Add('MATCHING (IA_SITIO,IA_FECHAHORA)');

                                   try
                                        qj.ExecSQL;
                                   except
                                        on e:exception do begin
                                             mensaje:='Ocurrio un error al guardar los registros de TINDIC_AVANCE'+#13+
                                             'Mensaje del Sistema: '+#13+e.Message+#13+#13+
                                             'Sentencia SQL: '+#13+qj.sql.Text;
                                             synchronize(informarEstadoRanking);
                                             seguir:=false;
                                        end;
                                   end;
                              end;
                         end;

                         qj.SQL.Text := 'UPDATE TCON_PERMANENTE ' +   'SET COPE_ULTIMAEJECUCION = :FECHA, ' +
                                          '    COPE_HORA = :HORA ' +
                                          'WHERE COPE_ID = :COPE_ID';
                         qj.ParamByName('FECHA').AsDate := Trunc(FechaIteracion) ;
                         qj.ParamByName('HORA').AsTime := EncodeTime(hora, 0, 0, 0);;
                         qj.ParamByName('COPE_ID').AsString := 'AGENTE_AV';
                         qj.ExecSQL;

                         mensaje:=DateTimeToStr(FechaHoraFin);
                         synchronize(informarEstadoRanking);
                    end;
                    // Avanzar al siguiente día
                    FechaIteracion := IncDay(FechaIteracion, 1);
               end;
          end;
     end;


     mensaje:='Termina calculo del dia';
     synchronize(informarEstadoRanking);

     // Sincronizar indicadores con el servidor remoto
     mensaje:='Sincronizar informacion ';
     synchronize(informarEstadoRanking);
     SincronizarIndicadores;


     if Assigned(q1) then begin q1.Close; freeandnil(q1); end;

     if Assigned(q) then begin q.Close; freeandnil(q); end;

     if Assigned(qj) then begin qj.Close; freeandnil(qj); end;

     if Assigned(base) then begin base.CloseDataSets; base.close; freeAndNil(base); end;

     if Assigned(base2) then begin base2.CloseDataSets; base2.close; freeAndNil(base2); end;

     mensaje:='Termina procedimiento Agente';
     synchronize(informarEstadoRanking);

     conexiones:=nil;
     Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );

end;

procedure THAgente.SincronizarIndicadores;
var
  conex: TIdHTTP;
  I: Integer;
  base:TsqlConnection;
  qj,qj2:Tsqlquery;
  seguir:boolean;
  avance:TINDIC_AVANCE;
  meta:TINDIC_METAS;
  parametros:Tstringlist;
  respuesta:String;


begin
     seguir:=true;

     qj:=Tsqlquery.Create(nil);
     qj2:=Tsqlquery.Create(nil);
     conex:=Tidhttp.Create(nil);

     if conexiones.obteneryconectar('JARMICH', base) then begin
          qj.SQLConnection := base;
          qj2.SQLConnection := base;

     end
     else begin
          mensaje:='Error al conectar con jarmich: '+conexiones.error;
          synchronize(informarEstadoRanking);
          seguir:=false;
     end;

     if seguir then begin
          qj.Close;
          qj.SQL.clear;
          qj.SQL.Add('select * from TINDIC_AVANCE where IA_SINCRO=''NO''');

          try
               qj.Open;

               while not qj.Eof do begin
                    avance:=default(TINDIC_AVANCE);
                    with avance do begin
                         IA_SITIO:=qj.FieldByName('IA_SITIO').AsString;
                         IA_FECHAHORA:=formatdatetime('yyyy-mm-dd hh:nn:ss',qj.FieldByName('IA_FECHAHORA').AsDatetime);
                         IA_AV_VENTA:=qj.FieldByName('IA_AV_VENTA').AsString;
                         IA_AV_TICKET:=qj.FieldByName('IA_AV_TICKET').AsString;
                         IA_AV_PZASXTICKET:=qj.FieldByName('IA_AV_PZASXTICKET').AsString;
                         IA_AV_TPROM:=qj.FieldByName('IA_AV_TPROM').AsString;
                         IA_AV_TCONVERSION:=qj.FieldByName('IA_AV_TCONVERSION').AsString;
                         IA_AV_PROSPECTOS:=qj.FieldByName('IA_AV_PROSPECTOS').AsString;

                         mensaje:='Sincronizando: '+ia_sitio+' - '+ia_fechahora;
                         synchronize(informarEstadoRanking);


                         meta:=Default(TINDIC_METAS);

                         qj2.Close;
                         qj2.SQL.Clear;
                         qj2.SQL.Add('SELECT * FROM TINDIC_METAS WHERE IM_FECHA='''+formatdatetime('yyyy-mm-dd',qj.FieldByName('IA_FECHAHORA').AsDatetime)+'''');

                         try
                              QJ2.Open;

                              if not qj2.IsEmpty then begin
                                   with meta do  begin
                                        IM_SITIO:=qj2.FieldByName('IM_SITIO').AsString;
                                        IM_MT_VENTA:=qj2.FieldByName('IM_MT_VENTA').AsString;
                                        IM_MT_TICKET:=qj2.FieldByName('IM_MT_TICKET').AsString;
                                        IM_MT_PZASXTICKET:=qj2.FieldByName('IM_MT_PZASXTICKET').AsString;
                                        IM_MT_TPROM:=qj2.FieldByName('IM_MT_TPROM').AsString;
                                        IM_MT_TCONVERSION:=qj2.FieldByName('IM_MT_TCONVERSION').AsString;

                                        if IM_SITIO=IA_SITIO then
                                        if IM_MT_VENTA='' then IM_MT_VENTA:='0';
                                        if IM_MT_TICKET='' then IM_MT_TICKET:='0';
                                        if IM_MT_PZASXTICKET='' then IM_MT_PZASXTICKET:='0';
                                        if IM_MT_TPROM='' then IM_MT_TPROM:='0';
                                        if IM_MT_TCONVERSION='' then IM_MT_TCONVERSION:='0';

                                   end;
                              end
                              else begin
                                   with meta do  begin
                                        IM_SITIO:=IA_SITIO;
                                        IM_FECHA:=formatdatetime('yyyy-mm-dd',qj.FieldByName('IA_FECHAHORA').AsDatetime);
                                        IM_MT_VENTA:='0';
                                        IM_MT_TICKET:='0';
                                        IM_MT_PZASXTICKET:='0';
                                        IM_MT_TPROM:='0';
                                        IM_MT_TCONVERSION:='0';
                                   end;
                              end;

                         except
                              on e:exception do begin
                                  mensaje:='Error al buscar registros de metas: '+qj2.SQL.text+' '+e.Message;
                                  synchronize(informarEstadoRanking);
                                  seguir:=false;
                              end;
                         end;

                         if seguir then begin
                              parametros:=Tstringlist.Create;
                              try
                                   parametros.Clear;

                                   parametros.Add('sitio='+meta.IM_SITIO);
                                   parametros.Add('fecha='+IA_FECHAHORA);
                                   parametros.add('im_venta='+meta.IM_MT_VENTA);
                                   parametros.add('im_ticket='+meta.IM_MT_TICKET);
                                   parametros.add('im_pzasxticket='+meta.IM_MT_PZASXTICKET);
                                   parametros.add('im_tprom='+meta.IM_MT_TPROM);
                                   parametros.add('im_tconversion='+meta.IM_MT_TCONVERSION);
                                   parametros.add('av_venta='+IA_AV_VENTA);
                                   parametros.add('av_ticket='+IA_AV_TICKET);
                                   parametros.add('av_pzasxticket='+IA_AV_PZASXTICKET);
                                   parametros.add('av_tprom='+IA_AV_TPROM);
                                   parametros.add('av_tconversion='+IA_AV_TCONVERSION);
                                   parametros.add('av_prospectos='+IA_AV_PROSPECTOS);

                                   try
                                        respuesta:=conex.Post('http://michelleenlinea.com/MichAgent/avances.php',parametros);

                                        qj2.close;
                                        qj2.sql.clear;
                                        qj2.sql.add('UPDATE TINDIC_AVANCE SET IA_SINCRO=''SI'' WHERE IA_SITIO='''+IA_SITIO+''' AND IA_FECHAHORA='''+IA_FECHAHORA+'''');

                                        TRY
                                             QJ2.ExecSQL;
                                        EXCEPT
                                             on e:exception do begin
                                                  mensaje:='Erropr al marcar registros de avences para como sincronizado: '+e.Message;
                                                  synchronize(informarEstadoRanking);
                                                  sleep(100);
                                             end;
                                        END;


                                   except
                                        on e:exception do begin
                                             mensaje:='Error al conectar con el endpoint: '+e.Message+#13+parametros.Text;

                                             synchronize(informarEstadoRanking);
                                             sleep(100);
                                        end;
                                   end;

                              finally
                                   if Assigned(parametros) then
                                        FreeAndNil(parametros);
                              end;

                         end;

                    end;

                    qj.Next;
               end;

          except
               on e:exception do begin
                    seguir:=false;
                    mensaje:='Error la buscar avances para sincronizar';
                    synchronize(informarEstadoRanking);
               end;
          end;

          if Assigned(base) then begin
             base.CloseDataSets;
             base.Close;
             FreeAndNil(base);
          end;
          if Assigned(qj) then begin
             qj.Close;
             FreeAndNil(qj);
          end;
          if Assigned(qj2) then begin
             qj2.Close;
             FreeAndNil(qj2);
          end;
          if Assigned(conex) then
             FreeAndNil(conex);
          conexiones:=nil;


     end;


end;

function THAgente.EnviarDatosAlEndpoint(const ASitio, AFecha, AMetaVenta, AMetaTicket, AMetaPzasxTicket,
                                        AMetaTProm, AMetaTConversion, AAvanceVenta, AAvanceTicket,
                                        AAvancePzasxTicket, AAvanceTProm, AAvanceTConversion,
                                        AAvanceProspectos: String): Boolean;
var
   httpClient: TIdHTTP;
   postData: TStringStream;
   response: string;
   endpoint_url: String;
   q: TSQLQuery;
begin

end;

// Función para generar cadena larga con valores calculados
function THAgente.GenerarCadenaCalculada(const ASitio, AFecha: String; const AMetas: TINDIC_METAS; const AAvance: TINDIC_AVANCE): String;
begin
  Result := ASitio + '|' + AFecha + '|' +
            AMetas.IM_MT_VENTA + '|' + AMetas.IM_MT_TICKET + '|' + AMetas.IM_MT_PZASXTICKET + '|' +
            AMetas.IM_MT_TPROM + '|' + AMetas.IM_MT_TCONVERSION + '|' +
            AAvance.IA_AV_VENTA + '|' + AAvance.IA_AV_TICKET + '|' + AAvance.IA_AV_PZASXTICKET + '|' +
            AAvance.IA_AV_TPROM + '|' + AAvance.IA_AV_TCONVERSION + '|' + AAvance.IA_AV_PROSPECTOS;
end;

procedure THAgente.guardarCadena;
begin
     fmain.cadenaLargaAgente:=ultimaCadenaCalculada;
end;

// Función para comparar cadenas largas
function THAgente.CompararCadenasCalculadas(const ACadena1, ACadena2: String): Boolean;
begin
  Result := (ACadena1 = ACadena2);
end;


procedure THAgente.InformarEstadoRanking;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := strERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoAgente.Lines.Count > 10000 then
      Fmain.memoAgente.Clear;

    if localError <> '' then begin
      fmain.memoAgente.Lines.Add(localError);
      Fmain.memoAgente.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoAgente.Lines.Add(localMensaje);
      Fmain.memoAgente.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    strERROR := '';
  if localMensaje <> '' then
    mensaje := '';
end;

procedure THAgente.CrearTablasIndicadores;
var
   scriptSQL: TStringList;
   query: TSQLQuery;
   base: TSQLConnection;
begin
   scriptSQL := TStringList.Create;
   query := TSQLQuery.Create(nil);

   try
     // Conectar a la base de datos JARMICH
     if conexiones.obteneryconectar('JARMICH', base) then
     begin
       try
         query.SQLConnection := base;

         // Crear tabla TINDIC_METAS
         mensaje := 'Creando tabla TINDIC_METAS...';
         synchronize(informarEstadoRanking);

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_METAS_SQL1);
         try
             query.ExecSQL;
         except
             on e:exception do begin
                  mensaje:=e.Message;
                  sleep(10);
             end;
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_METAS_SQL2);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_METAS_SQL3);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_METAS_SQL4);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_METAS_SQL5);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_AVANCE_SQL1);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_AVANCE_SQL2);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_AVANCE_SQL3);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_AVANCE_SQL4);
         try
             query.ExecSQL;
         except
         end;

         query.Close;
         query.SQL.Clear;
         query.SQL.Add(TINDIC_AVANCE_SQL5);
         try
             query.ExecSQL;
         except
         end;

         mensaje := 'Proceso de creación de tablas completado';
         synchronize(informarEstadoRanking);

       finally
         if Assigned(base) then begin
            base.CloseDataSets;
            base.Close;
            FreeAndNil(base);
         end;
         if Assigned(query) then begin
            query.Close;
            FreeAndNil(query);
         end;
       end;
     end
     else
     begin
       mensaje := 'Error: No se pudo conectar a la base de datos JARMICH';
       synchronize(informarEstadoRanking);
     end;

   finally
     if Assigned(scriptSQL) then FreeAndNil(scriptSQL);
   end;
end;
end.
