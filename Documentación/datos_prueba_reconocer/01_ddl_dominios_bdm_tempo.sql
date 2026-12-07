-- Redshift DEV: tablas de dominio de Reconocer en bdm_tempo, que son las que leen los SP del batch
-- (sp_rcncr_btch_rdshft_pgm). Estructura tomada de bdm_datos.mat_* en la rama qa/SLCOPRBA-1353 de
-- Calculo_Reconocer/db_rcncr_btch_rdshft_strct (archivos 30, 34, 35, 36, 37, 38 y 39 de deploy/redshift/SLCOPRBA-1353/SQL).
-- Las 7 tablas: mat_info_basica, mat_info_ubicacion, mat_ubicacion_agregada, mat_info_contactabilidad,
-- mat_info_actividad_economica, mat_info_punto_interes, mat_info_movilidad.
-- Ademas se aseguran los catalogos que usan los SP: cat_tipo_punto_interes y mock_numeros (repo strct, rama 1580).
--
-- Paso 1 (respaldo) y paso 2 (DROP) son opcionales: solo si las tablas actuales de dev no tienen esta estructura.
-- Si un DROP falla por una vista que depende de la tabla, NO usar CASCADE: revisar primero que vista es.

------------------------------------------------------------------------------------------
-- 1. Respaldo de lo que hay hoy en dev (omitir las que no existan).
------------------------------------------------------------------------------------------
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_basica AS SELECT * FROM bdm_tempo.mat_info_basica;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_ubicacion AS SELECT * FROM bdm_tempo.mat_info_ubicacion;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_ubicacion_agregada AS SELECT * FROM bdm_tempo.mat_ubicacion_agregada;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_contactabilidad AS SELECT * FROM bdm_tempo.mat_info_contactabilidad;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_actividad_economica AS SELECT * FROM bdm_tempo.mat_info_actividad_economica;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_punto_interes AS SELECT * FROM bdm_tempo.mat_info_punto_interes;
-- CREATE TABLE bdm_tempo.bkp_20261205_mat_info_movilidad AS SELECT * FROM bdm_tempo.mat_info_movilidad;

------------------------------------------------------------------------------------------
-- 2. Borrado de las tablas actuales (solo despues del respaldo).
------------------------------------------------------------------------------------------
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_basica;
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_ubicacion;
-- DROP TABLE IF EXISTS bdm_tempo.mat_ubicacion_agregada;
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_contactabilidad;
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_actividad_economica;
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_punto_interes;
-- DROP TABLE IF EXISTS bdm_tempo.mat_info_movilidad;

------------------------------------------------------------------------------------------
-- 3. Tablas de dominio (estructura de QA).
------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_basica (
  id                              BIGINT,
  primer_nombre                   VARCHAR(100),
  segundo_nombre                  VARCHAR(100),
  primer_apellido                 VARCHAR(100),
  segundo_apellido                VARCHAR(100),
  nombre_completo                 VARCHAR(200),
  cod_tipo_ident_fte              VARCHAR(20),
  tipo_identificacion             VARCHAR(30),
  numero_identificacion           BIGINT,
  estado_documento                VARCHAR(20),
  rango_edad                      VARCHAR(25),
  lugar_expedicion                VARCHAR(100),
  fecha_expedicion                DATE,
  genero                          VARCHAR(508),
  ciiu                            VARCHAR(20),
  actividad_economica             VARCHAR(500),
  razon_social                    VARCHAR(500),
  pagina_web                      VARCHAR(100),
  mosaic_id                       INTEGER,
  departamento_expedicion         VARCHAR(100),
  cod_pin_persona                 BIGINT,
  rut                             VARCHAR(1),
  lote                            INTEGER,
  fecha_actualizacion             TIMESTAMP DEFAULT GETDATE(),
  usuario_bd                      VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (id)
SORTKEY (id);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_ubicacion (
  cod_tipo_ident_fte              VARCHAR(20),
  tipo_identificacion             VARCHAR(30),
  numero_identificacion           BIGINT,
  id                              BIGINT,
  orden                           INTEGER,
  indicativo                      VARCHAR(20),
  dato                            VARCHAR(201),
  estrato                         VARCHAR(10),
  tipo                            VARCHAR(30),
  zona                            VARCHAR(30),
  ciudad                          VARCHAR(30),
  departamento                    VARCHAR(30),
  longitud                        DECIMAL(10,6),
  latitud                         DECIMAL(10,6),
  reportado_desde                 DATE,
  ultimo_reporte                  DATE,
  fuente                          INTEGER,
  numero_reportes                 INTEGER,
  numero_entidades                INTEGER,
  barrio                          VARCHAR(100),
  localidad                       VARCHAR(100),
  codigo_postal                   VARCHAR(20),
  clase                           VARCHAR(5),
  info_basica                     BIGINT,
  codigo_dane                     VARCHAR(20),
  es_tipo_crr                     VARCHAR(1),
  es_tipo_res                     VARCHAR(1),
  es_tipo_ppl                     VARCHAR(1),
  es_tipo_agn                     VARCHAR(1),
  es_tipo_suc                     VARCHAR(1),
  es_tipo_est                     VARCHAR(1),
  es_tipo_cdi                     VARCHAR(1),
  es_tipo_lab                     VARCHAR(1),
  tipo_cuenta                     VARCHAR(1),
  cod_dw_ubic                     BIGINT,
  cod_dw_direccion_fisica         BIGINT,
  cod_dw_telefono                 BIGINT,
  cod_dw_direccion_electronica    BIGINT,
  ind_unificacion                 INTEGER,
  cod_dw_tipo_ubicacion_dir       INTEGER,
  cod_pin_persona                 BIGINT,
  flag_op                         SMALLINT,
  lote                            INTEGER,
  fecha_actualizacion             TIMESTAMP DEFAULT GETDATE(),
  usuario_bd                      VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (id)
SORTKEY (id);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_ubicacion_agregada (
  tipo_identificacion             VARCHAR(30),
  numero_identificacion           BIGINT,
  info_basica                     BIGINT,
  codigo_dane                     VARCHAR(20),
  ciudad                          VARCHAR(30),
  departamento                    VARCHAR(30),
  ubicacion_dato                  VARCHAR(201),
  ubicacion_reportdesde           DATE,
  ubicacion_ultreporte            DATE,
  ubicacion_numentidades          INTEGER,
  ubicacion_numreportes           INTEGER,
  ubicacion_clase                 VARCHAR(5),
  ubicacion_tipocuenta            VARCHAR(1),
  ubicacion_orden                 INTEGER,
  ubicacion_indicativo            VARCHAR(20),
  ubicacion_estrato               VARCHAR(10),
  ubicacion_zona                  VARCHAR(30),
  ubicacion_ciudad                VARCHAR(30),
  ubicacion_departamento          VARCHAR(30),
  ubicacion_codigodane            VARCHAR(20),
  ubicacion_barrio                VARCHAR(100),
  ubicacion_localidad             VARCHAR(100),
  ubicacion_codigopostal          VARCHAR(20),
  ubicacion_longitud              DECIMAL(10,6),
  ubicacion_latitud               DECIMAL(10,6),
  tipo                            VARCHAR(30),
  fuente                          VARCHAR(30),
  id                              VARCHAR(1000),
  cod_pais                        VARCHAR(3),
  lote                            INTEGER,
  fecha_actualizacion             TIMESTAMP DEFAULT GETDATE(),
  usuario_bd                      VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (info_basica)
SORTKEY (info_basica, ubicacion_dato);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_contactabilidad (
  id                              BIGINT,
  contactabilidad                 VARCHAR(2),
  fecha_ultimo_contacto           TIMESTAMP,
  fecha_gestion                   TIMESTAMP,
  mejor_dia_gestion               VARCHAR(10),
  mejor_hora_gestion              VARCHAR(20),
  reportado_por                   INTEGER,
  sector                          VARCHAR(100),
  ubicacion_id                    BIGINT,
  peso                            BIGINT,
  mejor_resultado_3meses          VARCHAR(100),
  mejor_resultado_6meses          VARCHAR(100),
  lote                            INTEGER,
  fecha_actualizacion             TIMESTAMP DEFAULT GETDATE(),
  usuario_bd                      VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (ubicacion_id)
SORTKEY (ubicacion_id);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_actividad_economica (
  id                      INTEGER,
  ciiu                    VARCHAR(20),
  actividad_economica     VARCHAR(500),
  version                 INTEGER,
  fecha_reporte           DATE,
  info_basica_id          BIGINT,
  tipo_identificacion     VARCHAR(30),
  numero_identificacion   BIGINT,
  lote                    INTEGER,
  fecha_actualizacion     TIMESTAMP DEFAULT GETDATE(),
  usuario_bd              VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (info_basica_id)
SORTKEY (info_basica_id);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_punto_interes (
  id                               BIGINT,
  nombre                           VARCHAR(200),
  distancia                        INTEGER,
  descripcion_tipo_punto_interes   VARCHAR(1000),
  ubicacion_id                     BIGINT,
  nombre_entidad                   VARCHAR(1000),
  nit_entidad                      VARCHAR(20),
  latitud                          VARCHAR(40),
  longitud                         VARCHAR(40),
  tipo                             VARCHAR(30),
  lote                             INTEGER,
  fecha_actualizacion              TIMESTAMP DEFAULT GETDATE(),
  usuario_bd                       VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (ubicacion_id)
SORTKEY (ubicacion_id, id);

CREATE TABLE IF NOT EXISTS bdm_tempo.mat_info_movilidad (
  id                     BIGINT,
  fecha                  DATE,
  descripcion            VARCHAR(100),
  novedad                VARCHAR(1000),
  info_basica_id         BIGINT,
  novedad_2              VARCHAR(30),
  tipo_identificacion    VARCHAR(30),
  numero_identificacion  BIGINT,
  lote                   INTEGER,
  fecha_actualizacion    TIMESTAMP DEFAULT GETDATE(),
  usuario_bd             VARCHAR(100)
)
DISTSTYLE KEY DISTKEY (info_basica_id)
SORTKEY (info_basica_id, novedad);

------------------------------------------------------------------------------------------
-- 4. Catalogos que usan los SP (no hacen nada si ya existen).
------------------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bdm_tempo.cat_tipo_punto_interes (
    codigo_tipo VARCHAR(30) NOT NULL,
    clase VARCHAR(20) NOT NULL,
    PRIMARY KEY (codigo_tipo, clase)
)
DISTSTYLE ALL;

CREATE TABLE IF NOT EXISTS bdm_tempo.mock_numeros (
    numero INTEGER NOT NULL,
    PRIMARY KEY (numero)
)
DISTSTYLE ALL;

INSERT INTO bdm_tempo.mock_numeros (numero)
SELECT NUEVOS.numero
FROM (SELECT 1 AS numero UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4 UNION ALL SELECT 5
      UNION ALL SELECT 6 UNION ALL SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10
      UNION ALL SELECT 11 UNION ALL SELECT 12 UNION ALL SELECT 13 UNION ALL SELECT 14 UNION ALL SELECT 15
      UNION ALL SELECT 16 UNION ALL SELECT 17 UNION ALL SELECT 18 UNION ALL SELECT 19 UNION ALL SELECT 20) NUEVOS
WHERE NOT EXISTS (SELECT 1 FROM bdm_tempo.mock_numeros M WHERE M.numero = NUEVOS.numero);

------------------------------------------------------------------------------------------
-- 5. Verificacion: las 9 tablas deben aparecer.
------------------------------------------------------------------------------------------
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'bdm_tempo'
  AND table_name IN ('mat_info_basica', 'mat_info_ubicacion', 'mat_ubicacion_agregada', 'mat_info_contactabilidad',
                     'mat_info_actividad_economica', 'mat_info_punto_interes', 'mat_info_movilidad',
                     'cat_tipo_punto_interes', 'mock_numeros')
ORDER BY table_name;
