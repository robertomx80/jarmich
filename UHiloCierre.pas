unit UHiloCierre;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,Winapi.Messages,Vcl.Dialogs,system.DateUtils,UTNSNames;

type
     Tconfiguracion=record
          url:string;
          puerto:string;
          archivo:string;
     end;

     TTProcesosCierre = class(TThread)
     private
     { Private declarations }
          continuar:boolean;
          errormsg:String;
          terminarEjecucion:Boolean;

          error:string;

          procedure setSitio(cad:String);

     public
          comentario:String;
          mensaje:string;

          conexiones:TTnsnames;

          url,
          puerto,
          carpeta:String;

          noti_sitio:string;

          mensajeCorto:string;
          mensajeLog:string;
          realizarProspeccion:Boolean;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;
          function recalcularProspeccion(fechaPros:TDate):Boolean;
          function subirProspeccion(fechaPros:TDate):Boolean;

          property not_sitio:string read noti_sitio write setSitio;
          function notificarActividad(mensaje,aviso:String):Boolean;
          function crearNotificacion(APP,Mensaje,Titulo,Tipo,Permiso:string):Boolean;
          function buscarConfiguracion(master,registro:String):String;


     protected
          //database:TSQLConnection;
           database,
           databaseS,
           databaseBD:TSQLConnection;

           th1,
           q1,
           qS:TSQLQuery;

          procedure Execute; override;
  end;


implementation
uses umain;

function TTProcesosCierre.buscarConfiguracion(master, registro: String): String;
var
   q1:TSQLQuery;

begin
     q1:=TSQLQuery.Create(nil);
     q1.SQLConnection:=qs.SQLConnection;

     q1.close;
     q1.sql.Clear;
     q1.sql.Add('Select conf_valor from tconfiguracion where conf_master='''+master+''' and conf_registro='''+registro+'''');

     try
          q1.Open;
     except
          on e:exception do begin
                error:='Error al obtener la configuracion: '+e.message+' '+q1.SQL.Text;
                notificarActividad('ERROR',error);
          end;

     end;

     Result:=q1.fieldbyname('conf_Valor').AsString;

     q1.Close;
     FreeAndNil(q1);
end;

function TTProcesosCierre.crearNotificacion(APP, Mensaje, Titulo, Tipo,
  Permiso: string): Boolean;
var
     qryNotificacion: TSQLQuery;
begin
     Delete(Mensaje,1001,Length(Mensaje));//Los Mensajes de Notificacion no deben exederce de 1000 caracteres
     Delete(Titulo,101,Length(Titulo));//Los Titulos de Notificacion no deben exederce de 100 caracteres
     qryNotificacion:=TSQLQuery.Create(nil);
     qryNotificacion.SQLConnection:=databaseBD;


     qryNotificacion.Close;qryNotificacion.SQL.Clear;
     qryNotificacion.SQL.Add('insert into KNOTIFICACION '+
                    '(KNO_ID,KNO_SITIO,KNO_APP,KNO_MODULO,KNO_MENSAJE,KNO_TITULO,KNO_TIPO,KNO_PERMISO,USERMODIF,IDMODIF) '+
                    ' values ((select coalesce(max(KNO_ID),0)+1 KNO_ID from KNOTIFICACION ),'''+noti_sitio+''','''+APP+''','''+UpperCase('SUBIR PROSP')+''','''+Mensaje+''','''+Titulo+''','''+Tipo+''','''+Permiso+''','''+noti_sitio+''',(select * from TRAERCONSECUTIVO(''KNOTIFICAD'',''KNOTIFICACION'')))');
     try
        qryNotificacion.ExecSQL;
     except
           On e : Exception do begin
                error:='Error al crear la notificacion: '+e.message+' '+qryNotificacion.SQL.Text;
                notificarActividad('ERROR',error);
           end
     end;
     qryNotificacion.Close;qryNotificacion.SQL.Clear;
     qryNotificacion.Destroy
end;

procedure TTProcesosCierre.Execute;
var
     miconex:Tidhttp;

     seguir:Boolean;
     timeStamp:String;
     cancelado:Boolean;
     servidor:string;
     dominio:string;
     respuesta:string;
     i:integer;

     continuar:Boolean;

     config:Tconfiguracion;
     lafecha,fechaobjetivo,fechabase:Tdate;

     //Establecer Servidor
     //Establecer dominio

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

begin
     try
           mensaje:='Iniciando procesos de Cierre de tienda';
           synchronize(informarEstadoEstado);

           notificarActividad('OK',mensaje);

           mensaje:='Sitio: '+noti_sitio;
           synchronize(informarEstadoEstado);

           cancelado:=false;
           continuar:=True;
           error:='';

           try
               if conexiones.obteneryconectar('JARMICH',database) then begin
                    q1:=TSQLQuery.Create(nil);
                    q1.SQLConnection:=database;

               end
               else begin
                    error:='Error al conectarse a la base JARMICH reintentar en 60 seg.: '+conexiones.error;
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end
           except
               on e:Exception do begin
                    error:='Error en preparacion reintentando en 60 segundos: '+e.message;
                    notificarActividad('ERROR',error);
                    continuar:=false;
               end;
           end;

           try
               if conexiones.obteneryconectar('SISTEMA',databaseS) then begin
                    qs:=TSQLQuery.Create(nil);
                    qs.SQLConnection:=databaseS;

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


           try
               if conexiones.obteneryconectar('KEY',databaseBD) then begin
               end
               else begin
                    error:='Error al conectarse a la base KEY reintentar en 60 seg.: '+conexiones.error;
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


         try
               continuar:=True;

               //Buscar las consultar permanente
               q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('select current_date fecha from RDB$DATABASE');

               try
                    q1.Open;
                    fechaobjetivo:=q1.FieldByName('fecha').AsDateTime;
                    fechaobjetivo:=IncDay(fechaobjetivo,-1);

               except
                    on e:exception do begin
                         error:='Error al obtner fecha del servidor: '+e.Message+': '+q1.SQL.Text;
                         continuar:=false;
                    end;
               end;

               //Reclaular Prospeccion
               if realizarProspeccion then begin
                    if continuar then begin
                         q1.Close;
                         q1.SQL.Clear;
                         q1.SQL.Add('select cope_ultimaejecucion  from TCON_PERMANENTE where cope_ID=''PROSPECCION'' and cope_ultimaejecucion< '''+formatdatetime('YYYY-MM-DD',now)+'''');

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

                             continuar:=recalcularProspeccion(fechabase);

                             fechabase:=IncDay(fechabase,1);
                        end;

                        if continuar then begin
                             q1.close;
                             q1.sql.clear;
                             q1.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION=CAST(CURRENT_TIMESTAMP AS DATE)');
                             q1.sql.add('where COPE_ID=''PROSPECCION''');
                             q1.ExecSQL;
                        end;
                   end;
                   //Reclaular Prospeccion

                   //Subir Prospeccion
                   continuar:=True;
                   if continuar then begin
                         q1.Close;
                         q1.SQL.Clear;
                         q1.SQL.Add('select * from TCON_PERMANENTE where cope_ID=''SUBIRPROSP'' and cope_ultimaejecucion< '''+formatdatetime('YYYY-MM-DD',now)+'''');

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

                             continuar:=subirProspeccion(fechabase);

                             fechabase:=IncDay(fechabase,1);
                        end;

                        if continuar then begin
                             q1.close;
                             q1.sql.clear;
                             q1.sql.add('UPDATE TCON_PERMANENTE SET COPE_ULTIMAEJECUCION=CAST(CURRENT_TIMESTAMP AS DATE)');
                             q1.sql.add('where COPE_ID=''SUBIRPROSP''');
                             q1.ExecSQL;
                        end;
                   end;
                   //Subir Prospeccion
               end;

               if continuar then begin
                         mensaje:='Termina ejecucion de procesos de cierre de tienda';
                         Synchronize(informarEstadoestado);
               end;

               q1.Close;

               notificarActividad('OK','Esperando 1 hora')

         except
              on e:Exception do begin
                   error:='Error en el procedo de consultas permantentes, esperando 1 hora : '+e.Message;
                   notificarActividad('ERROR',error)
              end;
         end;

         mensaje:='Esperando 1 hora';
         Synchronize(informarEstadoestado);
         

     except
          on e:EXception do begin
              error:='Error no controlado en la ejecucion del hilo de consultas permanentes: '+e.Message;
              notificarActividad('ERROR',error);
          end;
     end;

     Synchronize(informarEstadoestado);

     database.Close;
     database.CloseDataSets;

     databaseS.Close;
     databaseS.CloseDataSets;

     databaseBD.Close;
     databaseBD.CloseDataSets;

     q1.Close;
     FreeAndNil(database);
     FreeAndNil(q1);

     qs.Close;
     FreeAndNil(qs);

     Synchronize(nil,procedure
                    begin
                         fmain.AddLogMain('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );

end;

procedure TTProcesosCierre.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoCierre.Lines.Count > 1000 then
      Fmain.memoCierre.Clear;

    if localError <> '' then begin
      fmain.memoCierre.Lines.Add(localError);
      Fmain.memoCierre.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoCierre.Lines.Add(localMensaje);
      Fmain.memoCierre.Lines.Add(formatdatetime('hh:mm:ss', now) + '- -***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;


function TTProcesosCierre.notificarActividad(mensaje, aviso: String): Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;

begin
     try
           host:='http://'+url+':'+puerto+'/'+carpeta+'/notificaCierre.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=2000;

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
     Synchronize(informarEstadoestado);

end;

function TTProcesosCierre.recalcularProspeccion(fechaPros:TDate):Boolean;
var

    zona,sitio:sTRING;

    q1,qs:TsqlQuery;


    diferencia,personal:Integer;
    repartir:Integer;
    conteo:integer;
    lafecha,lahora:string;
    horas,
    vendedores:TStringList;
    i,j:integer;
    continuar:Boolean;
    seguir:Boolean;
    intentos:integer;
    prospectandoMs:integer;
    database,
    databasej:TsqlConnection;

    TD:TTransactionDesc;

begin
     try
          seguir:=True;
          continuar:=true;

          if conexiones.obteneryconectar('SISTEMA',database) then begin
               qs:=TSQLQuery.Create(nil);
               qs.sqlconnection:=database;
          end;

          if conexiones.obteneryconectar('JARMICH',databasej) then begin
               q1:=TSQLQuery.Create(nil);
               q1.sqlconnection:=databasej;
          end;


          mensaje:='Iniciando Prospeccion de: '+formatdatetime('DD/MM/YYYY',fechaPros);
          synchronize(informarEstadoEstado);

          sitio:=noti_sitio;

          // Bloquear prospeccion mientras el contador prospecta (CP_PUEDE_PROSP = 'NO')
          try
               qs.Close;
               qs.SQL.Clear;
               qs.SQL.Add('update tconfiguracion set  conf_valor=''NO'' where conf_registro=''CP_PUEDE_PROSP''');
               qs.ExecSQL;
          except
               on e:exception do begin
                    continuar:=false;
                    Error:='Error al deshabilitar CP_PUEDE_PROSP: '+e.message+' : '+qS.SQL.text;
                    notificarActividad('ERROR',error);
               end;
          end;

          lafecha:=FormatDateTime('yyyy-mm-dd',fechaPros);

          qS.close;
          qS.sql.clear;
          qS.sql.Add('select distinct(extract(hour from vent_fecha)) hora from tventas where cast(vent_fecha as date)='''+lafecha+''' order by extract(hour from vent_fecha)');

          try
               qS.open;

               horas:=TStringList.Create;

               while not qS.Eof do begin
                    horas.Add(FormatDateTime('hh:00:00',StrToTime(qS.FieldByName('hora').AsString)));
                    qS.Next;
               end;

          except
               on e:exception do begin
                    continuar:=false;
                    Error:='Error al obtener la lista de hora de venta: '+e.message+' : '+qS.SQL.text;
                    notificarActividad('ERROR',error);
               end;
          end;

          if continuar and (horas.Count >0) then begin
               try
                    qS.Close;
                    qS.sql.Clear;
                    qS.sql.Add('select conf_valor from tconfiguracion where conf_registro=''ZONA_LOCAL''');
                    qS.Open;
                    zona:=qS.fieldbyname('conf_valor').AsString;
               except
                    on e:exception do begin
                         continuar:=false;
                         Error:='Error al obtener la configuracion de ZONA_LOCAL: '+e.message+' : '+qS.SQL.text;
                         notificarActividad('ERROR',error);
                    end;
               end;

               //Iniciar Transaccion
               if continuar and (not qS.SQLCONNECTION.InTransaction) then begin
                    TD.TransactionID:=1;
                    TD.IsolationLevel:=xilREADCOMMITTED;
                    qS.SQLCONNECTION.StartTransaction(TD);

                    //Por cada hora no cerrada hacer
                    for i:=0 to horas.Count-1 do begin
                         //La hora actual por ser cerrada
                         lahora:=horas[i];

                         //Eliminar la informacion completa de la hora em TMARKETING
                         qS.close;
                         qS.sql.clear;
                         qS.sql.add('delete from tmarketing where mark_fecha='''+lafecha+''' and mark_hora='''+lahora+'''');
                         try
                              qS.execSQL;
                         except
                              on e:exception do begin
                                   continuar:=false;
                                   Error:='Error al eliminr de TMARKETING: '+e.message+' : '+qS.SQL.text;
                                   notificarActividad('ERROR',error);
                              end;
                         end;

                         //Calcular Prospectos y Clientes Ticketsc Generados contra Tickets Cobrados
                         if continuar then begin
                              qS.close;
                              qS.sql.Clear;
                              qS.close;
                              qS.sql.Clear;
                              qS.sql.Add('insert into tmarketing (mark_zona,mark_sitio,mark_vendedor,mark_fecha,mark_hora,mark_prospectos,mark_clientes,mark_monto)');
                              qS.sql.Add('select ''' + zona + ''',''' + sitio + ''',');
                              qS.SQL.Add('scob_vendedor,');
                              qS.SQL.Add('''' + lafecha + ''',');
                              qS.SQL.Add('''' + lahora + ''',');
                              qS.SQL.Add('count(distinct(sdco_ncobros))Pr,');
                              qS.SQL.Add('count(distinct(sdco_ncobros))Cl,');
                              qS.SQL.Add('sum(sdco_cantidad*(sdco_precio-sdco_descuento))');
                              qS.SQL.Add('from tscobros left outer join tsdcobros on scob_ncobros=sdco_ncobros');
                              qS.SQL.Add('where cast(scob_fecha as date)=''' + lafecha + '''');
                              qS.sql.add('and extract(hour from scob_fecha)=''' + formatdatetime('hh', strtotime(lahora)) + ''' and sdco_pagado<>0');
                              qS.SQL.add('group by scob_vendedor,extract(hour from scob_fecha)');
                              qS.SQL.Add('order by scob_vendedor,extract(hour from scob_fecha)');

                              try
                                   //q2.sql.savetofile('C:\paso\lahora.txt');
                                   qS.ExecSQL;
                              except
                                   on e:exception do begin
                                         continuar:=false;
                                         Error:='Error al recalcular la prospeccion: '+e.message+' : '+qS.SQL.text;
                                         notificarActividad('ERROR',error);
                                   end;
                              end;
                         end;

                         // Obtener el total de entradas desde TCONTEO_DATA (JARMICH)
                         if continuar then begin
                              q1.Close;
                              q1.SQL.Clear;
                              q1.SQL.Add('select coalesce(CTDT_ENTRAN_TOTAL,0) DIF from TCONTEO_DATA');
                              q1.SQL.Add('where CTDT_FECHA='''+lafecha+'''');
                              q1.SQL.Add('and CTDT_HORA='''+lahora+'''');

                              try
                                   q1.Open;
                              except
                                   on e:exception do begin
                                         continuar:=false;
                                         Error:='Error al obtener el conteo de TCONTEO_DATA: '+e.message+' : '+q1.SQL.text;
                                         notificarActividad('ERROR',error);
                                   end;
                              end;
                         end;

                         if continuar then begin
                              diferencia:=0;
                              personal:=0;
                              repartir:=0;

                              diferencia:=q1.FieldByName('dif').AsInteger;

                              //Si hay diferencia para distriuir entonces
                              if diferencia>0 then begin
                                   //Obtener la lista de vendedoras
                                   qS.Close;
                                   qS.sql.clear;
                                   qS.Close;
                                   qS.sql.clear;
                                   qS.sql.add('select distinct(scob_vendedor) vendedor ');
                                   qS.SQL.Add('from  tsdcobros left outer join tscobros on');
                                   qS.SQL.Add('scob_ncobros=sdco_ncobros');
                                   qS.SQL.Add('where cast(scob_fecha as date)=''' + lafecha + ''' and extract(hour from scob_fecha)=''' + formatdatetime('hh', strtotime(lahora)) + '''');
                                   qS.SQL.Add('and scob_vendedor <> (select conf_valor from tconfiguracion where conf_registro=''VENDEDOR_MICHELLE'') and sdco_pagado<>0');
                                   try
                                        //qS.sql.savetofile('c:\paso\cobros.txt');
                                        qS.open;
                                        vendedores:=TStringList.Create;
                                        while not qS.eof do begin
                                             vendedores.Add(qS.FieldByName('vendedor').AsString);
                                             qS.Next;
                                        end;
                                   except
                                        on e:exception do begin
                                             continuar:=false;
                                             Error:='Error al obtener la lista de vendedoras: '+e.message+' : '+qS.SQL.text;
                                             notificarActividad('ERROR',error);
                                        end;
                                   end;

                                   if continuar and (not qS.IsEmpty)then begin
                                        personal:=vendedores.Count;

                                        //Cuantos prospectos les corresponde a cada vendedor
                                        repartir:=diferencia div personal;

                                        //Sobrante
                                        conteo:=diferencia-(repartir*personal);

                                        //Si hay para reprtir
                                        if repartir >0 then begin
                                             // Asignar el conteo fijo a cada vendedora (establecer valor)
                                             for j:=0 to vendedores.Count-1 do begin
                                                  qS.close;
                                                  qS.sql.clear;
                                                  qS.sql.Add('update tmarketing set mark_prospectos='+IntToStr(repartir));
                                                  qS.sql.Add('where mark_fecha='''+lafecha+''' and mark_hora='''+lahora+'''');
                                                  qS.sql.Add('and mark_vendedor='''+vendedores[j]+'''');

                                                  try
                                                       qS.execSQL;
                                                  except
                                                       on e:exception do begin
                                                            continuar:=false;
                                                            Error:='Error al repartir la diferencia de prospectos: '+e.message+' : '+qS.SQL.text;
                                                            notificarActividad('ERROR',error);
                                                       end;
                                                  end;
                                             end;

                                             if not continuar then
                                                  Break;
                                        end;

                                        if continuar then begin
                                             //Si hay  sobrante
                                             j:=0;
                                             while (conteo > 0) and continuar  do begin
                                                  //Repartirlos de a 1 hasta que se acaben
                                                  qS.close;
                                                  qS.sql.clear;
                                                  qS.sql.Add('update tmarketing set mark_prospectos=mark_prospectos+1');
                                                  qS.sql.Add('where mark_fecha='''+lafecha+''' and mark_hora='''+lahora+'''');
                                                  qS.sql.Add('and mark_vendedor='''+vendedores[j]+'''');
                                                  try
                                                       qS.execSQL;
                                                  except
                                                       on e:exception do begin
                                                            continuar:=false;
                                                            Error:='Error al distribuir los prospectos restantes: '+e.message+' : '+qS.SQL.text;
                                                            notificarActividad('ERROR',error);
                                                       end;
                                                  end;
                                                  Inc(j);
                                                  if j>vendedores.Count then
                                                       j:=0;

                                                  Dec(conteo);
                                             end;
                                        end;
                                   end;

                                   if continuar then begin
                                        qS.Close;
                                        qS.SQL.Clear;
                                        qS.SQL.Add('update tvigilante set vigi_cerrada=''SI'' where vigi_fecha='''+lafecha+''' and vigi_hora='''+lahora+'''');

                                        try
                                             qS.ExecSQL;
                                        except
                                             on e:exception do begin
                                                  continuar:=false;
                                                  Error:='Error : al marcar la hora como cerrada'+e.message+' : '+qS.SQL.text;
                                                  notificarActividad('ERROR',error);
                                             end;
                                        end;
                                   end
                              end;
                         end;

                         if not continuar then
                              Break;
                    end;

                    if continuar then begin
                         qS.SQLCONNECTION.Commit(TD);
                         mensaje:='Procedimiento de recalcular prospeccion terminado';
                         notificarActividad('OK',mensaje);
                    end
                    else begin
                         qS.SQLCONNECTION.Rollback(TD);
                    end;

               end;
          end;



     finally
          // Rehabilitar prospeccion (CP_PUEDE_PROSP = 'SI')
          try
               qS.close;
               qS.sql.clear;
               qS.sql.add('update tconfiguracion set  conf_valor=''SI'' where conf_registro=''CP_PUEDE_PROSP''');
               qS.ExecSQL;
          except
               on e:exception do begin
                    Error:='Error al habilitar CP_PUEDE_PROSP: '+e.message+' : '+qS.SQL.text;
                    notificarActividad('ERROR',error);
               end;
          end;


          if Assigned(horas) then
               FreeAndNil(horas);

          if Assigned(database) then begin
               database.Close;
               FreeAndNil(database);
          end;

          if Assigned(qs) then
               FreeAndNil(qs);

          if Assigned(vendedores) then
               FreeAndNil(vendedores);

     end;

     Result:=continuar;

end;

procedure TTProcesosCierre.setSitio(cad:String);
begin
     noti_sitio:=cad;
end;


function TTProcesosCierre.subirProspeccion(fechaPros: TDate): Boolean;
var
    qconteo,q:TSQLQuery;
    conexion:TIdHTTP;

    prospectos,
    clientes:integer;
    ticketProm,
    vtaefectivo,
    vtatarjeta,pagomon:string;
    fecha:Tdate;
    hora:TTime;
    sitio,url,respuesta:String;

    parametros:TStringList;

    exito,errorSubir:Integer;

    seguir:Boolean;
    intentos:integer;
    mensajeLog:string;

    mostrarmensaje:Boolean;

begin
     seguir:=true;
     mensaje:='Subiendo Prospeccion de: '+formatdatetime('DD/MM/YYYY',fechaPros);
     synchronize(informarEstadoEstado);

     try
          try
               exito:=0;
               errorSubir:=0;

               q:=TSQLQuery.Create(nil);
               q.SQLConnection:=qs.SQLConnection;

               qconteo:=TSQLQuery.Create(nil);
               qconteo.SQLConnection:=qs.SQLConnection;

               q.close;
               q.sql.clear;
               q.sql.add('update tconfiguracion set  conf_valor=''S'' where conf_registro=''BANDERA_CONTADOR''');

               try
                    q.ExecSQL;
               except
                    on e:Exception do begin
                         seguir:=false;
                         Error:='Error al obtener la configuracion de la variable de prospeccion: '+e.message+' : '+q.SQL.text;
                         notificarActividad('ERROR',error);
                    end;
               end;

               Sleep(15000);

               seguir:=True;

               q.close;
               q.sql.clear;
               q.SQL.Add('update tvigilante set vigi_sitio=(select conf_valor from tconfiguracion where conf_registro=''SITIO_LOCAL'')  where VIGI_SITIO=''''');
               try
                    q.ExecSQL;
               except
                    on e:Exception do begin
                         seguir:=false;
                         Error:='Error al actualizar el sitio del conteo: '+e.message+' : '+q.SQL.text;
                         notificarActividad('ERROR',error);

                           mensajeLog:='Error al obtener Actualizar el sitio del conteo: '+#13+e.message+#13+#13+'Sentencia SQL: '+#13+q.sql.Text;

                      end;
               end;

               if seguir then begin
                    {
                    q.close;
                    q.sql.clear;
                    //q.SQL.Add('select count(*) from tvigilante where VIGI_SUBIRSERV =''NO''');
                    q.SQL.Add('select count(*) from tvigilante where vigi_fecha='''+formatdatetime('YYYY-MM-DD',fechapros)+''');

                    //CHECA AQUI ROBERT
                    try
                         q.open;
                    except
                         on e:Exception do begin
                              seguir:=false;
                              Error:='Error al obtener los registros por subir: '+e.message+' : '+q.SQL.text;
                              notificarActividad('ERROR',error);
                         end;
                    end;
                    //recordcount
                    }
                    q.close;
                    q.sql.clear;
                    //q.SQL.Add('select * from tvigilante where VIGI_SUBIRSERV =''NO'' order by vigi_fecha,vigi_hora');
                     q.SQL.Add('select * from tvigilante where vigi_fecha='''+formatdatetime('YYYY-MM-DD',fechapros)+''' order by vigi_fecha,vigi_hora');

                    try
                         q.open;
                         q.First;
                         respuesta:='';
                    except
                         on e:Exception do begin
                              seguir:=false;
                              Error:='Error al obtener los registros por subir: '+e.message+' : '+q.SQL.text;
                              notificarActividad('ERROR',error);

                              mensajeLog:='Error al Obtener los registros por subir: '+#13+e.message+#13+#13+'Sentencia SQL: '+#13+q.sql.Text;
                         end;
                    end;

                    if seguir then begin
                         sitio:=q.fieldbyname('vigi_sitio').AsString;

                         while not q.eof do begin
                              fecha:=q.fieldbyname('vigi_fecha').AsDateTime;
                              hora:=q.fieldbyname('vigi_hora').AsDateTime;

                              //Prospectos
                              prospectos:=q.fieldbyname('vigi_prospectos').asInteger;

                              qconteo.close;
                              qconteo.sql.clear;
                              qconteo.sql.Add('select sum(mark_clientes) suma ,sum(mark_monto) sumam from tmarketing where mark_fecha='''+formatdatetime('YYYY-MM-DD',fecha)+''' and mark_hora='''+formatdatetime('hh:00:00',hora)+''' ');

                              try
                                   qconteo.Open;
                              except
                                   on e:Exception do begin
                                        seguir:=false;
                                        Error:='Error al obtener el numero de clientes y venta: '+e.message+' : '+q.SQL.text;
                                        notificarActividad('ERROR',error);
                                   end;
                              end;

                              if seguir then begin
                                   //Clientes
                                   clientes:=qconteo.fieldbyname('suma').asInteger;

                                   //TicketPromedio
                                   if clientes<>0 then
                                        ticketProm:=formatfloat('0.00',qconteo.fieldbyname('sumam').AsFloat/clientes)
                                   else
                                        ticketProm:=formatFloat('0.00',qconteo.fieldbyname('sumam').asfloat);

                                   qconteo.close;
                                   qconteo.sql.clear;
                                   qconteo.sql.Add('select venp_tpago,sum(venp_monto) suma from tventas left outer join tventapagos on');
                                   qconteo.sql.Add('vent_sitio=venp_sitio and vent_bodega=venp_bodega and vent_tmov=venp_tmov and vent_nventa=venp_nventa');
                                   qconteo.sql.Add('where cast(vent_fecha as date) = '''+formatdatetime('YYYY-MM-DD',fecha)+''' and extract(hour from vent_fecha)='''+formatdatetime('hh',hora)+'''');
                                   qconteo.sql.Add('and venp_tmov<>''TELCEL''');
                                   qconteo.sql.Add('and vent_cancel=''N''');
                                   qconteo.sql.Add('group by venp_tpago');

                                   try
                                        qconteo.open;
                                   except
                                        on e:Exception do begin
                                             seguir:=false;

                                             Error:='Error al obtener informacion de la prospeccion: '+e.message+' : '+q.SQL.text;
                                             notificarActividad('ERROR',error);
                                        end;
                                   end;

                                   if seguir then begin
                                        vtaEfectivo:='0.00';
                                        vtaTarjeta:='0.00';
                                        pagoMon:='0.00';

                                        while not qconteo.Eof do begin
                                             if qconteo.FieldByName('venp_tpago').AsString='EFECTIVO' then
                                                  vtaEfectivo:=FormatFloat('0.00',qconteo.fieldbyname('suma').AsFloat)
                                             else
                                             if qconteo.FieldByName('venp_tpago').AsString='TARJETA' then
                                                  vtaTarjeta:=FormatFloat('0.00',qconteo.fieldbyname('suma').AsFloat)
                                             else
                                             if qconteo.FieldByName('venp_tpago').AsString='MONEDERO' then
                                                  pagoMon:=FormatFloat('0.00',qconteo.fieldbyname('suma').AsFloat);

                                             qconteo.Next;
                                        end;

                                        //Subir al Servidor
                                        url:=buscarConfiguracion('PRINCIPAL','SERVIDOR_CONTEO');

                                        parametros:=TStringList.create;
                                        parametros.Add('SITIO='+sitio);
                                        parametros.Add('FECHA='+formatdatetime('yyyy-mm-dd',fecha));
                                        parametros.Add('HORA='+formatdatetime('hh:00:00',hora));
                                        parametros.add('PROSPECTOS='+inttostr(prospectos));
                                        parametros.add('CLIENTES='+inttostr(clientes));
                                        parametros.add('TICKET='+ticketprom);
                                        parametros.add('EFECTIVO='+vtaefectivo);
                                        parametros.add('TARJETA='+vtaTarjeta);
                                        parametros.add('MONEDERO='+pagomon);

                                        repeat
                                              mensaje:='Subiendo : '+formatdatetime('hh:00:00',hora)+' : '+ticketprom+' :' +vtaefectivo+' : '+vtaTarjeta+' : '+pagomon;
                                              SYNCHRONIZE(InformarEstadoEstado);
                                              try
                                                   conexion:=TIdHTTP.Create(nil);

                                                   respuesta:=conexion.Post(url,parametros);

                                                   if Assigned(conexion) then begin
                                                        conexion.Disconnect;
                                                        FreeAndNil(conexion);
                                                   end;
                                              except
                                                   on e:Exception do begin
                                                        CrearNotificacion('KNOTIAPP',
                                                                                   'Mensaje de Error '+e.message+' de la Sucursal '+noti_sitio,
                                                                                   'Error Conexion',
                                                                                   'E',
                                                                                   'N1.1.007');
                                                        seguir:=false;
                                                        mensajeLog:='Error al enviar informacion de prospeccion a la pagina de conteo: '+#13+e.message;
                                                        Error:='Error al enviar informacion de prospeccion a la pagina de conteo: '+e.message+' : '+q.SQL.text;
                                                        notificarActividad('ERROR',error);
                                                   end;
                                              end;

                                              //conexion.Disconnect;

                                              if respuesta='OK' then begin
                                                   qconteo.close;
                                                   qconteo.sql.clear;
                                                   qconteo.sql.Add('update tvigilante set VIGI_SUBIRSERV=''SI'' where vigi_sitio='''+sitio+''' and vigi_fecha='''+formatdatetime('YYYY-MM-DD',q.fieldbyname('vigi_fecha').asDatetime)+''' and vigi_hora='''+formatdatetime('hh:nn:ss',q.fieldbyname('vigi_hora').AsDateTime)+'''');
                                                   qconteo.ExecSQL;
                                                   Inc(exito);
                                                   respuesta:='';
                                                   seguir:=True;
                                              end

                                        until seguir;
                                   end;
                              end;
                              q.Next;
                         end;
                    end;
               end;
          except
               on e:Exception do begin
                    seguir:=false;
                    Error:='Error al subir la prospeccion: '+e.message+' : '+q.SQL.text;
                    notificarActividad('ERROR',error);
               end;
           end;
     finally
          q.close;
          q.sql.clear;
          q.sql.add('update tconfiguracion set  conf_valor=''SI'' where conf_registro=''BANDERA_CONTADOR''');
          try
               q.ExecSQL;
          except
               on e:exception do begin
                    Error:='Error al cambiar la variable de prospeccion: '+e.message+' : '+q.SQL.text;
                    seguir:=false;
                    notificarActividad('ERROR',error);
               end;
          end;

          if assigned(q) then begin
               q.close;
               FreeAndNil(q);
          end;

          if assigned(qconteo) then begin
               qconteo.close;
               FreeAndNil(qconteo);
          end;

          if Assigned(parametros) then
               freeAndNil(parametros);
     end;

     if seguir then begin
          mensaje:='SUBIR PROSPECCION TERMINADO CON EXITO';
          notificarActividad('OK',mensaje);
     end;

     result:=seguir;

end;

end.
