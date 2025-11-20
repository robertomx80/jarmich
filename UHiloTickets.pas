unit UHiloTickets;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,Utnsnames,Winapi.Messages,Vcl.Dialogs,dateutils;

type
     THTickets = class(TThread)
     private
     { Private declarations }
          continuar:boolean;
          errormsg:String;



     public
          conexionestk:TTnsNames;
          comentario:String;
          mensaje:string;

          url_notifica,
          puerto_notifica,
          carpeta_notifica:String;


          mensajeCorto:string;
          mensajeLog:string;

          noti_sitio:string;
          noti_dominio:string;

          terminarEjecucion:Boolean;
          dominio:string;
          tiempoticket:integer;

          directorioApp:string;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;
          procedure escribirDebug(s:string);


     protected
          //database:TSQLConnection;
           database,bdkey:TSQLConnection;

           th1,q1:TSQLQuery;

           procedure logControlHilo(s:string);

          procedure Execute; override;
  end;

implementation
uses umain,system.IOUtils;

procedure THTickets.logControlHilo(s:string);
var
    writer:TStreamWriter;
    archivo:string;
    directorio:PWideChar;

    filevar:Text;

    modo:Word;

begin
     try
          directorio:=PWideChar(directorioApp+'LOGS\JARMICH\');

          if not DirectoryExists(directorio) then
               TDirectory.CreateDirectory(directorio);

          archivo:=directorio+'tickets.txt';

           Assign(filevar,archivo);

           if fileExists(archivo) then
                Append(filevar)
           else
                Rewrite(filevar);

           WriteLn(filevar,FormatDateTime('DD/mm/YYYY hh:nn:ss',now));
           WriteLn(filevar,s);
           WriteLn(filevar,'');

           CloseFile(filevar);

     except
           on e:Exception do begin
           end;
     end;

end;


procedure THTickets.escribirDebug(s: string);
begin
    outputDebugString(PChar(s));
end;

procedure THTickets.Execute;
var

     seguir:Boolean;

     respuesta:string;
     direccion:string;
     i:integer;
     continuar:Boolean;
     alertasencontradas:integer;
     idAlerta:string;
     tiempodealerta:String;

     mensajePush:string;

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

      function notificarActividad(mensaje,aviso:String):Boolean;
      var
          conex:TIdHTTP;
          parametros:TStringList;
          continuar:Boolean;
          host,puerto,carpeta:string;

      begin
           {try
                 host:=url_notifica;
                 puerto:= puerto_notifica;
                 carpeta:=carpeta_notifica;

                 host:='http://'+host+':'+puerto+'/'+carpeta+'/notificaTickets.php';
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
                           ErrorMsg :='Error al notificar estado al servidor TICKETS '+e.Message;
                      end;
                 end;

           finally
                FreeAndNil(parametros);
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
                     errormsg:='Error al insert el registro de tickets :'+e.Message+' '+th1.SQL.Text;
                     notificarActividad('ERROR',errormsg);
                     mensaje:=errormsg;
                     Synchronize(informarEstadoestado);
                end;
           end;
           th1.Close;
      end;

      function crearMensaje(tipo: integer; mensaje, fecha, hora, vendedor,
        articulos: string): String;
      var
           formato:string;
           tventa:String;
           ntienda:String;
           nsitio:String;
           rollback:Boolean;
           sitio:string;
           id:string;

      begin
           seguir:=true;
           Result:='';

           formato:='';
           formato:='<MENSAJE>';

           formato:=formato+'<PROPIETARIO>'+noti_dominio+'</PROPIETARIO>';
           formato:=formato+'<TIPO>'+inttostr(tipo)+'</TIPO>';
           formato:=formato+'<TITULO>'+mensaje+'</TITULO>';
           formato:=formato+'<FECHA>'+fecha+'</FECHA>';
           formato:=formato+'<HORA>'+hora+'</HORA>';
           formato:=formato+'<VENDEDOR>'+vendedor+'</VENDEDOR>';
           formato:=formato+'<ARTICULOS>'+articulos+'</ARTICULOS>';
           formato:=formato+'</MENSAJE>';

           Result:=formato;
      end;

      procedure FIM_CrearNotificacion(App, Mensaje, titulo, Tipo, Permiso: string; conexion:TSQLConnection);
          var
               qryNotificacion: TSQLQuery;
          begin
               Delete(Mensaje, 1001, Length(Mensaje));
               Delete(titulo, 101, Length(titulo));

               qryNotificacion := TSQLQuery.Create(nil);
               qryNotificacion.SQLConnection := conexion;


               qryNotificacion.Close;
               qryNotificacion.sql.Clear;
               qryNotificacion.sql.Add('insert into KNOTIFICACION ' +
                       '(KNO_ID,KNO_SITIO,KNO_APP,KNO_MODULO,KNO_MENSAJE,KNO_TITULO,KNO_TIPO,KNO_PERMISO,USERMODIF,IDMODIF) '
                       + ' values ((select coalesce(max(KNO_ID),0)+1 KNO_ID from KNOTIFICACION ),'''
                       + noti_sitio + ''',''' + App + ''',''' +
                    'VENTAS' + ''',''' + Mensaje + ''',''' + titulo +
                       ''',''' + Tipo + ''',''' + Permiso + ''',''' +
                       noti_sitio +
                       ''',(select * from TRAERCONSECUTIVO(''KNOTIFICAD'',''KNOTIFICACION'')))');

               try
                    qryNotificacion.ExecSQL;
               except
                    On e: Exception do
                    begin
                         errormsg:='Error al marcar el ticket como alertado: '+e.Message+' '+th1.SQL.Text;
                                                  notificarActividad('ERROR',errormsg);
                                                  logControlHilo('Erro ciclo vendedor sin cobrar ... '+e.Message);
                                                  Synchronize(informarestadoestado);

                    end
               end;
               qryNotificacion.Close;
               qryNotificacion.sql.Clear;
               qryNotificacion.Destroy

          end;



begin


           tiempodealerta:=fmain.configuracionJarmich('TICKETS','SGUNDOS_TK_SC', true, '1800', '');


           terminarEjecucion:=false;
           notificarActividad('OK','Inica proceso de Tickets');
           mensaje:='Inicnando Tickets';
           Synchronize(informarEstadoestado);


           mensaje:='Conectando';
           Synchronize(informarEstadoestado);

           logControlHilo('INICIA HILO');

           if not conexionestk.obteneryconectar('SISTEMA',database) then begin
               errormsg:='Error al obtener conexion a la base SISTEMA: '+conexionestk.error+ ' reintentar 15 segundos';
               notificarActividad('ERROR',errormsg);
               mensaje:=errormsg;
               Synchronize(informarEstadoestado);
               continuar:=false;


           end
           else begin
               q1:=TSQLQuery.Create(nil);
               th1:=TSQLQuery.Create(nil);

               q1.SQLConnection:=database;
               th1.SQLConnection:=database;

               mensaje:='Conectado a sistema';
               Synchronize(informarEstadoestado);
               continuar:=True;
           end;

           if continuar and not conexionestk.obteneryconectar('KEY',bdkey) then begin
                errormsg:='Error al obtener conexion a la base BDKEY: '+conexionestk.error+ ' reintentar 15 segundos';
                notificarActividad('ERROR',errormsg);
                mensaje:=errormsg;
                Synchronize(informarEstadoestado);
                continuar:=false;

           end
           else begin
               mensaje:='Conectado a bdkey';
               Synchronize(informarEstadoestado);
               continuar:=True;
           end;

           if continuar  then begin
                logControlHilo('Antes del ciclo de verificacion');

               logControlHilo('Inicia Ciclo');
               try
                    continuar:=True;

                    mensaje:='Buscando Tikcets';
                    //notificarActividad('OK',mensaje);
                    Synchronize(informarestadoestado);


                    tiempoticket:=strtoint(tiempodealerta);
                    q1.close;
                    q1.sql.clear;
                    q1.SQL.Add(' select scob_ncobros,max(scob_fecha) scob_fecha,max(scob_vendedor) scob_vendedor,SUM(sdco_CANTIDAD) articulos, sum((sdco_precio-sdco_descuento)*sdco_cantidad) venta from tscobros left outer join tsdcobros on scob_ncobros=sdco_ncobros');
                    q1.SQL.Add('where sdco_pagado=0 and cast(scob_fecha as date)=(SELECT current_date FROM rdb$database)');
                    q1.SQL.Add('and scob_alertaenv=''N''');
                    q1.SQL.Add('and (SELECT current_timestamp FROM rdb$database)>= dateadd('+inttostr(tiempoticket)+' second to scob_fecha)');
                    q1.sql.Add('group by scob_ncobros');

                    try
                         q1.Open;
                         seguir:=True;
                    except
                         on e:exception do begin
                              errormsg:='Error al buscar tickets pendientes: '+e.Message+ ' '+q1.SQL.Text;
                              notificarActividad('ERROR',errormsg);
                              Synchronize(informarestadoestado);
                              logControlHilo('Error buscando tickets '+e.Message);
                              seguir:=false;
                         end;
                    end;

                    if seguir then begin
                         if not q1.IsEmpty then begin
                              mensaje:='Tickets sin cobrar encontrados';
                              notificarActividad('OK',mensaje);
                              Synchronize(informarestadoestado);

                              while not q1.eof do begin
                                   crearAlerta('4',crearMensaje(4,'Ticket de Vendedor sin Cobrar - '+q1.fieldbyname('scob_ncobros').AsString+'- Vnd: '+q1.fieldbyname('scob_vendedor').asString+' - Art: '+q1.fieldbyname('articulos').asString+' - Valor Ticket ($): '+formatfloat(',0.00',q1.fieldbyname('venta').AsFloat),FormatDateTime('YYYY-MM-DD',q1.fieldbyname('scob_Fecha').AsDateTime),FormatDateTime('hh:nn:ss',q1.fieldbyname('scob_fecha').AsDateTime),q1.fieldbyname('scob_vendedor').AsString,'1'));

                                   mensajePush := 'Ticket de Vendedor sin Cobrar - '+q1.fieldbyname('scob_ncobros').AsString+'- Vnd: '+q1.fieldbyname('scob_vendedor').asString+' - Art: '+q1.fieldbyname('articulos').asString+' - Valor Ticket: '+formatfloat(',0.00',q1.fieldbyname('venta').AsFloat)+' Fecha: '+FormatDateTime('DD/MM/YYYY',q1.fieldbyname('scob_Fecha').AsDateTime)+ 'Hora: '+FormatDateTime('hh:nn:ss',q1.fieldbyname('scob_fecha').AsDateTime);
                                   FIM_CrearNotificacion('APPNOTI',mensajePush,'Ticket Pendiente','I','N30.002.01',bdkey);


                                   th1.close;
                                   th1.sql.clear;
                                   th1.sql.Add('update tscobros set scob_alertaenv=''S'' where scob_ncobros='''+q1.FieldByName('scob_ncobros').asString+'''');
                                   try
                                        th1.ExecSQL;
                                   except
                                        on e:Exception do begin
                                             errormsg:='Error al marcar el ticket como alertado: '+e.Message+' '+th1.SQL.Text;
                                             notificarActividad('ERROR',errormsg);
                                             logControlHilo('Erro ciclo vendedor sin cobrar ... '+e.Message);
                                             Synchronize(informarestadoestado);
                                        end;
                                   end;
                                   q1.Next;
                              end;

                         end;
                    end;


               except
                    on e:exception do begin
                         errormsg:='Error no controlado buscando tickets : '+e.Message;
                         notificarActividad('ERROR',errormsg);
                         Synchronize(informarestadoestado);
                         logControlHilo('Error, Esperando... '+e.Message);

                    end;
               end;
           end;

          mensaje:='Siguiente chequeo en 1 minuto';
          Synchronize(informarestadoestado);

          //notificarActividad('OK',mensaje);

          if Assigned(th1) then th1.Close;
          if Assigned(q1) then q1.Close;

          logControlHilo('Termina ciclo');

          logControlHilo('Finaliza hilo de ticekts');

          if Assigned(database) then begin database.closedatasets; database.close; freeandnil(database); end;

          if Assigned(bdkey) then begin bdkey.CloseDataSets; bdkey.close; FreeAndNil(bdkey); end;

          if Assigned(q1) then begin q1.close; freeAndNil(q1); end;
          if Assigned(th1) then begin th1.close; freeandNil(th1); end;
          Synchronize(informarEstadoestado);

          Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,40),10);
                    end
           );



end;


procedure THTickets.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := errormsg;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.mtickets.Lines.Count > 1000 then
      Fmain.mtickets.Clear;

    if localError <> '' then begin
      fmain.mtickets.Lines.Add(localError);
      Fmain.mtickets.Lines.Add('***********************');
    end;

    if localMensaje <> '' then begin
      fmain.mtickets.Lines.Add(localMensaje);
      Fmain.mtickets.Lines.Add('***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    errormsg := '';
  if localMensaje <> '' then
    mensaje := '';
end;


end.
