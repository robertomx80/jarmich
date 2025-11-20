unit UHiloSincro;

interface

uses
  IdBaseComponent,
  IdComponent, IdTCPConnection, IdTCPClient, IdHTTP,
  System.Classes,
  Data.DBXFirebird, Data.DB, Data.SqlExpr, Data.FMTBcd,System.SysUtils,windows,
  Vcl.ComCtrls,UTnsNames,Winapi.Messages,System.JSON,Vcl.Dialogs,Winapi.ShellAPI,
  Data.DBXJSONCommon,DateUtils
  ;

type
     Tregconteo = record
          CTDT_DOMINIO,
          CTDT_SITIO,
          CTDT_FECHA,
          CTDT_HORA,
          CTDT_ENTRAN_TOTAL,
          CTDT_SALEN_TOTAL ,
          CTDT_DUPLICADOS ,
          CTDT_PASSING ,
          CTDT_GENDER_UNKNOW ,
          CTDT_GENDER_MALE ,
          CTDT_GENDER_FEMALE ,
          CTDT_MASK_UNKNOW ,
          CTDT_MASK_YES ,
          CTDT_MASK_NO ,
          CTDT_AGE_UNKNOW ,
          CTDT_AGE_KID ,
          CTDT_AGE_CHILD ,
          CTDT_AGE_TEENANGER ,
          CTDT_AGE_YOUNG ,
          CTDT_AGE_PRIME ,
          CTDT_AGE_MIDDLE ,
          CTDT_AGE_MIDDLEAGED ,
          CTDT_AGE_OLD ,
          CTDT_GLASS_UNKNOW ,
          CTDT_GLASS_YES ,
          CTDT_GLASS_NO,
          CTDT_PROMEDIO_ENTRADA,
          CTDT_VENTA,
          CTDT_TICKETS,
          CTDT_TC_PROMEDIO,
          CTDT_ARTICULOS,
          CTDT_PIEZAS
           :string;
     end;

     TTSincronizacion = class(TThread)
     private
     { Private declarations }

          continuar:boolean;
//          errormsg:String;
          listacp:TStringList;
          error:string;


          jString:string;
          JArray:TJSONArray;
          JValue,ArrayElement: TJSonValue;

          JsonData:TJSONObject;
          JsonConteo:TJSONArray;
          JsonElement:TjsonObject;

          regconteo:TregConteo;

          url_sincro,
          puerto_sincro,
          carpeta_sincro,


          urlAcumula,
          puertoAcumula,
          carpetaAcumula:String;

          database:TSQLConnection;
          databaseS:TSQLConnection;
          conteo:boolean;

          //statusb:TStatusbar;

          procedure InformarEstadoEstado;


     public

          conexiones:TTnsNames;

          noti_sitio:string;

          urlActividad,
          puertoActividad,
          carpetaActividad:String;



     protected
          //database:TSQLConnection;
           //database,
           database2:TSQLConnection;

           q1,
           q2:TSQLQuery;

          procedure Execute; override;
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


procedure TTSincronizacion.Execute;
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

     mh1:TThread;

     registros:Integer;

     readserver:string;

     hosts:string;
     actual:integer;
         s:string;
         espera:integer;

     respuesta:String;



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

function notificarActividad(estado,mensaje:String):Boolean;
var
    conex:TIdHTTP;
    parametros_n:TStringList;
    continuar:Boolean;
    host,puerto,carpeta:string;



begin
     {try
           host:=urlActividad;
           puerto:= PuertoActividad;
           carpeta:=carpetaActividad;


           host:='http://'+host+':'+puerto+'/'+carpeta+'/notificasincro.php';
           parametros_n:=TStringList.create;
           conex:=TIdHTTP.Create(nil);
           conex.ReadTimeout:=2000;

           try
                parametros_n.Add('SITIO='+noti_sitio);
                parametros_n.Add('ESTADO='+estado);
                parametros_n.Add('MENSAJE='+mensaje);
                //conex.Post(host,parametros_n);
           except
                on e:exception do begin
                     //showmessage(e.Message+' 1');
                     Error :='Error al notificar estado al servidor '+e.Message;
                end;
           end;

     finally
          FreeAndNil(parametros_n);
          FreeAndNil(conex);
     end;
     Synchronize(informarEstadoestado);
     }

end;


begin
     try
           continuar:=true;
           mensaje:='Sitio: '+noti_sitio;
           Synchronize(informarestadoestado);

           if conexiones.validar('DEFAULT','DEFAULT') then begin
                while continuar do begin
                     if conexiones.obteneryconectar('JARMICH',database) then begin

                          q1:=TSQLQuery.Create(nil);
                          q1.SQLConnection:=database;

                          q2:=TSQLQuery.Create(nil);
                          q2.SQLConnection:=database;

                          continuar:=False;

                          MiLlave:=TStringList.Create;

                     end
                     else begin
                          continuar:=true;
                          error:='Error al conectar a la base JARMICH, esperando 30 segundos: '+conexiones.error;
                          notificarActividad('ERROR',error);
                          Synchronize(informarestadoestado);
                          Sleep(30000);
                     end;
                end;
           end;


           if conteo then begin
               mensaje:='Inicia proceso de sincronizacion de conteo';
               //notificarActividad('OK','Inicia proceso de sincronizacion');
               Synchronize(informarestadoestado);

               q1.Close;
               q1.SQL.Clear;
               q1.SQL.Add('SELECT * from TCONTEO_DATA where CTDT_SINCRO=''NO''');
               try
                    q1.Open;
               except
                    on e:exception do begin
                         showmessage(e.Message);
                    end;
               end;

               conex:=TIdHTTP.Create(nil);
               parametros:=Tstringlist.Create;
               Jsonconteo:=TJSONArray.Create;
               while not q1.Eof do begin
                    parametros.Clear;



                    regConteo:=Default(TregConteo);

                    with regconteo do begin
                         CTDT_DOMINIO:=q1.FieldByName('CTDT_DOMINIO').AsString;
                         CTDT_SITIO:=q1.FieldByName('CTDT_SITIO').AsString;
                         CTDT_FECHA:=formatdatetime('yyyy-mm-dd',q1.FieldByName('CTDT_FECHA').AsDateTime);
                         CTDT_HORA:=formatDateTime('hh:00',q1.FieldByName('CTDT_HORA').AsDateTime);
                         CTDT_ENTRAN_TOTAL :=q1.FieldByName('CTDT_ENTRAN_TOTAL').AsString;
                         CTDT_SALEN_TOTAL :=q1.FieldByName('CTDT_SALEN_TOTAL').AsString;
                         CTDT_DUPLICADOS :=q1.FieldByName('CTDT_DUPLICADOS').AsString;
                         CTDT_PASSING :=q1.FieldByName('CTDT_PASSING').AsString;
                         CTDT_GENDER_UNKNOW :=q1.FieldByName('CTDT_GENDER_UNKNOW').AsString;
                         CTDT_GENDER_MALE :=q1.FieldByName('CTDT_GENDER_MALE').AsString;
                         CTDT_GENDER_FEMALE :=q1.FieldByName('CTDT_GENDER_FEMALE').AsString;
                         CTDT_MASK_UNKNOW :=q1.FieldByName('CTDT_MASK_UNKNOW').AsString;
                         CTDT_MASK_YES :=q1.FieldByName('CTDT_MASK_YES').AsString;
                         CTDT_MASK_NO :=q1.FieldByName('CTDT_MASK_NO').AsString;
                         CTDT_AGE_UNKNOW :=q1.FieldByName('CTDT_AGE_UNKNOW').AsString;
                         CTDT_AGE_KID :=q1.FieldByName('CTDT_AGE_KID').AsString;
                         CTDT_AGE_CHILD :=q1.FieldByName('CTDT_AGE_CHILD').AsString;
                         CTDT_AGE_TEENANGER :=q1.FieldByName('CTDT_AGE_TEENANGER').AsString;
                         CTDT_AGE_YOUNG :=q1.FieldByName('CTDT_AGE_YOUNG').AsString;
                         CTDT_AGE_PRIME :=q1.FieldByName('CTDT_AGE_PRIME').AsString;
                         CTDT_AGE_MIDDLE :=q1.FieldByName('CTDT_AGE_MIDDLE').AsString;
                         CTDT_AGE_MIDDLEAGED :=q1.FieldByName('CTDT_AGE_MIDDLEAGED').AsString;
                         CTDT_AGE_OLD :=q1.FieldByName('CTDT_AGE_OLD').AsString;
                         CTDT_GLASS_UNKNOW :=q1.FieldByName('CTDT_GLASS_UNKNOW').AsString;
                         CTDT_GLASS_YES :=q1.FieldByName('CTDT_GLASS_YES').AsString;
                         CTDT_GLASS_NO :=q1.FieldByName('CTDT_GLASS_NO').AsString;
                         CTDT_PROMEDIO_ENTRADA :=q1.FieldByName('CTDT_PROMEDIO_ENTRADA').AsString;
                         CTDT_VENTA :=q1.FieldByName('CTDT_VENTA').AsString;
                         CTDT_TICKETS :=q1.FieldByName('CTDT_TICKETS').AsString;
                         CTDT_TC_PROMEDIO :=q1.FieldByName('CTDT_TC_PROMEDIO').AsString;
                         CTDT_ARTICULOS :=q1.FieldByName('CTDT_ARTICULOS').AsString;
                         CTDT_PIEZAS :=q1.FieldByName('CTDT_PIEZAS').AsString;

                         JsonElement:=TJSONObject.Create;
                         with jsonElement do begin
                              addpair('CTDT_DOMINIO',CTDT_DOMINIO);
                              addpair('CTDT_SITIO',CTDT_SITIO);
                              addpair('CTDT_FECHA',CTDT_FECHA);
                              addpair('CTDT_HORA',CTDT_HORA);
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
                         JsonConteo.AddElement(JsonElement);
                    end;

                    q1.next;

               end;

               parametros.Add('JSON='+Jsonconteo.toString);

                    try
                         respuesta:=conex.Post('http://egresos.ramomichelle.com:97/conteo/sincroConteo.php',parametros);

                    except
                         on e:exception do begin
                              showmessage(e.Message);
                         end;
                    end;

                    if respuesta <>'OK'  then begin
                       showmessage(respuesta);
                    end;


           end
           else begin
                mensaje:='Inicia proceso de sincronizacion';
                notificarActividad('OK','Inicia proceso de sincronizacion');
                Synchronize(informarestadoestado);

                urlAcumula:=fmain.configuracionJarmich('SINCRO','URL_ACUMULA',True,'http://ramomichelle.com','Url para subir acumulados');
                puertoAcumula:=fmain.configuracionJarmich('SINCRO','PUERTO_ACUMULA',True,'93','Puerto para acumulados');
                carpetaAcumula:=fmain.configuracionJarmich('SINCRO','CARPETA_ACUMULA',True,'jarmich','Carpeta para acumulados');

                continuar:=True;

                error:='';

                tablas:=TStringList.Create;


               //while not terminarejecucion do begin
                    //Buscar las consultar permanente
                    notificarActividad('OK','SINCRONIZANDO.....');

                    mensaje:='Buscanso Sincronizaciones pendientes';
                    Synchronize(informarestadoestado);

                    q1.Close;
                    q1.SQL.Clear;
                    q1.SQL.Add('select distinct COPD_TABLA TABLAS from tconsulta_permanente_det');
                    continuar:=True;

                    try
                         q1.Open;

                         tablas.Clear;

                         while not q1.Eof do begin
                              tablas.Add(q1.FieldByName('TABLAS').AsString);
                              q1.Next;
                         end;

                         mensaje:='Verificando tablas '+#13;
                         for i:=0 to tablas.Count-1 do begin
                              mensaje:=mensaje+tablas[i];
                              if i<tablas.Count-1 then
                                   mensaje:=mensaje+' ,';
                         end;
                         Synchronize(InformarEstadoEstado);

                    except
                         on e:exception do begin
                              //showmessage(e.Message+' 2');
                              error:='Error al obtner las tablas de consultas permanentes: '+e.Message+': '+q1.SQL.Text;
                              continuar:=false;
                              notificarActividad('ERROR',error);
                              Synchronize(informarestadoestado);
                         end;
                    end;

                    if continuar then begin
                         for i:=0 to tablas.Count-1 do begin
                              continuar:=True;
                              mensaje:='Verificando : '+tablas[i];
                              Synchronize(informarestadoestado);

                              q1.Close;
                              q1.SQL.Clear;
                              q1.SQL.Add('SELECT * from '+tablas[i]+' where SINCRO=''NO''');

                              lllave:='';

                              try
                                   q1.Open;
                                   registros:=0;
                                   while not q1.eof do begin
                                        Inc(registros);
                                        q1.Next
                                   end;
                                   q1.Close;
                                   q1.Open;

                                   //No hay nada que sincronizar
                                   if registros=0 then begin
                                        mensaje:='No hay registros para sincronizar';
                                        Synchronize(informarestadoestado);
                                        continuar:=False;
                                   end
                                   else begin
                                        mensaje:='Sincronizando '+inttostr(registros)+' registros de '+tablas[i];
                                        Synchronize(informarestadoestado);
                                   end;

                              except
                                   on e:exception do begin
                                        //showmessage(e.Message+' 3');
                                        continuar:=False;
                                        error:='Error al obtner los registros por sincronizar '+e.Message;
                                        notificarActividad('ERROR',error);
                                        Synchronize(informarestadoestado);
                                   end;
                              end;

                              if continuar  then begin
                                   //Obtner Llaves por tablas
                                   q2.Close;
                                   q2.SQL.Clear;
                                   q2.SQL.Add('select  ix.rdb$index_name as index_name, sg.rdb$field_name as field_name, rc.rdb$relation_name as table_name');
                                   q2.SQL.Add('from  rdb$indices ix left join rdb$index_segments sg on ix.rdb$index_name = sg.rdb$index_name  left join rdb$relation_constraints rc on rc.rdb$index_name = ix.rdb$index_name');
                                   q2.SQL.Add('where rc.rdb$constraint_type = ''PRIMARY KEY'' and rc.rdb$relation_name='''+tablas[i]+'''');

                                   try
                                        q2.Open;

                                        while not q2.eof do begin

                                             MiLlave.Add(q2.FieldByName('field_name').asString);

                                             lllave:=lllave+q2.FieldByName('field_name').asString;


                                             q2.Next;
                                             if not q2.Eof then
                                                  lllave:=lllave+'@#';

                                        end;


                                   except
                                        on e:exception do begin
                                             //showmessage(e.Message+' 4');
                                             continuar:=false;
                                             error:='Error al obtner la llave de la tabla '+tablas[i]+' '+e.Message;
                                             notificarActividad('ERROR',error);
                                             Synchronize(informarestadoestado);
                                        end;
                                   end;

                                   if continuar then begin
                                         Builder:=TJSONObject.Create;
                                         campos:=TStringList.Create;
                                         q1.GetFieldNames(campos);
                                         //ShowMessage(IntToStr(q1.FieldCount));

                                         actual:=0;
                                         while not q1.Eof and continuar do begin

                                              lcampo:='';
                                              lvalores:='';

                                              for ia:=0 to campos.Count-1 do begin
                                                   try
                                                        case q1.Fields[ia].DataType of
                                                             ftString,ftInteger:Builder.AddPair(campos[ia],q1.Fields[ia].AsString);
                                                             ftdate:Builder.AddPair(campos[ia],FormatDateTime('yyyy-mm-dd',q1.Fields[ia].AsDateTime));
                                                             ftDateTime:Builder.AddPair(campos[ia],FormatDateTime('yyyy-mm-dd hh:mm:ss',q1.Fields[ia].AsDateTime))
                                                             else Builder.AddPair(campos[ia],Formatfloat('.0000',q1.Fields[ia].Asfloat));
                                                        end;
                                                   except
                                                        on e:exception do begin
                                                              //showmessage(e.Message+' 5');
                                                              error:='Error al determinar el tipo de campo '+e.Message;
                                                              notificarActividad('ERROR',error);
                                                              Synchronize(InformarEstadoEstado);
                                                        end;
                                                   end;
                                                   lcampo:=lcampo+campos[ia];
                                                   if ia<campos.Count-1 then
                                                        lcampo:=lcampo+'@#';

                                              end;

                                              try
                                                        parametros:=TstringList.Create;
                                                        s:='1';
                                                        parametros.Add('tabla='+tablas[i]);
                                                        parametros.add('llave='+lllave);
                                                        parametros.Add('campos='+lcampo);
                                                        parametros.Add('registro='+Builder.ToString);
                                                        s:='2';


                                                        conex:=TIdHTTP.Create(nil);
                                                        //conex.ReadTimeout:=15000;
                                                        s:='3';
                                                        hosts:=urlAcumula+':'+puertoAcumula+'/'+carpetaAcumula+'/sincro.php';
                                                        s:='4';

                                                        //readserver:=conex.Post('http://corporativomichelle.com/jarmich/sincro.php',parametros);
                                                        //conex.ReadTimeout:=5000;
                                                        s:='5';
                                                        readserver:=conex.Post(hosts,parametros);

                                                        s:='6';

                                                        if Pos('@OK-MICH@',readserver) >0 then begin
                                                             try
                                                                   mywhere:=readserver;
                                                                   Delete(mywhere,1,pos('#WHERE#',mywhere)+6);
                                                                   mywhere:=Copy(mywhere,1,Pos('#@#',mywhere)-1);
                                                                   q2.Close;
                                                                   q2.SQL.Clear;
                                                                   q2.SQL.Add('update '+tablas[i]+' set sincro=''SI''');
                                                                   q2.SQL.Add(mywhere);
                                                                   q2.ExecSQL;;
                                                             except
                                                                  on e:exception do begin
                                                                       //showmessage(e.Message+' 6');
                                                                       error:='Error al marcar el registro como sincronizado '+e.Message;
                                                                       notificarActividad('ERROR',error);
                                                                       Synchronize(informarestadoestado);
                                                                  end;
                                                             end;
                                                             s:='7';
                                                        end
                                                        else begin
                                                             Error:='Respuesta no satisfactoria del servidor: '+readserver;
                                                             Synchronize(informarestadoestado);
                                                        end;


                                                        s:='8';
                                                        FreeAndNil(conex);
                                                        s:='9';
                                                        FreeAndNil(parametros);
                                                        s:='10';

                                                        Inc(actual);
                                                        mensaje:='Registro '+inttostr(actual)+' de '+inttostr(registros);
                                                        Synchronize(InformarEstadoEstado);
                                                        q1.Next;
                                              except
                                                   on e:exception do begin
                                                        //showmessage(e.Message+' 7');
                                                        //showmessage(parametros.text+' '+s);
                                                        error:='Error al sincronizar '+e.Message;
                                                        notificarActividad('ERROR',error);
                                                        Synchronize(informarestadoestado);

                                                        espera:=(10+Random(50));
                                                        mensaje:='Esperando : '+FormatFloat('0',espera/1000)+' Segundos';

                                                        Synchronize(informarestadoestado);
                                                        sleep(espera);
                                                   end;
                                              end;
                                         end;
                                   end;
                              end;
                         end;
                    end;

                    mensaje:='Sincronizacion Terminada';
                    notificarActividad('OK',mensaje);
                    Synchronize(informarestadoestado);



          end;

     except
          on e:EXception do begin
              error:='Error en la ejecucion del hilo de consultas permanentes: '+e.Message;
              mensaje:='Sincronizacion Terminada';
              notificarActividad('ERROR',mensaje);
              Synchronize(informarestadoestado);
          end;
     end;


     FreeAndNil(listacp);

     database.Close;
     database.CloseDataSets;

     q1.Close;

     FreeAndNil(database);
     FreeAndNil(q1);

     Synchronize(informarEstadoestado);

     Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );
end;

procedure TTSincronizacion.InformarEstadoEstado;
begin
      if Fmain.msincro.Lines.Count>1000 then
           Fmain.msincro.Clear;

      fmain.lblsincro.Caption:=urlAcumula+':'+puertoAcumula+'/'+carpetaAcumula+'/sincro.php';
      if error<>'' then begin
        fmain.msincro.Lines.Add(FormatDateTime('DD/MM/YYYY hh:nn:ss',now));
        fmain.msincro.Lines.Add(error);
        Fmain.msincro.Lines.Add(formatdatetime('hh:mm:ss',now)+' - ***********************');
        error:='';
     end;

     if mensaje<>'' then begin
        fmain.msincro.Lines.Add(error);
        fmain.msincro.Lines.Add(mensaje);
        Fmain.msincro.Lines.Add(formatdatetime('hh:mm:ss',now)+' - ***********************');
        mensaje:='';
     end;
end;


end.
