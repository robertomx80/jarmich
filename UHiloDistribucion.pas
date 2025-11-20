unit UHiloDistribucion;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,Winapi.Messages,Vcl.Dialogs,system.DateUtils,forms,system.JSON,Data.DBXCommon,math,UTNSNames;

type
     Tconfiguracion=record
          url:string;
          puerto:string;
          archivo:string;
     end;

     tarticulo=record
          sitio:string;
          fechasugerido,
          fecha_ent:TDateTime;
          codigo,
          tipo_ent,
          consecutivo_ent:string;
          stockinicial,
          diasi,sugerido,existencia,existenciacalculo:integer;
          esnuevo:Boolean;
          numerodeventas:integer;
          piezasVendidas:integer;
          pvd:real;
          pvd_di:real;
          paquete:integer;
     end;

     TTResurtido = class(TThread)
     private
     { Private declarations }
          continuar:boolean;

          terminarEjecucion:Boolean;
          primervezLog:boolean;

          error:string;
          url,
          puerto,
          carpeta:String;

          procedure setSitio(cad:String);
     public
          comentario:String;
          mensaje:string;



          noti_sitio:string;



          conexiones:TTnsnames;

          urlActividad,
          puertoActividad,
          carpetaActividad:String;


          mensajeCorto:string;
          mensajeLog:string;
          totalArticulos:integer;

          urlSugerido,
          urlsincro:String;

          negativosAcero:Boolean;
          guardarReal:Boolean;


          archivoLog:TextFile;


          cuadrar:boolean;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;
          procedure inicializarProgress;
          procedure incrementarProgress;

          property not_sitio:string read noti_sitio write setSitio;



     protected
          //database:TSQLConnection;
           database,
           databaseJ:TSQLConnection;

           q1,
           q2,qj:TSQLQuery;

          procedure Execute; override;
          procedure escribirLog(articulo:Tarticulo);
          //function sincronizar(articulo:tarticulo):Boolean;
          function sincronizar(articulo:string):Boolean;

  end;

     TReg_CP=record
          ID,
          SQL,
          Tabla,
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
{ Important: Methods and properties of objects in VCL can only be used in a
  method called using Synchronize, for example,

      Synchronize(UpdateCaption);

  and UpdateCaption could look like,

    procedure UThttp.UpdateCaption;
    begin
      Form1.Caption := 'Updated in a thread';
    end; }

{ UThttp }

procedure TTResurtido.escribirLog(articulo:tarticulo);
var
     cadena:string;
begin
   { AssignFile(archivoLog,'resurtido.txt');
     if primerVezLog then begin
          Rewrite(archivoLog);
          primervezLog:=False;
          Writeln(archivoLog,'ARTICULO,ESNUEVO,ENTRADA,STOCK_INICIAL,EXISTENCIA,DIAS_INV,PIEZAS_VEND,PVD,PVD_DI,SUGERIDO');
     end
     else begin
          Append(archivoLog);
     end;
     cadena:=articulo.codigo+','+booltostr(articulo.esnuevo)+','+formatdatetime('dd/mm/yyyy',articulo.fecha_ent)+','+IntToStr(articulo.stockinicial)+','+IntToStr(articulo.existencia)+','+IntToStr(articulo.diasi)+','+IntToStr(articulo.piezasVendidas)+','+IntToStr(articulo.pvd)+','+IntToStr(articulo.pvd_di)+','+IntToStr(articulo.sugerido);
     Writeln(archivoLog,cadena);
     CloseFile(archivoLog);
   ^+}
end;

procedure TTResurtido.Execute;
var
     parametros:TStringList;
     miconex:Tidhttp;

     seguir:Boolean;
     timeStamp:String;
     cancelado:Boolean;
     diasInventario:integer;
     servidor:string;
     dominio:string;
     respuesta:string;
     i:integer;

     continuar:Boolean;

     source:string;

     config:Tconfiguracion;
     lafecha,fechaobjetivo,fechabase:Tdate;
     articulo:Tarticulo;
     fechaActual:TDate;

     jString:string;
     JArray:TJSONArray;
     JValue,ArrayElement: TJSonValue;

     JsonData:TJSONObject;
     JsonArticulos:TJSONArray;
     JsonElement:TjsonObject;


     trans:TdbxTransaction;
     conex2:tidhttp;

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
    host,puerto,carpeta:string;

begin
     try
           host:=urlActividad;
           puerto:= puertoActividad;
           carpeta:=carpetaActividad;


           host:='http://'+host+':'+puerto+'/'+carpeta+'/notificaresurtido.php';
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
                     error:='Error al notificar estado al servidor RESURTIDO '+e.Message;
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

    finally
         if Assigned(parametros) then FreeAndNil(parametros);
         if Assigned(conex) then FreeAndNil(conex);
    end;
     //Synchronize(informarEstadoestado);

end;

function AjustarCantidad(Cantidad: Double; Multiplo: Integer): Integer;
begin
  if Cantidad <= 0 then
    Result := 0
  else
    Result := Ceil(Cantidad / Multiplo) * Multiplo;
end;


begin

           try
               mensaje:='Sitio: '+noti_sitio;
               SYNCHRONIZE(InformarEstadoEstado);

               url:=fmain.configuracionJarmich('RESURTIDO', 'URL_DIST',True,'http://ramomichelle.com','Url para estado de distribucion');
               puerto:=fmain.configuracionJarmich('RESURTIDO','PUERTO_DIST',True,'93','Puerto estado de distribucion');
               carpeta:=fmain.configuracionJarmich('RESURTIDO','CARPETA_DIST',True,'jarmich','Caperta de php de distribucion');

               cuadrar:=fmain.configuracionJarmich('RESURTIDO','CUADRA_SUG', true, 'SI', '')='SI';

               urlSugerido:=Fmain.configuracionJarmich('RESURTIDO','URL_SUGERIDO', true, 'http://ramomichelle.com/JARMICH/articulossugerido.php', 'Url para buscar articulos de sugerido');


               urlsincro:=fmain.configuracionJarmich('RESURTIDO','URL_SINC_SUG', true, 'http://ramomichelle.com:93/jarmich/sincroResurtido2.php', 'Url para sincronizar articulos de sugerido');

                notificarActividad('OK','Iniciando proceso de resurtido');

                cancelado:=false;
                continuar:=True;
                terminarEjecucion:=false;
                error:='';

                //CONEXION A JARMICH

                     try
                          if conexiones.obteneryconectar('JARMICH',databaseJ) then begin
                               qj:=TSQLQuery.Create(nil);
                               qj.SQLConnection:=databasej;


                          end
                          else begin
                               error:='Error al conectarse a la base SISTEMA reintentar en 60 seg.: '+conexiones.error;
                               notificarActividad('ERROR',error);
                               continuar:=false;
                               SYNCHRONIZE(InformarEstadoEstado);
                          end;
                     except
                          on e:Exception do begin
                               error:='Error en preparacion reintentando en 60 segundos: '+e.message;
                               notificarActividad('ERROR',error);
                               continuar:=false;
                               SYNCHRONIZE(InformarEstadoEstado);
                          end;
                     end;


                //CONEXION A SISTEMA

                     try
                          if conexiones.obteneryconectar('SISTEMA',database) then begin
                               q1:=TSQLQuery.Create(nil);
                               q1.SQLConnection:=database;

                               q2:=TSQLQuery.Create(nil);
                               q2.SQLConnection:=database;


                          end
                          else begin
                               error:='Error al conectarse a la base JARMICH reintentar en 60 seg.: '+conexiones.error;
                               notificarActividad('ERROR',error);
                               continuar:=false;
                          end;
                     except
                          on e:Exception do begin
                               error:='Error en preparacion reintentando en 60 segundos: '+e.message;
                               notificarActividad('ERROR',error);
                               continuar:=false;
                               SYNCHRONIZE(InformarEstadoEstado);
                          end;
                     end;


                seguir:=True;
                negativosAcero:=false;
                guardarReal:=false;


                      try
                          //Preguntar si los negativos deben ponerse a 0
                          qj.Close;
                          qj.SQL.Clear;
                          qj.SQL.Add('SELECT CONF_VALOR from TCONFIGURACION WHERE CONF_REGISTRO=''EXIS_NEG_CERO''');
                          qj.Open;

                          if qj.IsEmpty then
                               negativosAcero:=False
                          else begin
                               if qj.FieldByName('CONF_VALOR').AsString='SI' then
                                    negativosAcero:=true
                               else
                                    negativosAcero:=false;
                          end;
                      except
                           on e:exception do begin
                                     seguir:=false;
                                     mensaje:='Error al obtener la configuracion de Existencia negativa a cero';
                                     notificarActividad('ERROR',mensaje);
                                     SYNCHRONIZE(InformarEstadoEstado);
                                end;

                      end;

                      if seguir then begin
                           try
                                qj.Close;
                                qj.SQL.Clear;
                                qj.SQL.Add('SELECT CONF_VALOR from TCONFIGURACION WHERE CONF_REGISTRO=''EXIS_GUARD_REAL''');
                                qj.Open;

                                if qj.IsEmpty then
                                     guardarReal:=False
                                else begin
                                     if qj.FieldByName('CONF_VALOR').AsString='SI' then
                                          guardarReal:=true
                                     else
                                          guardarReal:=false;
                                end;
                            except
                                 on e:exception do begin
                                           seguir:=false;
                                           mensaje:='Error al obtener la configuracion de Existencia negativa a cero';
                                           notificarActividad('ERROR',mensaje);
                                           SYNCHRONIZE(InformarEstadoEstado);
                                      end;

                            end;
                      end;

                      try
                           //Ver si no se ha realizado el resurtido el dia actual
                           qj.Close;
                           qj.SQL.Clear;
                           qj.SQL.Add('SELECT current_timestamp hoy ,cope_ultimaejecucion from tcon_permanente where cope_id=''RESURTIDO''');
                           try
                                qj.Open;

                                if FormatDateTime('yyyy-mm-dd',qj.FieldByName('cope_ultimaejecucion').AsDateTime) >= FormatDateTime('yyyy-mm-dd',qj.FieldByName('hoy').AsDateTime) then begin
                                     seguir:=False;
                                     mensaje:='El resurtido ya fue calculado el dia de hoy';
                                     notificarActividad('OK',mensaje);
                                     SYNCHRONIZE(InformarEstadoEstado);
                                end;
                           except
                                on e:exception do begin
                                     seguir:=false;
                                     mensaje:='Error al obtener datos de la consulta de resurtido';
                                     notificarActividad('ERROR',mensaje);
                                     SYNCHRONIZE(InformarEstadoEstado);
                                end;
                           end;


                           //Dias en Inventario
                           if seguir  then begin
                                 q1.close;
                                 q1.sql.clear;
                                 q1.SQL.Add('select coalesce(conf_valor,0) conf_valor from tconfiguracion where conf_master=(select conf_valor from tconfiguracion where conf_master=''PRINCIPAL'' and conf_registro=''SITIO_LOCAL'') and conf_registro=''DIAS_INVENTARIO''');
                                 try
                                      q1.open;
                                      diasInventario:=q1.FieldByName('conf_valor').AsInteger;
                                      if diasInventario=0 then begin
                                           seguir:=False;
                                           error:='No hay configuracion de dias de inventario';
                                           notificarActividad('ERROR',error);
                                           SYNCHRONIZE(InformarEstadoEstado);
                                      end;
                                   except
                                      on e:Exception do begin
                                           seguir:=false;
                                           Error:='Error al obtener la configuracion dias en inventario: '+e.Message;
                                           notificarActividad('ERROR',error);
                                           SYNCHRONIZE(InformarEstadoEstado);
                                      end;
                                 end;
                           end;

                           //Fecha Actual
                           if seguir then begin
                                q1.Close;
                                q1.SQL.Clear;
                                q1.SQL.Add('select current_timestamp fecha from RDB$DATABASE');

                                try
                                     q1.Open;
                                     fechaActual:=q1.fieldbyname('fecha').asdatetime;
                                except
                                     on e:exception do begin
                                          continuar:=False;
                                          Error:='Error al obtener la fecha del servidor';
                                          notificarActividad('ERROR',error);
                                          SYNCHRONIZE(InformarEstadoEstado);
                                     end;
                                end;
                           end;

                           mensaje:='Buscando Articulos para resurtir';
                           SYNCHRONIZE(InformarEstadoEstado);

                           //Buscar los articulos del CEDIS que tengan existencia en la bodega de resurtido y marcarlos como si resurtibles
                           // marcarlos todos como no sugeribles
                           if seguir then begin
                                q1.Close;
                                q1.SQL.Clear;
                                q1.SQL.Add('update  tarti_sugerido set arsu_resurtir=''N''');
                                try
                                     q1.ExecSQL;
                                except
                                     on e:Exception do begin
                                          seguir:=false;
                                          Error:='Error al marcar los articulos como no sugeribles: '+e.Message;
                                          notificarActividad('ERROR',error);
                                          SYNCHRONIZE(InformarEstadoEstado);
                                     end;
                                end;

                                if seguir then begin
                                     conex2:=TIdHTTP.Create(nil);


                                     continuar:=true;

                                     while continuar do begin
                                           try
                                                jString:=conex2.get(urlSugerido);
                                                continuar:=false;
                                                seguir:=true;
                                           except
                                                on e:exception do begin
                                                     seguir:=false;
                                                     Error:='Error al obtener la lista de articulos del servidor, esperando 1 minuto: '+e.Message;
                                                     notificarActividad('ERROR',error);
                                                     SYNCHRONIZE(InformarEstadoEstado);
                                                     sleep(60000);
                                                end;
                                           end;
                                     end;

                                     try
                                           JValue := TJSonObject.ParseJSONValue(JString); // get the array
                                           JArray := JValue as TJSONArray;

                                           for ArrayElement in JArray do begin
                                                q1.Close;
                                                q1.SQL.Clear;
                                                q1.SQL.Add('update tarti_sugerido set arsu_resurtir=''S'', ARSU_PAQUETE='''+ArrayElement.GetValue<String>('AREX_RESURTE_PAQ')+''' where arsu_articulo='''+ArrayElement.GetValue<String>('EXIS_ARTICULO')+'''');

                                                try
                                                    q1.ExecSQL;

                                                    if cuadrar then begin
                                                       q1.Close;
                                                       q1.sql.Clear;
                                                       q1.SQL.Add('select arsu_articulo from tarti_sugerido where arsu_articulo='''+ArrayElement.GetValue<String>('EXIS_ARTICULO')+'''');
                                                       try
                                                       q1.Open;
                                                            if q1.IsEmpty then begin

                                                                 q1.Close;
                                                                 q1.sql.Clear;
                                                                 q1.SQL.Add('select arti_articulo from tarticulo where arti_articulo='''+ArrayElement.GetValue<String>('EXIS_ARTICULO')+'''');
                                                                 try
                                                                      q1.Open;
                                                                 except
                                                                      on e:exception do begin
                                                                           Error:='Error al consultar Tarticulo para cuadre: '+q1.SQL.Text+' '+e.Message;
                                                                           SYNCHRONIZE(InformarEstadoEstado);
                                                                      end;
                                                                 end;

                                                                 if not q1.IsEmpty then begin
                                                                      q1.close;
                                                                      q1.SQL.clear;
                                                                      q1.SQL.Add('insert into tarti_sugerido (ARSU_SITIO,ARSU_ARTICULO,ARSU_PAQUETE) VALUES ('''+noti_sitio+''','''+ArrayElement.GetValue<String>('EXIS_ARTICULO')+''','''+ArrayElement.GetValue<String>('AREX_RESURTE_PAQ')+''')');
                                                                      try
                                                                           q1.ExecSQL;
                                                                      except
                                                                           on e:exception do begin
                                                                                Error:='Error al insertar el articulo de cuadre: '+q1.SQL.Text+' '+e.Message;
                                                                                SYNCHRONIZE(InformarEstadoEstado);
                                                                           end;
                                                                      end;
                                                                 end;
                                                            end;
                                                       except
                                                            on e:exception do begin                                                                                                                            Error:='No se pudo marcar el articulo '+ArrayElement.GetValue<String>('EXIS_ARTICULO')+' para sugerido: '+e.Message;
                                                                 Error:='No se consultar el articulo de cuadre: '+q1.SQL.Text+' '+e.Message;
                                                                 SYNCHRONIZE(InformarEstadoEstado);
                                                            end;
                                                       end;
                                                    end;

                                                except
                                                     on e:exception do begin
                                                           seguir:=False;
                                                           Error:='No se pudo marcar el articulo '+ArrayElement.GetValue<String>('EXIS_ARTICULO')+' para sugerido: '+e.Message;
                                                           notificarActividad('ERROR',error);
                                                           SYNCHRONIZE(InformarEstadoEstado);
                                                           Break;
                                                     end;
                                                end;
                                           end;
                                     except
                                          on e:exception do begin
                                               seguir:=false;
                                               Error:='Ocurrio un error al procesar el arreglo JSON de articulos '+e.Message;
                                               notificarActividad('ERROR',error);
                                               SYNCHRONIZE(InformarEstadoEstado);
                                          end;
                                     end;

                                     FreeAndNil(conex2);

                                end;

                           end;

                           //Lista de articulos
                           if seguir then begin
                                q1.Close;
                                q1.SQL.Clear;
                                q1.SQL.Add('select arsu_articulo,arsu_resurtir,ARSU_PAQUETE from tarti_sugerido where arsu_resurtir=''S'' order by arsu_Articulo');
                                try
                                     q1.Open;

                                     totalArticulos:=0;

                                     //Contar el numero de articulos para resurtir
                                     while not q1.eof do begin
                                          Inc(totalArticulos);
                                          q1.Next;
                                     end;
                                     q1.First;

                                except
                                     on e:Exception do begin
                                          seguir:=false;
                                          Error:='Error al obtener la lista de articulos: '+e.Message;
                                          notificarActividad('ERROR',error);
                                          SYNCHRONIZE(InformarEstadoEstado);
                                     end;
                                end;
                            end;


                           if seguir then begin
                                 SYNCHRONIZE(inicializarProgress);
                                 error:='Iniciando Calculo de Resurtido';
                                 SYNCHRONIZE(InformarEstadoEstado);
                                 Error:='Total de Articulos: '+IntToStr(totalArticulos);
                                 SYNCHRONIZE(InformarEstadoEstado);
                                 //Por cada articulo hacer
                                 primerVezLog:=True;

                                 while not q1.eof do begin
                                      articulo:=Default(tarticulo);

                                      articulo.codigo:=q1.FieldByName('arsu_ARTICULO').AsString;
                                      articulo.paquete:=q1.FieldByName('ARSU_PAQUETE').AsInteger;

                                      {if articulo.codigo='AUKXHENCA2AC'
                                      then begin
                                        sleep(100);
                                      end;
                                      }


                                      q2.Close;
                                      q2.SQL.Clear;
                                      q2.SQL.Add('select arsu_articulo,prim_fecha,prim_cantidad');
                                      q2.SQL.Add('from tarti_sugerido left outer join vprimerentrada on');
                                      q2.SQL.Add('arsu_articulo=prim_articulo');
                                      q2.SQL.Add('where arsu_articulo='''+articulo.codigo+'''');

                                      try
                                           q2.Open;
                                      except
                                           on e:exception do begin
                                                seguir:=false;
                                                Error:='Error al obtener la informacion de actiguedad';
                                                notificarActividad('ERROR',error);
                                                SYNCHRONIZE(InformarEstadoEstado);
                                           end;
                                      end;

                                      if seguir then begin
                                           articulo.fecha_ent:=q2.FieldByName('prim_fecha').Asdatetime;
                                           articulo.stockinicial:=q2.FieldByName('prim_cantidad').AsInteger;
                                           articulo.pvd:=0;
                                           articulo.sugerido:=0;
                                           articulo.existencia:=0;
                                           articulo.esnuevo:=False;

                                           //Es articulo nuevo?
                                           if DaysBetween(fechaActual,articulo.fecha_ent)<diasInventario then begin
                                                articulo.esnuevo:=true;
                                                articulo.diasi:=DaysBetween(fechaactual,articulo.fecha_ent);
                                           end
                                           else begin
                                                articulo.esnuevo:=false;
                                                articulo.diasi:=diasInventario;
                                           end;

                                           //Existencia
                                           q2.Close;
                                           q2.SQL.Clear;
                                           q2.SQL.Add('select sum(exis_disponible+exis_enviada) existencia from texistencia where exis_Articulo='''+articulo.codigo+'''');

                                            TRY
                                                q2.Open;
                                                articulo.existencia:=q2.FieldByName('existencia').AsInteger;
                                                articulo.existenciacalculo:=articulo.existencia;

                                                //26 junio 2019
                                                if articulo.existencia < 0 then
                                                     if negativosAcero then
                                                          articulo.existenciacalculo:=0;

                                           EXCEPT
                                                on e:exception do begin
                                                     seguir:=false;
                                                     Error:='Error al obtener la existencia de '+articulo.codigo+': '+e.Message;
                                                     notificarActividad('ERROR',error);
                                                     SYNCHRONIZE(InformarEstadoEstado);
                                                end;
                                           end;

                                           //************ Promedio de venta diario  ***************
                                           //Obtener el mumero de piezas venddidas en un periodo menor o igual al numero de dias en inventario
                                           //ordenadas de mayor a menor
                                           if seguir then begin
                                                q2.Close;
                                                q2.SQL.Clear;
                                                q2.SQL.Add('select cast(vent_fecha as date),detv_articulo,sum(coalesce(detv_cantidad,0)) detv_cantidad');
                                                q2.SQL.Add('from tventas left outer join tdetventas');
                                                q2.SQL.Add('on vent_sitio=detv_Sitio and vent_bodega=detv_bodega and vent_tmov=Detv_tmov and vent_nventa=Detv_nventas');
                                                //q2.SQL.Add('where cast(vent_fecha as date)>='''+formatdatetime('YYYY-MM-DD',fechaactual-articulo.diasi)+'''');
                                                q2.SQL.Add('where vent_fecha >='''+formatdatetime('YYYY-MM-DD 00:00:00',fechaactual-articulo.diasi)+'''');
                                                q2.SQL.Add('and detv_articulo='''+articulo.codigo+'''');
                                                q2.SQL.Add('group by cast(vent_fecha as date),detv_articulo');
                                                q2.SQL.Add('order by detv_cantidad desc');
                                                //q2.SQL.SaveToFile('piezasvendidas.txt');

                                                try
                                                     q2.Open;
                                                     q2.Next;
                                                     //Suma de piezas venddias sin contar la primera (la mas alta)
                                                     articulo.piezasVendidas:=0;
                                                     while not q2.Eof do begin
                                                          articulo.piezasVendidas:=articulo.piezasVendidas+q2.FieldByName('detv_cantidad').AsInteger;
                                                          q2.Next;
                                                     end;

                                                     //Suma de piezas vendedidas entre el numero de ventas quitando el valor mas alto
                                                     //Que pasa si solo hay un dia de venta ?????
                                                     if (articulo.diasi-1)=0 then begin
                                                          articulo.pvd:=0;
                                                     end
                                                     else begin
                                                          articulo.pvd:=articulo.piezasVendidas/(articulo.diasi-1);
                                                     end;

                                                except
                                                     on e:Exception do begin
                                                          seguir:=False;
                                                          Error:='Error al obtner las ventas del articulo '+articulo.codigo+': '+e.Message;
                                                          notificarActividad('ERROR','error');
                                                          SYNCHRONIZE(InformarEstadoEstado);
                                                     end;
                                                end;
                                           end;
                                     end;

                                     if seguir then begin
                                          articulo.pvd_di:=articulo.pvd*articulo.diasi;
                                     end;


                                     //sugerido local
                                     //26 Jun 2019
                                     if articulo.esnuevo then begin
                                          if articulo.pvd_di>articulo.stockinicial then begin
                                               articulo.sugerido:=ceil(articulo.pvd_di)-(articulo.existenciacalculo {- transito*/});
                                          end
                                          else begin
                                               articulo.sugerido:=articulo.stockinicial-(articulo.existenciacalculo {/*-transito*/});
                                          end;
                                     end
                                     else begin
                                                articulo.sugerido:=ceil(articulo.pvd_di)-articulo.existenciacalculo;
                                                //Si es negativo hay sobreexistencia, no resurtir
                                                if articulo.sugerido<0 then
                                                     articulo.sugerido:=0;
                                     end;

                                     articulo.sugerido:=ajustarCantidad(articulo.sugerido,articulo.paquete);

                                     q2.Close;
                                     q2.sql.Clear;

                                     if guardarReal then
                                          q2.SQL.Add('UPDATE TARTI_SUGERIDO SET ARSU_SUGERIDO='''+IntToStr(articulo.sugerido)+''', ARSU_FECHA_SUGERIDO='''+formatdatetime('YYYY-MM-DD hh:nn:ss',fechaActual)+''', arsu_existencia='+inttostr(articulo.existencia)+', arsu_sincjarmich=''N'',')
                                     else
                                          q2.SQL.Add('UPDATE TARTI_SUGERIDO SET ARSU_SUGERIDO='''+IntToStr(articulo.sugerido)+''', ARSU_FECHA_SUGERIDO='''+formatdatetime('YYYY-MM-DD hh:nn:ss',fechaActual)+''', arsu_existencia='+inttostr(articulo.existenciaCalculo)+', arsu_sincjarmich=''N'',');

                                     q2.sql.Add('arsu_pvd='''+floattostr(articulo.pvd)+'''');
                                     {q2.sql.Add('arsu_diasinv='''+inttostr(articulo.diasi)+''',');
                                     q2.sql.Add('arsu_numventas='''+inttostr(articulo.piezasVendidas)+''',');}
                                     q2.sql.add('where arsu_sitio='''+NOTI_sitio+''' and arsu_articulo='''+articulo.codigo+'''');

                                     try
                                          q2.ExecSQL;
                                          articulo.fechasugerido:=fechaActual;
                                     except
                                          on e:Exception do begin
                                               seguir:=False;
                                               Error:='Error al actualizar el sugerido para el articulo: '+articulo.codigo+' '+q2.SQL.text+e.message;
                                               notificarActividad('ERROR',error);
                                               SYNCHRONIZE(InformarEstadoEstado);
                                          end
                                     end;

                                     escribirLog(articulo);

                                     SYNCHRONIZE(incrementarProgress);

                                     q1.next;
                                 end;
                                 Error:='Calculo Terminado';
                                 SYNCHRONIZE(InformarEstadoEstado);

                                 notificarActividad('OK','Sincronizando');
                                 //***** SINCRONIZAR ****
                                 q1.Close;
                                 q1.SQL.Clear;
                                 q1.SQL.Add('select * from TARTI_SUGERIDO left outer join vprimerentrada on arsu_articulo=prim_articulo where arsu_sincjarmich=''N'' and arsu_resurtir=''S''');
                                 try
                                      q1.Open;
                                      totalArticulos:=0;
                                      while not q1.eof do begin
                                           Inc(totalArticulos);
                                           q1.Next;
                                      end;
                                      q1.First;
                                 except
                                      on e:Exception do begin
                                           seguir:=false;
                                           error:='Error al obtener la lista de registros por sincronizar';
                                           notificarActividad('ERROR',error);
                                           SYNCHRONIZE(InformarEstadoEstado);
                                      end;
                                 end;

                                if seguir then begin

                                     if totalArticulos=0 then begin
                                          Error:='No hay registros para sincronizar';
                                          notificarActividad('OK',error);
                                          SYNCHRONIZE(InformarEstadoEstado);
                                     end
                                     else begin
                                           SYNCHRONIZE(inicializarProgress);
                                           Error:='Preparando Sincronizacion : '+IntToStr(totalArticulos);
                                           //notificarActividad('OK',error);
                                           SYNCHRONIZE(InformarEstadoEstado);

                                           JsonData:=TJSONObject.Create;
                                           JsonArticulos:=TJSONArray.Create;
                                           JsonData.AddPair('DATA',JsonArticulos);

                                           trans:=database.BeginTransaction;
                                           while not  q1.Eof do begin
                                                articulo:=Default(tarticulo);
                                                JsonElement:=TjsonObject.create;


                                                articulo.codigo:=q1.FieldByName('arsu_Articulo').AsString;
                                                articulo.sitio:=noti_sitio;
                                                articulo.fechasugerido:=q1.FieldByName('arsu_fecha_sugerido').AsDateTime;
                                                articulo.sugerido:=q1.FieldByName('arsu_sugerido').Asinteger;
                                                articulo.pvd:=q1.FieldByName('arsu_PVD').Asfloat;
                                                articulo.existencia:=q1.FieldByName('arsu_existencia').Asinteger;

                                                articulo.fecha_ent:=q1.FieldByName('prim_fecha').AsDateTime;
                                                articulo.stockinicial:=q1.FieldByName('prim_cantidad').AsInteger;

                                                JsonElement:=TJSONObject.Create;
                                                with jsonElement do begin
                                                     addpair('ARTICULO',articulo.codigo);
                                                     addpair('SITIO',noti_sitio);
                                                     addpair('FECHASUGERIDO',formatdatetime('YYYY-MM-DD',articulo.fechasugerido));
                                                     addpair('SUGERIDO',inttostr(articulo.sugerido));
                                                     addpair('PVD',floattostr(articulo.pvd));
                                                     addpair('EXISTENCIA',inttostr(articulo.existencia));
                                                     addpair('FECHAENT',formatdatetime('YYYY-mm-dd',articulo.fecha_ent));
                                                     addpair('STOCKINICIAL',inttostr(articulo.stockInicial));

                                                     q2.Close;
                                                     q2.SQL.Clear;
                                                     q2.SQL.Add('update tARTI_SUGERIDO SET ARSU_SINCJARMICH=''S'' WHERE ARSU_ARTICULO='''+articulo.codigo+'''');
                                                     try
                                                          q2.ExecSQL;
                                                     except
                                                          on e:exception do begin
                                                               seguir:=False;
                                                               error:='Error al marcar el articulo : '+articulo.codigo+' como sincronizado '+e.message;
                                                               notificarActividad('ERROR',error);
                                                          end;
                                                     end;
                                                end;
                                                JsonArticulos.AddElement(JsonElement);

                                                synchronize(incrementarProgress);

                                                q1.Next;
                                           end;

                                           Error:='Subiendo datos al servidor';
                                           SYNCHRONIZE(InformarEstadoEstado);
                                           //notificarActividad('OK',error);

                                           if sincronizar(JsonArticulos.ToString) then begin
                                                database.CommitFreeAndNil(trans);
                                                mensaje:='COMMIT SINC';
                                                notificarActividad('OK',mensaje);
                                                SYNCHRONIZE(InformarEstadoEstado);

                                                qj.Close;
                                                qj.SQL.Clear;
                                                qj.SQL.Add('UPDATE tcon_permanente set cope_ultimaejecucion=current_timestamp  where cope_id=''RESURTIDO''');
                                                try
                                                     qj.ExecSQL;
                                                except
                                                     on e:exception do begin
                                                          seguir:=false;
                                                          mensaje:='Error al obtener datos de la consulta de resurtido '+E.Message;
                                                          notificarActividad('ERROR',mensaje);
                                                          SYNCHRONIZE(InformarEstadoEstado);
                                                     end;
                                                end;
                                           end
                                           else begin
                                                database.RollbackFreeAndNil(trans);
                                                mensaje:='ROLLBACK SINC';
                                                notificarActividad('ERROR',mensaje);
                                                SYNCHRONIZE(InformarEstadoEstado);
                                           end;

                                           FreeAndnIl(JsonArticulos);
                                           Mensaje:='Sinronizacion Terminada';
                                           SYNCHRONIZE(InformarEstadoEstado);

                                     end;
                                end;

                           end;
                       except
                            on e:EXception do begin
                                error:='Error no controlado en la ejecucion del hilo de resurtido: '+e.Message;
                                notificarActividad('ERROR',error);
                                SYNCHRONIZE(InformarEstadoEstado);
                            end;
                       end;


           except
                on e:EXception do begin
                     error:='Error no controlado en la ejecucion del hilo de resurtido: '+e.Message;
                     notificarActividad('ERROR',error);
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

           Synchronize(informarEstadoestado);

           if Assigned(database) then begin database.Close; database.CloseDataSets; end;

           if Assigned(databaseJ) then begin databaseJ.Close; databasej.CloseDataSets; end;

           if Assigned(q1) then begin q1.Close; FreeAndNil(q1); end;

           if Assigned(q2) then begin q2.Close; FreeAndNil(q2); end;

           if Assigned(database) then FreeAndNil(database);
           if Assigned(databaseJ) then FreeAndNil(databaseJ);

           conexiones:=nil;

           Synchronize(nil,procedure
                    begin
                         fmain.AddLogMain('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );



end;

procedure TTResurtido.incrementarProgress;
begin
  // THREAD-SAFE: Sincronizar acceso al progress bar
  TThread.Synchronize(nil, procedure
  begin
    fmain.pgResurtido.StepIt;
  end);
end;

procedure TTResurtido.InformarEstadoEstado;
var
  localError, localMensaje: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := ERROR;
  localMensaje := mensaje;

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.memoResurtido.Lines.Count > 1000 then
      Fmain.memoResurtido.Clear;

    if localError <> '' then begin
      fmain.memoResurtido.Lines.Add(localError);
      Fmain.memoResurtido.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.memoResurtido.Lines.Add(localMensaje);
      Fmain.memoResurtido.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;

procedure TTResurtido.inicializarProgress;
var
  localTotal: integer;
begin
  localTotal := self.totalArticulos;

  // THREAD-SAFE: Sincronizar acceso al progress bar
  TThread.Synchronize(nil, procedure
  begin
    fmain.pgResurtido.Min := 0;
    fmain.pgResurtido.Max := localTotal;
    Fmain.pgResurtido.Step := 1;
  end);
end;


procedure TTResurtido.setSitio(cad:String);
begin
     noti_sitio:=cad;
end;

function TTResurtido.sincronizar(articulo:string):Boolean;
var
    conex:TIdHTTP;
    parametros:TStringList;
    host:string;
    respuesta:string;
    intentos:integer;

begin
     Result:=True;
     try
           host:=url+':'+puerto+'/'+carpeta+'/sincroResurtido2.php';
           parametros:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           //conex.ReadTimeout:=15000;

           try

                parametros.Add('JSON='+articulo);
                parametros.Add('SITIO='+noti_sitio);

                intentos:=1;
                while intentos <=15 do begin
                     try
                          respuesta:=conex.Post(host,parametros);
                          Break;
                     except
                          on e:exception do begin
                               Error:='Error la subir sincronizacion: intento '+IntToStr(intentos)+' '+e.Message;
                               Inc(intentos);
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
                     Synchronize(informarEstadoestado);
                end;

           except
                on e:exception do begin
                     Result:=false;
                     error:='Error al sincronizar RESURTIDO '+e.Message;
                     SYNCHRONIZE(InformarEstadoEstado);
                end;
           end;

    finally
         if Assigned(parametros) then FreeAndNil(parametros);
         if Assigned(conex) then FreeAndNil(conex);
    end;
     Synchronize(informarEstadoestado);
end;

end.
