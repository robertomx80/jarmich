unit UHiloAcumulados;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,Winapi.Messages,Vcl.Dialogs,system.DateUtils,Utnsnames;

type
     Tconfiguracion=record
          url:string;
          puerto:string;
          archivo:string;
     end;

     TTAcumulados = class(TThread)
     private
     { Private declarations }
          continuar:boolean;
          errormsg:String;


          listacp:TStringList;
          error:string;

          procedure setSitio(cad:String);
     public
          comentario:String;
          mensaje:string;

          url_actividad,
          puerto_actividad,
          carpeta_actividad:String;

          conexiones:TTnsNames;

          url,
          puerto,
          carpeta:String;
          urlfechas:string;

          urlAcumula,
          puertoAcumula,
          carpetaAcumula:String;

          noti_sitio:string;
          check_ip:String;

          mensajeCorto:string;
          mensajeLog:string;
          terminarEjecucion:Boolean;

          //statusb:TStatusbar;

          procedure InformarEstadoEstadoACU;
          procedure listadeconsultas;
          procedure sincronizar;

          property not_sitio:string read noti_sitio write setSitio;


     protected
          //database:TSQLConnection;
           database,
           database2,
           databaseSistema:TSQLConnection;

           th1,
           q1,
           q2,
           q3,
           q4,
           qsistema:TSQLQuery;

          procedure Execute; override;
  end;

     TReg_CP=record
          ID,
          SQL,
          Tabla,
          campos:string;
          Base:string;
          //tipoLlave:string;
     end;

     TLlave=record
         Columna:TstringList;
         Valor:TStringList;
         Tipo:TStringList;
     end;

implementation
uses umain;

procedure TTAcumulados.Execute;
var
     parametros:TStringList;
     miconex:Tidhttp;

     seguir:Boolean;
     timeStamp:String;
     cancelado:Boolean;
     servidor:string;
     dominio:string;
     respuesta:string;
     i:integer;

     continuar:Boolean;

     source:string;

     regCP:Treg_cp;
     MiSql:TStringList;
     MiLlave:TLlave;
     auxCampos:string;

     config:Tconfiguracion;
     fechaJArmich,lafecha,fechaobjetivo,fechabase:Tdate;

     fechaEjecucion:TDatetime;
     //Establecer Servidor
     //Establecer dominio
     primeraEjecucion:Boolean;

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
var
    conex:TIdHTTP;
    parametros:TStringList;
    host,puerto,carpeta:string;

begin

     {
     try
           host:=url_actividad;
           puerto:= puerto_actividad;
           carpeta:=carpeta_actividad;

           host:='http://'+host+':'+puerto+'/'+carpeta+'/notificaConsultap.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=15000;

           try
                parametros.Add('SITIO='+noti_sitio);
                parametros.Add('MENSAJE='+mensaje);
                parametros.Add('AVISO='+aviso);
                conex.Post(host,parametros);
           except
                on e:exception do begin
                     error:='Error al notificar estado al servidor CONSULTAS_PERMANENTES '+e.Message;
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;

     Synchronize(informarEstadoestadoACU);
     }

end;

function notificarFechas(fechaabre,fechacierra:String):Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;

begin
     try
           host:=urlAcumula+':'+puertoacumula+'/'+carpetaacumula+'/registrarFechas.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=2000;

           try
                parametros.Add('SITIO='+noti_sitio);
                parametros.Add('FECHAABRE='+fechaabre);
                parametros.Add('FECHACIERRE='+fechacierra);
                mensaje:=conex.Post(host,parametros);
           except
                on e:exception do begin
                     error:='Error al notificar estado al servidor FECHAS '+e.Message+#13+host;
                end;
           end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestadoACU);

end;

procedure notificarIpPublica;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    aux:string;
    urlcheck:string;
    exito:boolean;
    iplocalizada:string;


begin
     exito:=false;
     aux:=Self.check_ip;
     conex:=TIdHTTP.Create(nil);
     conex.ReadTimeout:=2000;
     try
           repeat
                urlcheck:=Copy(aux,1,Pos('@',aux)-1);
                Delete(aux,1,Pos('@',aux));

                try
                     mensaje:=conex.get(urlcheck);
                     iplocalizada:=mensaje;

                     Synchronize(informarEstadoestadoACU);

                     if iplocalizada<>'' then begin
                          exito:=True;

                          host:=url+'/'+carpeta+'/updateIp.php';
                          parametros:=TStringList.create;
                          parametros.Add('SITIO='+noti_sitio);
                          parametros.Add('IP='+iplocalizada);
                          mensaje:=conex.Post(host,parametros);
                          mensaje:='IP PUBLICA: '+mensaje;
                          Synchronize(informarEstadoestadoACU);
                     end;
                except
                     on e:exception do begin
                          mensaje:='Error Buscando IP publica: '+e.Message;
                          Synchronize(informarEstadoestadoACU);
                          exito:=False;
                          Exit;
                     end;
                end;
           until (exito) or (aux='');
     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestadoACU);

end;

procedure buscarInstruccion;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    aux:string;
    urlcheck:string;
    exito:boolean;
    instruccion:string;


begin
     exito:=false;
     aux:=Self.check_ip;
     conex:=TIdHTTP.Create(nil);
     conex.ReadTimeout:=2000;
     try
          try
               host:=url+'/'+carpeta+'/Instruccion.php';
               parametros:=TStringList.create;
               parametros.Add('SITIO='+noti_sitio);
               mensaje:=conex.Post(host,parametros);
               Synchronize(informarEstadoestadoACU);

          except
            on e:exception do begin
                 mensaje:='Buscando Instruccion';
                 Synchronize(informarEstadoestadoACU);
                 exito:=False;
                 Exit;
            end;

          end;

     finally
          FreeAndNil(parametros);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestadoACU);

end;


begin
     try
          notificarActividad('OK','Iniciando proceso de acumulados');

          mensaje:='Sitio Configurado: '+noti_sitio;
          Synchronize(informarEstadoestadoACU);


          cancelado:=false;
          continuar:=True;
          terminarEjecucion:=false;
          error:='';


          MiLlave.Columna:=TStringList.Create;
          MiLlave.Valor:=TStringList.Create;
          Millave.tipo:=TstringList.Create;

          MiSql:=TStringList.Create;

          try
               if conexiones.obteneryconectar('JARMICH',database) then begin
                    q1:=TSQLQuery.Create(nil);
                    q1.SQLConnection:=database;

                    q2:=TSQLQuery.Create(nil);
                    q2.SQLConnection:=database;

                    q4:=TSQLQuery.Create(nil);
                    q4.SQLConnection:=database;

                    q3:=TSQLQuery.Create(nil);
                    q3.SQLConnection:=database;

                    listacp:=TStringList.Create;

               end
               else begin
                    error:='Error al conectarse a la base JARMICH reintentar en 60 seg.: '+conexiones.error;
                    Synchronize(informarEstadoestadoACU);
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end;
          except
               on e:Exception do begin
                    error:='Error en preparacion de conexiones : '+e.message;
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end;
          end;


          try
               if conexiones.obteneryconectar('SISTEMA',databaseSistema) then begin
                    qSistema:=TSQLQuery.Create(nil);
                    qSistema.SQLConnection:=databaseSistema;
               end
               else begin
                    error:='Error al conectarse a la base SISTEMA reintentar en 60 seg.: '+conexiones.error;
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end;
          except
               on e:Exception do begin
                    error:='Error en preparacion reintentando en 60 segundos: '+e.message;
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end;
          end;

          fechaEjecucion:=Now;

          if continuar then begin
               urlAcumula:=fmain.configuracionJarmich('ACUMULADOS','URL_ACUMULA',True,'http://ramomichelle.com','Url para subir acumulados');
               puertoAcumula:=fmain.configuracionJarmich('ACUMULADOS','PUERTO_ACUMULA',True,'93','Puerto para acumulados');
               carpetaAcumula:=fmain.configuracionJarmich('ACUMULADOS','CARPETA_ACUMULA',True,'jarmich','Carpeta para acumulados');

               mensaje:='Buscando IP publica';
               Synchronize(informarEstadoestadoACU);
               notificarIpPublica;
          end;

          //Fechas de apertura y cierre
          try
               qsistema.Close;
               qsistema.SQL.Clear;
               qsistema.SQL.Add('select min(vent_fecha) MINIMO ,max(vent_fecha) MAXIMO from tventas');
               qsistema.Open;

               notificarFechas(FormatDateTime('yyyy-mm-dd',qsistema.FieldByName('MINIMO').AsDateTime),FormatDateTime('yyyy-mm-dd',qsistema.FieldByName('MAXIMO').AsDateTime));

          except
               on e:exception do begin
                    error:='Error al obtner fechas de apertura y cierre'+e.Message+': '+q1.SQL.Text;
                    notificarActividad('ERROR',error);
               end;
          end;

          try

                                   //Buscar las consultar permanente
                                   q1.Close;
                                   q1.SQL.Clear;
                                   q1.SQL.Add('select current_date fecha from RDB$DATABASE');

                                   try
                                        q1.Open;
                                        fechaobjetivo:=q1.FieldByName('fecha').AsDateTime;
                                        fechaobjetivo:=IncDay(fechaobjetivo,-1);
                                        fechaJArmich:=q1.FieldByName('fecha').AsDateTime;

                                   except
                                        on e:exception do begin
                                             error:='Error al obtner fecha del servidor: '+e.Message+': '+q1.SQL.Text;
                                             continuar:=false;
                                             notificarActividad('ERROR',error);
                                        end;
                                   end;
                                   outputDebugString('Fecha Servidor');

                                   if continuar then begin
                                       //Verificar la fecha de ap cierre
                                       qsistema.Close;
                                       qsistema.SQL.Clear;
                                       qsistema.SQL.Add('Select coalesce(conf_valor,'''') conf_valor from tconfiguracion where conf_master='''+noti_sitio+''' and conf_registro=''FECHA_ACUM''');

                                       try
                                            qsistema.Open;
                                       except
                                             on e:exception do begin
                                                   error:='Error al obtner la configuracion FECHA_ACUM de SISTEMA: '+e.Message+': '+qsistema.SQL.Text;
                                                   continuar:=false;
                                                   notificarActividad('ERROR',error);
                                             end;
                                       end;
                                       outputDebugString('Configuracion SISTEMA');

                                       if continuar then begin

                                             if qsistema.FieldByName('conf_valor').AsString<>'' then begin
                                                   if fechaJarmich > qsistema.FieldByName('conf_valor').AsDateTime then begin
                                                        q1.Close;
                                                        q1.SQL.Clear;
                                                        q1.SQL.Add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION='''+FormatDateTime('yyyy-mm-dd',qsistema.FieldByName('conf_valor').AsDateTime)+'''');
                                                        try
                                                             q1.ExecSQL;
                                                        except
                                                              on e:exception do begin
                                                                    error:='Error al actualizar las fehcas de recalculo de consultas permanentes: '+e.Message+': '+q1.SQL.Text;
                                                                    continuar:=false;
                                                                    notificarActividad('ERROR',error);
                                                              end;
                                                        end;
                                                   end;
                                                   outputDebugString('Update Ultima Ejecucion');

                                                   if continuar then begin
                                                        qSistema.Close;
                                                        qsistema.SQL.Clear;
                                                        qsistema.SQL.Add('UPDATE TCONFIGURACION SET CONF_VALOR='''+formatdatetime('DD/MM/YYYY',fechaJArmich)+''' where conf_master='''+noti_sitio+''' and conf_registro=''FECHA_ACUM''');
                                                        try
                                                             qsistema.ExecSQL;
                                                        except
                                                              on e:exception do begin
                                                                    error:='Error al marcar el registro de la ultima fecha de acumulados: '+e.Message+': '+qsistema.SQL.Text;
                                                                    continuar:=false;
                                                                    notificarActividad('ERROR',error);
                                                              end;
                                                        end;
                                                   end;
                                             end;
                                       end;
                                   end;
                                   outputDebugString('1 IF');

                                   if continuar then begin
                                         q1.Close;
                                         q1.SQL.Clear;
                                         //q1.SQL.Add('select * from TCON_PERMANENTE where cope_ultimaejecucion< '''+formatdatetime('YYYY-MM-DD',now)+''' and COPE_TABLA<>''ESPECIAL'' order by COPE_ORDEN ASC');
                                         q1.SQL.Add('select * from TCON_PERMANENTE where cope_ultimaejecucion < current_date and COPE_TABLA<>''ESPECIAL'' order by COPE_ORDEN ASC');

                                         try
                                              q1.Open;
                                              fechabase:=q1.FieldByName('cope_ultimaejecucion').AsDateTime;
                                         except
                                              on e:exception do begin
                                                   error:='Error al obtner las consultas permanentes: '+e.Message+': '+q1.SQL.Text;
                                                   continuar:=false;
                                              end;
                                         end;
                                   end;
                                   outputDebugString('2 SELECT');

                                   if continuar then begin
                                        listacp.Clear;
                                        while not q1.Eof do begin
                                             listacp.Add(q1.FieldByName('cope_nombre').asString);
                                             q1.Next;
                                        end;
                                        outputDebugString('3 LISTACP');

                                        q1.Close;
                                        q1.Open;

                                        //Hacer hasta que haya conexion
                                        while not q1.Eof do begin
                                            outputDebugString('4 CICLO');
                                            continuar:=True;
                                            regCP.ID:='';
                                            regcp.campos:='';
                                            regCP.SQL:='';
                                            regCP.Tabla:='';
                                            regCP.Base:='';
                                            //regCP.tipoLlave:='';

                                            MiLlave.Columna.Clear;
                                            MiLlave.Valor.Clear;
                                            MiLlave.Tipo.Clear;

                                            MiSql.Clear;

                                             //Primer Paso obtener los datos de la consulta permanente
                                             regcp.ID:=q1.FieldByName('COPE_ID').AsString;
                                             regcp.Base:=q1.FieldByName('COPE_BASED').AsString;

                                             mensaje:='Iniciando ejecucion consulta permanente: '+regcp.ID;
                                             Synchronize(informarEstadoestadoACU);
//                                             notificarActividad('OK','Iniciando consulta '+regcp.ID);

                                             //Obtener la consulta de la consulta permanente
                                             q2.close;
                                             q2.SQL.Clear;
                                             q2.SQL.Add('select * from TCONSULTA_PERMANENTE_DET where COPD_ID='''+regCP.ID+''' order by COPD_ORDEN');

                                             try
                                                  q2.Open;
                                             except
                                                  on e:Exception do begin
                                                       error:='Error en la el detalle de consulta permanente: '+e.Message+' : '+q2.SQL.Text;
                                                       notificarActividad('ERROR',error);
                                                       continuar:=False;
                                                  end;
                                             end;
                                             outputDebugString('6 SELECT');

                                             while (not q2.Eof) and continuar do begin
                                                  outputDebugString('7 CICLO');
                                                  lafecha:=fechabase;
                                                  lafecha:=incday(lafecha,-7);

                                                  regCP.SQL:=q2.FieldByName('COPD_SQL').AsString;
                                                  regCP.campos:=q2.FieldByName('COPD_CAMPOS_CONSULTA').AsString;
                                                  regcp.Tabla:=q2.FieldByName('COPD_TABLA').AsString;

                                                  if conexiones.obteneryconectar(regcp.Base,database2) then begin
                                                  end;

                                                  mensaje:='Procesando :'+q2.FieldByName('COPD_NOMBRE').AsString;
                                                  Synchronize(informarEstadoestadoACU);

                                                  q3.Close;
                                                  q3.SQLConnection:=database2;

                                                  //Construir llave

                                                  MiLlave.Columna.Clear;
                                                  MiLlave.Valor.Clear;
                                                  MiLlave.Tipo.Clear;

                                                  with MiLlave do begin

                                                       q4.Close;
                                                       q4.SQL.Clear;
                                                       q4.SQL.Add('select * from TLLAVE where LLAV_ID='''+regcp.tabla+''' order by LLAV_RENGLON');

                                                       try
                                                            q4.Open;
                                                       except
                                                            on e:exception do begin
                                                                error:='Error al obtener la llave de la tabla '+regcp.Tabla+': '+e.Message+' '+q4.SQL.Text;
                                                                 notificarActividad('ERROR',error);
                                                                 continuar:=false;
                                                            end;
                                                       end;

                                                       while (not q4.eof) and continuar do begin

                                                            Columna.Add(q4.FieldByName('LLAV_CAMPO').AsString);

                                                            if q4.FieldByName('LLAV_TIPOVALOR').AsString='SQL' then begin
                                                                 q3.Close;
                                                                 q3.SQL.Clear;
                                                                 q3.SQL.Add(q4.FieldByName('LLAV_VALOR').AsString);
                                                                 //OutputDebugString(PChar(q3.SQL.Text));

                                                                 try
                                                                      q3.Open;
                                                                 except
                                                                      on e:exception do begin
                                                                           error:='Error al obtener los valores de las llaves: '+e.message+' '+q3.sql.text;
                                                                           notificarActividad('ERROR',error);
                                                                           continuar:=False;
                                                                      end;
                                                                 end;

                                                                 //regCP.tipoLlave:='SQL';


                                                                 valor.Add(q3.Fields[0].AsString);

                                                            end
                                                            else
                                                            if q4.FieldByName('LLAV_TIPOVALOR').AsString='VALOR' then begin
                                                                 valor.Add(q4.FieldByName('LLAV_VALOR').AsString);
                                                                 //regCP.tipoLlave:='VALOR';
                                                            end
                                                            else
                                                            if (q4.FieldByName('LLAV_TIPOVALOR').AsString='CAMPO') and
                                                               (q4.FieldByName('LLAV_TIPOVALOR').AsString='SITIO') and
                                                               (q4.FieldByName('LLAV_TIPOVALOR').AsString='FECHA')   then begin
                                                                 valor.Add(q4.FieldByName('LLAV_CAMPO').AsString);
                                                                 //regCP.tipoLlave:='CAMPO';
                                                            end;

                                                            Tipo.Add(q4.FieldByName('LLAV_TIPOVALOR').AsString);

                                                            q4.Next;
                                                       end;
                                                  end;
                                                  {ShowMessage(MiLlave.Columna.Text);
                                                  ShowMessage(MiLlave.Valor.Text);
                                                  ShowMessage(MiLlave.Tipo.Text);
                                                  ShowMessage(IntToStr(MiLlave.Columna.Count));}

                                                  if continuar then begin

                                                        while lafecha <= fechaobjetivo do begin
                                                              q3.Close;
                                                              q3.SQL.Clear;
                                                              //q3.ParamCheck:=True;
                                                              q3.sql.Add(regCP.SQL);

                                                              //Parametro fecha
                                                              if pos(':fecha',q3.SQL.Text)>1 then begin
                                                                   q3.Params.Clear;
                                                                   q3.Params.ParseSQL(q3.SQL.Text,true);
                                                                   q3.ParamByName('fecha').asString:=formatdatetime('yyyy-mm-dd',lafecha);

                                                              end;

                                                              try
                                                                   q3.Open;
                                                                   q3.First;

                                                                   //Consulta vcia, inicializar
                                                                   if q3.IsEmpty and (regcp.campos<>'') then begin

                                                                        MiSql.Clear;
                                                                        MiSql.Add('UPDATE OR INSERT INTO');

                                                                        //Tabla
                                                                        MiSql.Add(regCP.Tabla);

                                                                        //Columnas
                                                                        MiSql.Add('(');

                                                                        //Columnas de la llave
                                                                        i:=0;
                                                                        while i <= MiLlave.Columna.Count-1 do begin
                                                                             if (MiLlave.Tipo[i]<>'CAMPO')  then begin
                                                                                  MiSql.Add(MiLlave.columna[i]+',');
                                                                             end;
                                                                             Inc(i);
                                                                        end;

                                                                        //Columnas de las consulta
                                                                        MiSql.Add(regCP.campos);

                                                                        MiSql.Add(')');

                                                                        //Valores
                                                                        MiSql.Add('Values (');

                                                                        //Llave
                                                                        i:=0;
                                                                        while i <= MiLlave.Columna.Count-1 do begin
                                                                             if MiLlave.tipo[i]='SITIO' then begin
                                                                                  MiSql.Add(''''+noti_sitio+''',')
                                                                             end
                                                                             else
                                                                             if MiLlave.tipo[i]='FECHA' then begin
                                                                                  MiSql.Add(''''+FormatDateTime('YYYY-MM-DD',lafecha)+''',')
                                                                             end
                                                                             else
                                                                             if (MiLlave.tipo[i]<>'CAMPO') then begin
                                                                                  MiSql.Add(''''+MiLlave.Valor[i]+''',');
                                                                             end;

                                                                             Inc(i);
                                                                        end;

                                                                        //Consulta
                                                                        //q3.First;
                                                                        auxCampos:=regCP.campos;
                                                                        while auxCampos<>'' do begin
                                                                             if Pos(',',auxcampos)>0 then begin
                                                                                  MiSql.Add('''0'',');
                                                                                  Delete(auxcampos,1,Pos(',',auxCampos));
                                                                             end
                                                                             else begin
                                                                                  MiSql.Add('''0''');
                                                                                  auxcampos:='';
                                                                             end;
                                                                        end;

                                                                        MiSql.Add(')');

                                                                        //Matching
                                                                        MiSql.Add('MATCHING (');

                                                                        i:=0;
                                                                        while i <= MiLlave.Columna.Count-1 do begin
                                                                             MiSql.Add(MiLlave.columna[i]);

                                                                             if i+1<= MiLlave.Columna.Count-1 then
                                                                                  MiSql.Add(',');

                                                                             Inc(i);
                                                                        end;

                                                                        MiSql.Add(')');

                                                                        q4.close;
                                                                        q4.sql.clear;
                                                                        q4.sql.add(MiSql.Text);

                                                                        try
                                                                             //q4.SQL.SaveToFile('consulta.txt');
                                                                             q4.ExecSQL;
                                                                        except
                                                                             on e:exception do begin
                                                                                  error:='ECP005: Error en consulta permanente: '+e.Message+' '+q4.SQL.Text;
                                                                                         notificarActividad('ERROR',error);
                                                                                         Synchronize(informarEstadoestadoACU);
                                                                                         continuar:=false;
                                                                             end;
                                                                        end;
                                                                   end
                                                                   else begin
                                                                         //Procesar todos los registros de la consulta origen
                                                                         //repeat
                                                                         while (not q3.eof) and continuar do begin
                                                                               MiSql.Clear;

                                                                               MiSql.Add('UPDATE OR INSERT INTO');

                                                                               //Tabla
                                                                               MiSql.Add(regCP.Tabla);

                                                                               //Columnas
                                                                               MiSql.Add('(');

                                                                               //Columnas de la llave
                                                                               i:=0;
                                                                               while i <= MiLlave.Columna.Count-1 do begin
                                                                                    if (MiLlave.Tipo[i]<>'CAMPO') {or
                                                                                       {(MiLlave.Tipo[i]<>'SITIO') or
                                                                                       (MiLlave.Tipo[i]<>'FECHA') } then begin
                                                                                         MiSql.Add(MiLlave.columna[i]+',');
                                                                                    end;
                                                                                    Inc(i);
                                                                               end;

                                                                               //Columnas de las consulta
                                                                               i:=0;
                                                                               while i <= q3.FieldCount-1 do begin
                                                                                    outputDebugString(PChar(q3.Fields[i].FieldName));
                                                                                    MiSql.Add(q3.Fields[i].FieldName);

                                                                                    if i+1 <= q3.FieldCount-1 then
                                                                                        MiSql.Add(',');

                                                                                    Inc(i);
                                                                               end;

                                                                               MiSql.Add(')');

                                                                               //Valores
                                                                               MiSql.Add('Values (');

                                                                               //Llave
                                                                               i:=0;
                                                                               while i <= MiLlave.Columna.Count-1 do begin
                                                                                    if MiLlave.tipo[i]='SITIO' then begin
                                                                                         MiSql.Add(''''+noti_sitio+''',')
                                                                                    end
                                                                                    else
                                                                                    if MiLlave.tipo[i]='FECHA' then begin
                                                                                          MiSql.Add(''''+FormatDateTime('YYYY-MM-DD',lafecha)+''',')
                                                                                    end
                                                                                    else
                                                                                    if (MiLlave.tipo[i]<>'CAMPO') then begin
                                                                                         MiSql.Add(''''+MiLlave.Valor[i]+''',');
                                                                                    end;

                                                                                    Inc(i);
                                                                               end;

                                                                               //Consulta
                                                                               //q3.First;
                                                                               i:=0;

                                                                               while i <= q3.fieldcount-1 do begin
                                                                                    MiSql.Add(''''+q3.Fields[i].AsString+'''');

                                                                                    if i+1<=q3.FieldCount-1 then
                                                                                         MiSql.Add(',');

                                                                                    Inc(i);
                                                                               end;

                                                                               MiSql.Add(')');

                                                                               //Matching
                                                                               MiSql.Add('MATCHING (');

                                                                               i:=0;
                                                                               while i <= MiLlave.Columna.Count-1 do begin
                                                                                    MiSql.Add(MiLlave.columna[i]);

                                                                                    if i+1<= MiLlave.Columna.Count-1 then
                                                                                         MiSql.Add(',');

                                                                                    Inc(i);
                                                                               end;

                                                                               MiSql.Add(')');

                                                                               q4.close;
                                                                               q4.sql.clear;
                                                                               q4.sql.add(MiSql.Text);

                                                                               {q4.Params.ParseSQL(q3.SQL.Text,true);
                                                                               q4.ParamByName('fecha').AsString:=formatdatetime('yyyy-mm-dd',lafecha);}

                                                                               //ShowMessage(Misql.text);

                                                                               try
                                                                                    //q4.SQL.SaveToFile('consulta.txt');
                                                                                    q4.ExecSQL;
                                                                               except
                                                                                    on e:exception do begin
                                                                                         error:='ECP005: Error en consulta permanente: '+e.Message+' '+q4.SQL.Text;
                                                                                         notificarActividad('ERROR',error);
                                                                                         Synchronize(informarEstadoestadoACU);
                                                                                         continuar:=false;
                                                                                    end;
                                                                               end;

                                                                               q3.Next;
                                                                         end;
                                                                        // FreeAndNil(MiSql);
                                                                   end;
                                                              except
                                                                   on e:exception do  begin
                                                                        error:='Error al ejecutar la consulta: '+e.Message+ ' '+q3.SQL.Text;
                                                                        notificarActividad('ERROR',error);
                                                                        Synchronize(informarEstadoestadoACU);
                                                                        continuar:=False;
                                                                        //showmessage(error);
                                                                   end;
                                                              end;

                                                              if not continuar then begin
                                                                   Break;
                                                              end;

                                                              lafecha:=IncDay(lafecha,1);
                                                        end;
                                                  end;

                                                  q2.Next;
                                                  outputDebugString('8 ITERACCION');
                                             end;
                                             outputDebugString('9 FIN CICLO');

                                             if continuar then begin
                                                   mensaje:='Termina ejecucion consulta permanente: '+regcp.ID;
                                                   Synchronize(informarEstadoestadoACU);

                                                   q2.close;
                                                   q2.sql.clear;
                                                   q2.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION=CAST(CURRENT_TIMESTAMP AS DATE)');
                                                   q2.sql.add('where COPE_ID='''+regCp.ID+'''');
                                                   q2.ExecSQL;
                                             end;

                                             q2.Close;
                                             q4.Close;
                                             q3.Close;

                                             outputDebugString('6 NEXT');
                                             q1.Next;
                                        end;
                                        outputDebugString('3a No entra ciclo');

                                   end;

                                   q1.Close;

                                   notificarActividad('OK','Esperando 1 hora');
                                   outputDebugString('OK ESPERANDO 1 HORA');

                             except
                                  on e:Exception do begin
                                       error:='Error en el procedo de consultas permantentes, esperando 1 hora : '+e.Message;
                                       notificarActividad('ERROR',error)
                                  end;
                             end;

                             mensaje:='Esperando 1 hora';
                             Synchronize(informarEstadoestadoACU);
                             mensaje:='Iniciando sincronizacion';
                             Synchronize(informarEstadoestadoACU);
                             SYNCHRONIZE(sincronizar);
                             outputDebugString('Sleep');

                             //Sleep(300000);
                             fechaEjecucion:=Now;


           except
                on e:EXception do begin
                    error:='Error no controlado en la ejecucion del hilo de consultas permanentes: '+e.Message;
                    notificarActividad('ERROR',error);
                end;
           end;

           Synchronize(informarEstadoestadoACU);

           FreeAndNil(listacp);

           database.Close;
           database.CloseDataSets;

           q1.Close;
           FreeAndNil(database);
           FreeAndNil(q1);

           qsistema.close;
           freeandnil(qsistema);

           databasesistema.close;
           databasesistema.closedataSets;
           freeandnil(databasesistema);
           outputDebugString('Fin Hilo');

          Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );

end;

procedure TTAcumulados.informarEstadoestadoACU;
begin
     if Fmain.memAcumulados.Lines.Count>1000 then
           Fmain.memAcumulados.Clear;

     if ERROR<>'' then begin
          fmain.memAcumulados.Lines.Add(error);
          Fmain.memAcumulados.Lines.Add(formatdatetime('hh:mm:ss',now)+' - ***********************');
          error:='';
     end;

     if mensaje<>'' then begin
          fmain.memAcumulados.Lines.Add(mensaje);
          Fmain.memAcumulados.Lines.Add(formatdatetime('hh:mm:ss',now)+'- -***********************');
          mensaje:='';
     end;

end;

procedure TTAcumulados.listadeconsultas;
var
   i:integer;

begin

     fmain.memAcumulados.lines.add('Consultas permanentes');
     for i:=0 to listacp.Count-1 do begin
          fmain.memAcumulados.lines.add(listacp[i]);
     end;
     fmain.memAcumulados.lines.add(formatdatetime('hh:mm:ss',now)+' - **********************************');
end;

procedure TTAcumulados.setSitio(cad:String);
begin
     noti_sitio:=cad;
end;

procedure TTAcumulados.sincronizar;
begin

     //Activar hilo de sincronizacion
     fmain.setConfiguracionJarmich('SINCRO','ACTIVO',true,'SI','El hilo se puede lanzar');
end;

end.
