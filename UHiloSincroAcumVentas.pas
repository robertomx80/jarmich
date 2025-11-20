unit UHiloSincroAcumVentas;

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

     TTSincronizacionAcumEgr = class(TThread)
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

          conexionesEGR:TTnsNames;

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


procedure TTSincronizacionAcumEgr.Execute;
var
     continuar:Boolean;

     MiLlave:TStringList;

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


begin
     try
           continuar:=true;
           mensaje:='Sitio: '+noti_sitio;
           Synchronize(informarestadoestado);

           while continuar do begin
               if conexionesEGR.obteneryconectar('JARMICH',database) then begin

                    q1:=TSQLQuery.Create(nil);
                    q1.SQLConnection:=database;

                    q2:=TSQLQuery.Create(nil);
                    q2.SQLConnection:=database;



                    MiLlave:=TStringList.Create;

                    break;

               end
               else begin
                    continuar:=true;
                    error:='Error al conectar a la base JARMICH, esperando 30 segundos: '+conexionesEGR.error;
                    Synchronize(informarestadoestado);
                    Sleep(30000);
               end;
           end;


           if continuar then begin
                mensaje:='Inicia proceso de sincronizacion';
                Synchronize(informarestadoestado);

                urlAcumula:=fmain.configuracionJarmich('SINCROACUMEGR','URL_ACUMULA',True,'http://ramomichelle.com','Url para subir acumulados');
                puertoAcumula:=fmain.configuracionJarmich('SINCROACUMEGR','PUERTO_ACUMULA',True,'93','Puerto para acumulados');
                carpetaAcumula:=fmain.configuracionJarmich('SINCROACUMEGR','CARPETA_ACUMULA',True,'jarmich','Carpeta para acumulados');

                continuar:=True;

                error:='';


                         mensaje:='Buscand Sincronizaciones pendientes';
                         Synchronize(informarestadoestado);

                         continuar:=True;

                         q1.Close;
                         q1.SQL.Clear;
                         q1.SQL.Add('SELECT * from TJM_ACUM_VENTAS where SINCROEGR=''NO''');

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
                                   mensaje:='Sincronizando '+inttostr(registros)+' registros de TJM_ACUM_VENTAS';
                                   Synchronize(informarestadoestado);
                              end;

                         except
                              on e:exception do begin
                                   //showmessage(e.Message+' 3');
                                   continuar:=False;
                                   error:='Error al obtner los registros por sincronizar '+e.Message;
                                   Synchronize(informarestadoestado);
                              end;
                         end;

                         if continuar  then begin
                              //Obtner Llaves por tablas
                              q2.Close;
                              q2.SQL.Clear;
                              q2.SQL.Add('select  ix.rdb$index_name as index_name, sg.rdb$field_name as field_name, rc.rdb$relation_name as table_name');
                              q2.SQL.Add('from  rdb$indices ix left join rdb$index_segments sg on ix.rdb$index_name = sg.rdb$index_name  left join rdb$relation_constraints rc on rc.rdb$index_name = ix.rdb$index_name');
                              q2.SQL.Add('where rc.rdb$constraint_type = ''PRIMARY KEY'' and rc.rdb$relation_name=''TJM_ACUM_VENTAS''');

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
                                        error:='Error al obtner la llave de la tabla TJM_ACUM_VENTAS '+e.Message;
                                        Synchronize(informarestadoestado);
                                   end;
                              end;

                              if continuar then begin
                                   Builder:=TJSONObject.Create;
                                   campos:=TStringList.Create;
                                   q1.GetFieldNames(campos);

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
                                                  else
                                                       Builder.AddPair(campos[ia],Formatfloat('.0000',q1.Fields[ia].Asfloat));
                                                  end;
                                             except
                                                  on e:exception do begin
                                                       //showmessage(e.Message+' 5');
                                                       error:='Error al determinar el tipo de campo '+e.Message;

                                                       Synchronize(InformarEstadoEstado);
                                                  end;
                                             end;
                                             lcampo:=lcampo+campos[ia];

                                             if ia<campos.Count-1 then
                                                  lcampo:=lcampo+'@#';

                                        end;

                                        try
                                             parametros:=TstringList.Create;

                                              parametros.Add('tabla=TJM_ACUM_VENTAS');
                                              parametros.add('llave='+lllave);
                                              parametros.Add('campos='+lcampo);
                                              parametros.Add('registro='+Builder.ToString);

                                              conex:=TIdHTTP.Create(nil);
                                              hosts:=urlAcumula+':'+puertoAcumula+'/'+carpetaAcumula+'/sincroAcumEgr.php';
                                              readserver:=conex.Post(hosts,parametros);

                                              if Pos('@OK-MICH@',readserver) >0 then begin
                                                  try
                                                       mywhere:=readserver;
                                                       Delete(mywhere,1,pos('#WHERE#',mywhere)+6);
                                                       mywhere:=Copy(mywhere,1,Pos('#@#',mywhere)-1);
                                                       q2.Close;
                                                       q2.SQL.Clear;
                                                       q2.SQL.Add('update TJM_ACUM_VENTAS set SINCROEGR=''SI''');
                                                       q2.SQL.Add(mywhere);
                                                       q2.ExecSQL;;
                                                  except
                                                       on e:exception do begin
                                                            error:='Error al marcar el registro como sincronizado '+e.Message;
                                                            Synchronize(informarestadoestado);
                                                       end;
                                                  end;
                                              end
                                              else begin
                                                  Error:='Respuesta no satisfactoria del servidor: '+readserver;
                                                  Synchronize(informarestadoestado);
                                              end;


                                              FreeAndNil(conex);
                                              FreeAndNil(parametros);
                                              Inc(actual);
                                              mensaje:='Registro '+inttostr(actual)+' de '+inttostr(registros);
                                              Synchronize(InformarEstadoEstado);
                                              q1.Next;
                                        except
                                             on e:exception do begin
                                                  error:='Error al sincronizar '+e.Message;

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

                         mensaje:='Sincronizacion Terminada';
                         Synchronize(informarestadoestado);
           end;

     except
          on e:EXception do begin
              error:='Error en la ejecucion del hilo de consultas permanentes: '+e.Message;
              mensaje:='Sincronizacion Terminada';

              Synchronize(informarestadoestado);
          end;
     end;


     FreeAndNil(listacp);

     if Assigned(database) then begin database.Close; database.CloseDataSets; end;

     if Assigned(q1) then q1.Close;

     FreeAndNil(database);
     FreeAndNil(q1);

     Synchronize(informarEstadoestado);

     conexionesEGR:=nil;

     Synchronize(nil,procedure
                    begin
                         fmain.AddLogHilos('Terminando hilo '+self.ClassName);
                         fmain.hiloTerminado(self.ClassName,incSecond(now,20),10);
                    end
           );
end;

procedure TTSincronizacionAcumEgr.InformarEstadoEstado;
var
  localError, localMensaje, localUrl: string;
begin
  // Copiar variables localmente para evitar problemas de concurrencia
  localError := error;
  localMensaje := mensaje;
  localUrl := urlAcumula + ':' + puertoAcumula + '/' + carpetaAcumula + '/sincro.php';

  // THREAD-SAFE: Usar TThread.Queue para actualizar UI de forma segura
  TThread.Queue(nil, procedure
  begin
    if Fmain.msincro.Lines.Count > 1000 then
      Fmain.msincro.Clear;

    fmain.lblsincro.Caption := localUrl;
    fmain.msincro.Lines.Add('ACUMVENTAS_EGRESOS');

    if localError <> '' then begin
      fmain.msincro.Lines.Add(FormatDateTime('DD/MM/YYYY hh:nn:ss', now));
      fmain.msincro.Lines.Add(localError);
      Fmain.msincro.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;

    if localMensaje <> '' then begin
      fmain.msincro.Lines.Add(localMensaje);
      Fmain.msincro.Lines.Add(formatdatetime('hh:mm:ss', now) + ' - ***********************');
    end;
  end);

  // Limpiar variables después de mostrar
  if localError <> '' then
    error := '';
  if localMensaje <> '' then
    mensaje := '';
end;


end.
