-- Script de configuración para la sincronización de indicadores
-- Ejecutar este script para preparar las tablas para la sincronización

-- Agregar campo de sincronización a TINDIC_METAS si no existe
ALTER TABLE TINDIC_METAS ADD IM_SINCRO VARCHAR(2) CHARACTER SET NONE DEFAULT 'NO' NOT NULL COLLATE NONE;

-- Agregar campo de sincronización a TINDIC_AVANCE si no existe
ALTER TABLE TINDIC_AVANCE ADD IA_SINCRO VARCHAR(2) CHARACTER SET NONE DEFAULT 'NO' NOT NULL COLLATE NONE;

-- Insertar configuración del endpoint de sincronización (ajustar la URL según sea necesario)
INSERT INTO TCONFIGURACION (CONF_MASTER, CONF_REGISTRO, CONF_COMENTARIO, CONF_VALOR, SINCRONIZADO)
VALUES ('PRINCIPAL', 'ENDPOINT_SINCRO', 'URL del endpoint para sincronización de indicadores', 'http://localhost/docs/avances.php', 'N');

-- Insertar configuración del sitio local (debe coincidir con el sitio real)
INSERT INTO TCONFIGURACION (CONF_MASTER, CONF_REGISTRO, CONF_COMENTARIO, CONF_VALOR, SINCRONIZADO)
VALUES ('PRINCIPAL', 'SITIO_LOCAL', 'Código del sitio local para sincronización', 'SITIO_001', 'N');

-- Marcar todos los registros existentes como no sincronizados para que se sincronicen
UPDATE TINDIC_METAS SET IM_SINCRO = 'NO' WHERE IM_SINCRO IS NULL OR IM_SINCRO = '';
UPDATE TINDIC_AVANCE SET IA_SINCRO = 'NO' WHERE IA_SINCRO IS NULL OR IA_SINCRO = '';

COMMIT;