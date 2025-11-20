# Mejora en la Función `conteopordia` - Detección de Cambios

## Fecha: 2025-11-10
## Versión: 2.0.6.0

---

## 📋 **Resumen de Cambios**

Se modificó la función `conteopordia` en [Umain.pas](../Umain.pas) para **evitar actualizaciones innecesarias** cuando no hay cambios reales en los datos de cámara o ventas.

### Problema Original
El timer activaba la sincronización cada 3 minutos, provocando escrituras constantes a la base de datos **incluso cuando no había cambios** en los datos desde la última sincronización.

### Solución Implementada
Sistema de **detección de cambios mediante checksums MD5** que compara los datos actuales con los de la última sincronización antes de escribir a la base de datos.

---

## 🔧 **Cambios Técnicos**

### 1. Nueva Tabla: `TCONTEO_CACHE`

Se creó una tabla para almacenar los checksums de la última sincronización:

```sql
CREATE TABLE TCONTEO_CACHE (
  CTCA_DOMINIO VARCHAR(20) NOT NULL,
  CTCA_SITIO VARCHAR(10) NOT NULL,
  CTCA_FECHA DATE NOT NULL,
  CTCA_HORA VARCHAR(10) NOT NULL,
  CTCA_CHECKSUM_CAMARA VARCHAR(32),     -- MD5 de datos de cámara
  CTCA_CHECKSUM_VENTAS VARCHAR(32),     -- MD5 de datos de ventas
  CTCA_ULTIMA_ACTUALIZACION TIMESTAMP,  -- Timestamp de última actualización
  PRIMARY KEY (CTCA_DOMINIO, CTCA_SITIO, CTCA_FECHA, CTCA_HORA)
);
```

**Script de creación**: [docs/TCONTEO_CACHE.sql](TCONTEO_CACHE.sql)

**⚡ Creación Automática**: La tabla se crea automáticamente en el inicio de la aplicación si no existe (ver función `crearTablaCacheConteo`).

---

### 2. Función de Creación Automática de Tabla

#### `crearTablaCacheConteo(): Boolean`
Verifica si la tabla `TCONTEO_CACHE` existe y la crea automáticamente si no existe.

**Características:**
- Se ejecuta automáticamente al iniciar la aplicación (en `TIniciarTimer`)
- Consulta el catálogo del sistema Firebird (`RDB$RELATIONS`)
- Crea la tabla principal con su primary key
- Crea índices para optimizar consultas
- Maneja errores de forma segura (no detiene la aplicación si falla)
- Registra en logs todas las operaciones

**Ubicación en código**: [Umain.pas:1461-1575](../Umain.pas#L1461-L1575)

**Log de salida:**
```
Verificando tabla TCONTEO_CACHE
Tabla TCONTEO_CACHE no existe, creando...
Tabla TCONTEO_CACHE creada exitosamente
Índices de TCONTEO_CACHE creados exitosamente
```

---

### 3. Nuevas Funciones Auxiliares

#### `CalcularMD5(texto: string): string`
Calcula el hash MD5 de una cadena de texto.

```pascal
function CalcularMD5(const texto: string): string;
var
  md5: TIdHashMessageDigest5;
begin
  md5 := TIdHashMessageDigest5.Create;
  try
    Result := LowerCase(md5.HashStringAsHex(texto));
  finally
    md5.Free;
  end;
end;
```

#### `GenerarChecksumCamara(MatchElement: IXMLNode): string`
Genera un checksum MD5 de todos los datos de conteo de la cámara:
- Conteos (entrada, salida, duplicados, passing)
- Género (unknown, male, female)
- Mascarilla (unknown, yes, no)
- Edad (9 grupos)
- Lentes (unknown, yes, no)
- Tasa de entrada

#### `GenerarChecksumVentas(venta, tickets, prom, articulos, piezas: string): string`
Genera un checksum MD5 de los datos de ventas:
- Venta total
- Cantidad de tickets
- Ticket promedio
- Artículos vendidos
- Piezas vendidas

---

### 3. Modificaciones en `conteopordia`

#### **a) Nuevas Variables**

```pascal
var
  qCache: TsqlQuery;  // Query para tabla de cache
  // Variables para detección de cambios
  checksumCamara, checksumVentas: string;
  checksumCamaraAnterior, checksumVentasAnterior: string;
  haycambiosCamara, hayCambiosVentas: boolean;
  registrosActualizados, registrosOmitidos: integer;
```

#### **b) Nuevo Unit en Uses**

```pascal
uses
  ..., IdHashMessageDigest;  // Para calcular MD5
```

---

### 4. Flujo de Detección de Cambios

#### **Para Datos de Cámara:**

```pascal
// 1. Calcular checksum de datos actuales
checksumCamara := GenerarChecksumCamara(MatchElements);

// 2. Obtener checksum anterior desde cache
qCache.SQL.Add('SELECT CTCA_CHECKSUM_CAMARA FROM TCONTEO_CACHE');
qCache.SQL.Add('WHERE CTCA_DOMINIO = ''' + dominio + '''');
qCache.SQL.Add('AND CTCA_SITIO = ''' + sitio + '''');
qCache.SQL.Add('AND CTCA_FECHA = ''' + fecha + '''');
qCache.SQL.Add('AND CTCA_HORA = ''' + laHora + '''');
qCache.Open;

// 3. Comparar checksums
haycambiosCamara := (checksumCamara <> checksumCamaraAnterior) or (checksumCamaraAnterior = '');

// 4. Solo actualizar si hay cambios
if haycambiosCamara then begin
    // ... ejecutar UPDATE OR INSERT ...

    // 5. Actualizar cache con nuevo checksum
    qCache.SQL.Add('UPDATE OR INSERT INTO TCONTEO_CACHE (...)');
    qCache.SQL.Add('VALUES (..., ''' + checksumCamara + ''', CURRENT_TIMESTAMP)');
    qCache.ExecSQL;

    Inc(registrosActualizados);
end
else begin
    Inc(registrosOmitidos);
end;
```

#### **Para Datos de Ventas:**

El mismo flujo se aplica para:
1. **Datos financieros** (venta, tickets, ticket promedio)
2. **Datos de productos** (artículos, piezas)

---

## 📊 **Logging Mejorado**

Se agregó logging para indicar cuántos registros se omitieron:

```pascal
if registrosOmitidos > 0 then
    addlogmain('Conteo cámara: ' + IntToStr(registrosActualizados) +
               ' registros actualizados, ' + IntToStr(registrosOmitidos) +
               ' omitidos (sin cambios)');
```

**Ejemplo de salida:**
```
Conteo cámara: 8 registros actualizados, 16 omitidos (sin cambios)
```

---

## ✅ **Beneficios**

### 1. **Reducción de Escrituras a Base de Datos**
- Antes: 24 escrituras cada 3 minutos (1 por hora del día)
- Después: Solo escrituras cuando hay cambios reales
- **Ahorro estimado**: 70-90% de escrituras innecesarias

### 2. **Mejor Rendimiento**
- Menos carga en Firebird
- Menor uso de I/O de disco
- Menor latencia en sincronizaciones

### 3. **Logs Más Limpios**
- Se informa claramente cuando se omiten actualizaciones
- Fácil identificación de períodos sin actividad

### 4. **Reducción de Lock Contention**
- Menos bloqueos de tabla
- Mejor concurrencia con otros procesos

---

## 🔍 **Casos de Uso**

### Escenario 1: Tienda Cerrada (Noche)
- **Antes**: 480 escrituras por hora (20 sincronizaciones × 24 horas)
- **Después**: ~0-2 escrituras por hora (solo cambios en ventas nocturnas si las hay)
- **Mejora**: >95%

### Escenario 2: Hora Pico con Mucha Actividad
- **Antes**: 480 escrituras por hora
- **Después**: 480 escrituras por hora (hay cambios reales)
- **Mejora**: 0% (como debe ser, hay datos nuevos)

### Escenario 3: Hora Normal con Actividad Moderada
- **Antes**: 480 escrituras por hora
- **Después**: ~200-300 escrituras por hora (solo horas con cambios)
- **Mejora**: ~40-60%

---

## 🚀 **Instrucciones de Despliegue**

### Paso 1: Compilar el Proyecto

**Nota**: ⚡ Ya no es necesario crear manualmente la tabla `TCONTEO_CACHE`. La aplicación la crea automáticamente al iniciar.

```bash
msbuild Jarmich.dproj /p:Config=Release /p:Platform=Win32 /t:Build
```

### Paso 2: Desplegar

1. Detener servicio/aplicación Jarmich
2. Hacer backup del ejecutable actual
3. Copiar nuevo `Jarmich.exe`
4. Reiniciar servicio/aplicación

### Paso 3: Verificar Creación Automática de Tabla

Al iniciar, revisar logs para mensajes como:
```
Verificando tabla TCONTEO_CACHE
Tabla TCONTEO_CACHE no existe, creando...
Tabla TCONTEO_CACHE creada exitosamente
Índices de TCONTEO_CACHE creados exitosamente
```

O si la tabla ya existe:
```
Verificando tabla TCONTEO_CACHE
Tabla TCONTEO_CACHE ya existe
```

### Paso 4: Verificar Funcionamiento

Revisar logs durante sincronizaciones para mensajes como:
```
Conteo cámara: X registros actualizados, Y omitidos (sin cambios)
```

---

### ⚠️ Creación Manual (Opcional)

Si prefieres crear la tabla manualmente antes del despliegue:

```bash
isql -user SYSDBA -password masterkey JARMICH.FDB
SQL> INPUT docs/TCONTEO_CACHE.sql
SQL> COMMIT;
SQL> QUIT;
```

**Nota**: Esto es opcional, la aplicación creará la tabla automáticamente si no existe.

---

## 🧪 **Testing**

### Test 1: Primera Sincronización
✅ Debe actualizar todos los registros (no hay cache)

### Test 2: Sincronización Sin Cambios
✅ Debe omitir todos los registros

### Test 3: Sincronización Con Cambios Parciales
✅ Debe actualizar solo los registros con cambios

### Test 4: Error en Tabla Cache
✅ Debe asumir cambios y actualizar (modo seguro)

---

## 🔧 **Mantenimiento**

### Limpiar Cache Antiguo

Para liberar espacio, se puede limpiar cache de fechas antiguas:

```sql
DELETE FROM TCONTEO_CACHE
WHERE CTCA_FECHA < CURRENT_DATE - 30;  -- Eliminar cache > 30 días
COMMIT;
```

### Resetear Cache (Forzar Sincronización)

Si se necesita forzar una sincronización completa:

```sql
DELETE FROM TCONTEO_CACHE;
COMMIT;
```

---

## 📝 **Notas Adicionales**

### Correcciones Incluidas

Además de la detección de cambios, se corrigió:

1. **Error de sintaxis en línea 1105-1106**:
   ```pascal
   // ANTES (error):
   q.Close;q.
   SQL.Clear;

   // DESPUÉS (correcto):
   q.Close;
   q.SQL.Clear;
   ```

2. **Limpieza de recursos**: Se agregó `qCache` al bloque finally

### Consideraciones de Seguridad

⚠️ **Pendiente**: Las consultas SQL aún usan concatenación de strings. Se recomienda migrar a consultas parametrizadas en una futura actualización.

---

## 🔗 **Archivos Modificados**

1. **[Umain.pas](../Umain.pas)** - Función `conteopordia` modificada
2. **[docs/TCONTEO_CACHE.sql](TCONTEO_CACHE.sql)** - Script de creación de tabla
3. **[docs/MEJORA_CONTEOPORDIA.md](MEJORA_CONTEOPORDIA.md)** - Esta documentación

---

## 👤 **Autor**

Modificación realizada por: Claude Code
Fecha: 2025-11-10
Ticket/Issue: Mejora en sincronización de conteo - Evitar actualizaciones innecesarias

---

## 📞 **Soporte**

Para dudas o problemas con esta mejora:
1. Revisar logs en: `Win32/Release/LOGS/JARMICH/`
2. Verificar que tabla `TCONTEO_CACHE` existe
3. Comprobar que `IdHashMessageDigest` está disponible en Indy

---

**Fin del Documento**
