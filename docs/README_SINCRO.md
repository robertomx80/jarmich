# Procedimiento de Sincronización de Indicadores

Este documento describe el procedimiento implementado para sincronizar los registros de las tablas `TINDIC_METAS` y `TINDIC_AVANCE` con un servidor remoto a través del endpoint PHP.

## Descripción General

El procedimiento de sincronización permite enviar los datos locales de indicadores (metas y avances) a un servidor remoto para mantener la consistencia de datos entre diferentes sistemas.

## Archivos Implementados

### 1. UTHAgente.pas
Se han agregado las siguientes funcionalidades:
- **Procedimiento `SincronizarIndicadores`**: Proceso principal de sincronización
- **Función `EnviarDatosAlEndpoint`**: Envío HTTP de datos al servidor remoto
- **Llamada automática**: Se ejecuta automáticamente al finalizar el procesamiento diario

### 2. docs/avances.php
Endpoint PHP que recibe los datos y realiza UPSERT en las tablas:
- Acepta datos de metas y avances por POST
- Valida los datos recibidos
- Realiza operaciones UPSERT en las tablas correspondientes
- Retorna respuesta JSON con el resultado

### 3. docs/configuracion_sincro.sql
Script SQL para configurar la sincronización:
- Agrega campos de control de sincronización
- Configura URL del endpoint
- Configura sitio local
- Marca registros existentes para sincronización

## Funcionamiento

### Proceso de Sincronización

1. **Lectura de registros pendientes**: Se consultan los registros donde `IM_SINCRO = 'NO'` y `IA_SINCRO = 'NO'`
2. **Preparación de datos**: Se combinan los datos de metas y avances para la misma fecha
3. **Envío HTTP**: Se envían los datos al endpoint remoto usando POST
4. **Actualización de estado**: Si la sincronización es exitosa, se marca como `SINCRO = 'SI'`

### Parámetros Enviados

El endpoint recibe los siguientes parámetros:
- `sitio`: Código del sitio
- `fecha`: Fecha y hora del registro
- `im_venta`: Meta de venta
- `im_ticket`: Meta de ticket
- `im_pzasxticket`: Meta de piezas por ticket
- `im_tprom`: Meta de ticket promedio
- `im_tconversion`: Meta de tasa de conversión
- `av_venta`: Avance de venta
- `av_ticket`: Avance de ticket
- `av_pzasxticket`: Avance de piezas por ticket
- `av_tprom`: Avance de ticket promedio
- `av_tconversion`: Avance de tasa de conversión
- `av_prospectos`: Avance de prospectos

## Configuración

### 1. Ejecutar script de configuración
```sql
-- Ejecutar el contenido de docs/configuracion_sincro.sql
```

### 2. Configurar URL del endpoint
Actualizar la configuración `ENDPOINT_SINCRO` en la tabla `TCONFIGURACION`:
```sql
UPDATE TCONFIGURACION
SET CONF_VALOR = 'http://tu-servidor.com/docs/avances.php'
WHERE CONF_REGISTRO = 'ENDPOINT_SINCRO';
```

### 3. Configurar sitio local
Actualizar la configuración `SITIO_LOCAL` con el código correcto del sitio:
```sql
UPDATE TCONFIGURACION
SET CONF_VALOR = 'TU_CODIGO_SITIO'
WHERE CONF_REGISTRO = 'SITIO_LOCAL';
```

## Monitoreo

El procedimiento genera logs en el memo de la aplicación principal que incluyen:
- Inicio y fin de la sincronización
- Progreso de registros sincronizados
- Errores de conexión o envío
- URLs y respuestas del endpoint

## Consideraciones de Seguridad

1. **Validación de datos**: El endpoint valida todos los parámetros numéricos
2. **Verificación de sitio**: Se verifica que el sitio esté registrado en `TSITIO`
3. **Manejo de errores**: Se capturan y registran todos los errores
4. **Transacciones**: Se asegura la integridad de datos con transacciones

## Solución de Problemas

### Error de conexión
- Verificar que la URL del endpoint sea accesible
- Comprobar configuración de red y firewall
- Revisar logs del servidor web

### Error de datos inválidos
- Verificar formato de fecha (debe ser YYYY-MM-DD HH:MM:SS)
- Comprobar que los valores numéricos sean válidos
- Revisar logs del endpoint para detalles específicos

### Error de sitio no encontrado
- Verificar que el sitio esté registrado en la tabla `TSITIO`
- Comprobar configuración `SITIO_LOCAL`

## Mantenimiento

### Reiniciar sincronización
Para marcar todos los registros como no sincronizados:
```sql
UPDATE TINDIC_METAS SET IM_SINCRO = 'NO';
UPDATE TINDIC_AVANCE SET IA_SINCRO = 'NO';
```

### Verificar estado de sincronización
```sql
-- Registros pendientes de sincronización
SELECT COUNT(*) FROM TINDIC_METAS WHERE IM_SINCRO = 'NO';
SELECT COUNT(*) FROM TINDIC_AVANCE WHERE IA_SINCRO = 'NO';

-- Registros ya sincronizados
SELECT COUNT(*) FROM TINDIC_METAS WHERE IM_SINCRO = 'SI';
SELECT COUNT(*) FROM TINDIC_AVANCE WHERE IA_SINCRO = 'SI';