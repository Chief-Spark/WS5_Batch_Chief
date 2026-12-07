-- Redshift DEV: datos mock de las 7 tablas de dominio de Reconocer (bdm_tempo), para probar los 7 productos.
-- Requiere 01_ddl_dominios_bdm_tempo.sql. Se puede volver a correr: el paso 0 borra lo que dejo una corrida anterior.
--
-- Dos grupos de personas (los SP excluyen los ids 9000000-9999999, por eso se usan otros rangos):
--   A. Validacion (ids 8100001-8100005): las 5 personas de Documentacion/mocks/PP1001000007 (*.val), con datos
--      armados a mano para que cada % Coincidencia tenga un resultado conocido.
--   B. Generales (ids 8200001-8200020): 20 personas generadas, con 10 direcciones, 10 telefonos, 5 celulares y
--      5 correos cada una (cubre el bloque mas grande de los SP: Ampliado usa 10 TEL y 10 DIR, Esencial 5 CEL
--      y 5 EMAIL), contactabilidad, puntos de interes, movilidad y actividad economica.
--      Documento: tipo 1 = 70000000 + n; cada quinta persona es NIT (tipo 2) = 900000000 + n.
--      El .val de estas personas esta en personas_generales.val.
--
-- Ids de ubicacion: 81000000 + ... (grupo A) y 82000000 + n * 100 + desplazamiento de clase + posicion (grupo B):
--   DIR 0, TEL 20, CEL 40, EMAIL 60. cod_dw_ubic = id.

------------------------------------------------------------------------------------------
-- 0. Limpieza de una corrida anterior.
------------------------------------------------------------------------------------------
DELETE FROM bdm_tempo.mat_info_punto_interes WHERE ubicacion_id BETWEEN 81000000 AND 82999999;
DELETE FROM bdm_tempo.mat_info_contactabilidad WHERE ubicacion_id BETWEEN 81000000 AND 82999999;
DELETE FROM bdm_tempo.mat_ubicacion_agregada WHERE info_basica BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_ubicacion WHERE info_basica BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_movilidad WHERE info_basica_id BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_actividad_economica WHERE info_basica_id BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_basica WHERE id BETWEEN 8100001 AND 8200020;

------------------------------------------------------------------------------------------
-- 1. Catalogo de tipos de punto de interes. Codigos reales de mat_info_punto_interes.tipo
--    (bdm_datos.catalogo_hom_tipo_pto_int en QA); la clasificacion es SOLO de prueba: la oficial
--    (que codigos son sucursal y cuales competidor) la debe entregar negocio.
--    Solo inserta lo que falte, para no duplicar ni pisar una clasificacion ya cargada.
------------------------------------------------------------------------------------------
INSERT INTO bdm_tempo.cat_tipo_punto_interes (codigo_tipo, clase)
SELECT NUEVOS.codigo_tipo, NUEVOS.clase
FROM (SELECT CAST('ENT_FIN' AS VARCHAR(30)) AS codigo_tipo, CAST('sucursal' AS VARCHAR(20)) AS clase
      UNION ALL SELECT 'CAJ_ELE', 'competidor') NUEVOS
WHERE NOT EXISTS (SELECT 1 FROM bdm_tempo.cat_tipo_punto_interes C WHERE C.codigo_tipo = NUEVOS.codigo_tipo);

------------------------------------------------------------------------------------------
-- 2. Grupo A: personas de Validacion.
------------------------------------------------------------------------------------------
INSERT INTO bdm_tempo.mat_info_basica
    (id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, nombre_completo, cod_tipo_ident_fte,
     tipo_identificacion, numero_identificacion, estado_documento, rango_edad, lugar_expedicion, fecha_expedicion,
     genero, ciiu, actividad_economica, razon_social, departamento_expedicion, lote, usuario_bd)
VALUES
 (8100001, 'JUAN',   'CARLOS', 'PEREZ',     'GOMEZ', 'PEREZ GOMEZ JUAN CARLOS', '1', 'CEDULA DE CIUDADANIA', 123,       '00', '36-45', 'SIBATE',   '2000-01-15', 'M', NULL,   NULL,                     NULL,                    'CUNDINAMARCA', 1, 'mock_validacion'),
 (8100002, 'MARIA',  NULL,     'RODRIGUEZ', 'LOPEZ', 'RODRIGUEZ LOPEZ MARIA',   '1', 'CEDULA DE CIUDADANIA', 789,       '00', '26-35', 'BOGOTA',   '2008-05-20', 'F', NULL,   NULL,                     NULL,                    'BOGOTA D.C.',  1, 'mock_validacion'),
 (8100003, 'ANDRES', NULL,     'MARTINEZ',  'RUIZ',  'MARTINEZ RUIZ ANDRES',    '1', 'CEDULA DE CIUDADANIA', 4321,      '00', '36-45', 'MEDELLIN', '2003-10-10', 'M', NULL,   NULL,                     NULL,                    'ANTIOQUIA',    1, 'mock_validacion'),
 (8100004, 'LAURA',  NULL,     'GARCIA',    'DIAZ',  'GARCIA DIAZ LAURA',       '1', 'CEDULA DE CIUDADANIA', 5555,      '00', '26-35', 'CALI',     '2010-03-03', 'F', NULL,   NULL,                     NULL,                    'VALLE',        1, 'mock_validacion'),
 (8100005, NULL,     NULL,     NULL,        NULL,    'EMPRESA DE PRUEBA SAS',   '2', 'NIT',                  860012345, '00', NULL,    NULL,       NULL,         NULL, '6201', 'DESARROLLO DE SOFTWARE', 'EMPRESA DE PRUEBA SAS', NULL,           1, 'mock_validacion');

-- orden define la posicion dentro de cada clase. Resultado esperado en el Excel de Validacion:
--   123 linea 1: direccion 100% pos 2, telefono 100% pos 2, celular 100% pos 2, email 100% pos 1.
--   123 linea 2: direccion 100% pos 3.
--   789: sin direccion del cliente; telefono 0% (su numero esta en CEL, no en TEL), celular 100% pos 1, email 0%.
--   4321: direccion parecida pos 1, telefono 100% pos 1, celular 0%, email 0%.
--   5555: direccion parecida pos 1, celular 100% pos 1.
--   NIT 860012345: direccion 100% pos 1.
INSERT INTO bdm_tempo.mat_info_ubicacion
    (cod_tipo_ident_fte, tipo_identificacion, numero_identificacion, id, orden, indicativo, dato, estrato, tipo, zona,
     ciudad, departamento, reportado_desde, ultimo_reporte, fuente, numero_reportes, numero_entidades, barrio,
     localidad, codigo_postal, clase, info_basica, codigo_dane, cod_dw_ubic, flag_op, lote, usuario_bd)
SELECT B.cod_tipo_ident_fte, B.tipo_identificacion, B.numero_identificacion, U.id, U.orden,
       CASE WHEN U.clase = 'TEL' THEN '60' END, U.dato, U.estrato, U.tipo, CASE WHEN U.clase = 'DIR' THEN 'URBANA' END,
       U.ciudad, U.departamento, DATE '2024-01-01', DATE '2026-11-30', 1, 3, 2, NULL, NULL, NULL,
       U.clase, U.info_basica, U.codigo_dane, U.id, 1, 1, 'mock_validacion'
FROM (
              SELECT 81000001 AS id, 8100001 AS info_basica, 'DIR' AS clase, 1 AS orden, 'CALLE 1 2 3' AS dato, 'SIBATE' AS ciudad, 'CUNDINAMARCA' AS departamento, '25740000' AS codigo_dane, 'RESIDENCIA' AS tipo, '3' AS estrato
    UNION ALL SELECT 81000002, 8100001, 'DIR',   2, 'CARRERA 7C 6 60',         'SIBATE',   'CUNDINAMARCA',    '25740000', 'LABORAL',    '3'
    UNION ALL SELECT 81000003, 8100001, 'DIR',   3, 'CALLE 106 54 73',         'BOGOTA',   'BOGOTA D.C.',     '11001000', 'RESIDENCIA', '4'
    UNION ALL SELECT 81000004, 8100001, 'TEL',   1, '6011234567',              'BOGOTA',   'BOGOTA D.C.',     '11001000', 'FIJO',       NULL
    UNION ALL SELECT 81000005, 8100001, 'TEL',   2, '3107981919',              'SIBATE',   'CUNDINAMARCA',    '25740000', 'FIJO',       NULL
    UNION ALL SELECT 81000006, 8100001, 'CEL',   1, '3150000001',              'SIBATE',   'CUNDINAMARCA',    '25740000', 'CELULAR',    NULL
    UNION ALL SELECT 81000007, 8100001, 'CEL',   2, '3102160441',              'SIBATE',   'CUNDINAMARCA',    '25740000', 'CELULAR',    NULL
    UNION ALL SELECT 81000008, 8100001, 'EMAIL', 1, 'correo1@x.com',           NULL,       NULL,              NULL,       NULL,         NULL
    UNION ALL SELECT 81000011, 8100002, 'DIR',   1, 'CARRERA 15 80 20',        'BOGOTA',   'BOGOTA D.C.',     '11001000', 'RESIDENCIA', '5'
    UNION ALL SELECT 81000012, 8100002, 'CEL',   1, '3001234567',              'BOGOTA',   'BOGOTA D.C.',     '11001000', 'CELULAR',    NULL
    UNION ALL SELECT 81000021, 8100003, 'DIR',   1, 'CARRERA 43A 1 50',        'MEDELLIN', 'ANTIOQUIA',       '05001000', 'LABORAL',    '4'
    UNION ALL SELECT 81000022, 8100003, 'DIR',   2, 'CALLE 10 20 30',          'MEDELLIN', 'ANTIOQUIA',       '05001000', 'RESIDENCIA', '3'
    UNION ALL SELECT 81000023, 8100003, 'TEL',   1, '6044441234',              'MEDELLIN', 'ANTIOQUIA',       '05001000', 'FIJO',       NULL
    UNION ALL SELECT 81000024, 8100003, 'CEL',   1, '3009998877',              'MEDELLIN', 'ANTIOQUIA',       '05001000', 'CELULAR',    NULL
    UNION ALL SELECT 81000025, 8100003, 'EMAIL', 1, 'otro@x.com',              NULL,       NULL,              NULL,       NULL,         NULL
    UNION ALL SELECT 81000031, 8100004, 'DIR',   1, 'AVENIDA 6N 23 45 AP 502', 'CALI',     'VALLE DEL CAUCA', '76001000', 'RESIDENCIA', '4'
    UNION ALL SELECT 81000032, 8100004, 'TEL',   1, '6023334455',              'CALI',     'VALLE DEL CAUCA', '76001000', 'FIJO',       NULL
    UNION ALL SELECT 81000033, 8100004, 'CEL',   1, '3204448899',              'CALI',     'VALLE DEL CAUCA', '76001000', 'CELULAR',    NULL
    UNION ALL SELECT 81000041, 8100005, 'DIR',   1, 'AVENIDA 68 10 20',        'BOGOTA',   'BOGOTA D.C.',     '11001000', 'SUCURSAL',   NULL
) U
JOIN bdm_tempo.mat_info_basica B ON B.id = U.info_basica;

------------------------------------------------------------------------------------------
-- 3. Grupo B: 20 personas generales.
------------------------------------------------------------------------------------------
INSERT INTO bdm_tempo.mat_info_basica
    (id, primer_nombre, segundo_nombre, primer_apellido, segundo_apellido, nombre_completo, cod_tipo_ident_fte,
     tipo_identificacion, numero_identificacion, estado_documento, rango_edad, lugar_expedicion, fecha_expedicion,
     genero, ciiu, actividad_economica, razon_social, departamento_expedicion, cod_pin_persona, lote, usuario_bd)
SELECT 8200000 + P.n,
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('JUAN,MARIA,ANDRES,LAURA,CARLOS,ANA,PEDRO,SOFIA,LUIS,CAMILA', ',', P.n % 10 + 1) END,
       NULL,
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('PEREZ,GOMEZ,RODRIGUEZ,MARTINEZ,GARCIA,LOPEZ,HERNANDEZ,DIAZ,TORRES,RAMIREZ', ',', P.n % 10 + 1) END,
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('PEREZ,GOMEZ,RODRIGUEZ,MARTINEZ,GARCIA,LOPEZ,HERNANDEZ,DIAZ,TORRES,RAMIREZ', ',', (P.n + 3) % 10 + 1) END,
       CASE WHEN P.es_nit THEN 'EMPRESA MOCK ' || CAST(P.n AS VARCHAR) || ' SAS'
            ELSE SPLIT_PART('PEREZ,GOMEZ,RODRIGUEZ,MARTINEZ,GARCIA,LOPEZ,HERNANDEZ,DIAZ,TORRES,RAMIREZ', ',', P.n % 10 + 1) || ' '
              || SPLIT_PART('PEREZ,GOMEZ,RODRIGUEZ,MARTINEZ,GARCIA,LOPEZ,HERNANDEZ,DIAZ,TORRES,RAMIREZ', ',', (P.n + 3) % 10 + 1) || ' '
              || SPLIT_PART('JUAN,MARIA,ANDRES,LAURA,CARLOS,ANA,PEDRO,SOFIA,LUIS,CAMILA', ',', P.n % 10 + 1) END,
       CASE WHEN P.es_nit THEN '2' ELSE '1' END,
       CASE WHEN P.es_nit THEN 'NIT' ELSE 'CEDULA DE CIUDADANIA' END,
       CASE WHEN P.es_nit THEN 900000000 + P.n ELSE 70000000 + P.n END,
       '00',
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('18-25,26-35,36-45,46-55,56-65', ',', P.n % 5 + 1) END,
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('BOGOTA,MEDELLIN,CALI,BARRANQUILLA,BUCARAMANGA', ',', P.n % 5 + 1) END,
       CASE WHEN P.es_nit THEN NULL ELSE DATEADD(day, P.n * 97, DATE '1995-01-01')::DATE END,
       CASE WHEN P.es_nit THEN NULL WHEN P.n % 2 = 0 THEN 'F' ELSE 'M' END,
       SPLIT_PART('6201,4711,8610,4921,6419', ',', P.n % 5 + 1),
       SPLIT_PART('DESARROLLO DE SOFTWARE,COMERCIO AL POR MENOR,ACTIVIDADES DE HOSPITALES,TRANSPORTE DE PASAJEROS,BANCOS COMERCIALES', ',', P.n % 5 + 1),
       CASE WHEN P.es_nit THEN 'EMPRESA MOCK ' || CAST(P.n AS VARCHAR) || ' SAS' END,
       CASE WHEN P.es_nit THEN NULL ELSE SPLIT_PART('BOGOTA D.C.,ANTIOQUIA,VALLE DEL CAUCA,ATLANTICO,SANTANDER', ',', P.n % 5 + 1) END,
       8200000 + P.n,
       1,
       'mock_general'
FROM (SELECT numero AS n, (numero % 5 = 0) AS es_nit FROM bdm_tempo.mock_numeros WHERE numero BETWEEN 1 AND 20) P;

-- Ubicaciones: DIR 1-10, TEL 1-10, CEL 1-5, EMAIL 1-5 por persona. La ciudad rota entre 5 capitales.
INSERT INTO bdm_tempo.mat_info_ubicacion
    (cod_tipo_ident_fte, tipo_identificacion, numero_identificacion, id, orden, indicativo, dato, estrato, tipo, zona,
     ciudad, departamento, longitud, latitud, reportado_desde, ultimo_reporte, fuente, numero_reportes,
     numero_entidades, barrio, localidad, codigo_postal, clase, info_basica, codigo_dane, cod_dw_ubic, flag_op,
     lote, usuario_bd)
SELECT B.cod_tipo_ident_fte, B.tipo_identificacion, B.numero_identificacion,
       82000000 + (B.id - 8200000) * 100 + C.desplazamiento + N.numero,
       N.numero,
       CASE WHEN C.clase = 'TEL' THEN SPLIT_PART('601,604,602,605,607', ',', G.k) END,
       CASE C.clase
            WHEN 'DIR' THEN SPLIT_PART('CALLE,CARRERA,AVENIDA,DIAGONAL,TRANSVERSAL', ',', N.numero % 5 + 1) || ' '
                         || CAST(N.numero * 10 + (B.id - 8200000) AS VARCHAR) || ' '
                         || CAST((B.id - 8200000) * 3 + N.numero AS VARCHAR) || ' '
                         || CAST(N.numero * 7 AS VARCHAR)
            WHEN 'TEL' THEN SPLIT_PART('601,604,602,605,607', ',', G.k) || CAST(2000000 + (B.id - 8200000) * 100 + N.numero AS VARCHAR)
            WHEN 'CEL' THEN CAST(3000000000 + (B.id - 8200000) * 1000 + N.numero AS VARCHAR)
            ELSE 'persona' || CAST(B.id - 8200000 AS VARCHAR) || '.correo' || CAST(N.numero AS VARCHAR) || '@mock.com'
       END,
       CASE WHEN C.clase = 'DIR' THEN CAST(N.numero % 6 + 1 AS VARCHAR) END,
       CASE C.clase WHEN 'DIR' THEN SPLIT_PART('RESIDENCIA,LABORAL,SUCURSAL', ',', N.numero % 3 + 1)
                    WHEN 'TEL' THEN SPLIT_PART('RESIDENCIA,LABORAL', ',', N.numero % 2 + 1)
                    WHEN 'CEL' THEN 'CELULAR'
                    ELSE SPLIT_PART('PERSONAL,LABORAL', ',', N.numero % 2 + 1) END,
       CASE WHEN C.clase = 'DIR' THEN SPLIT_PART('URBANA,RURAL', ',', CASE WHEN N.numero = 10 THEN 2 ELSE 1 END) END,
       CASE WHEN C.clase <> 'EMAIL' THEN SPLIT_PART('BOGOTA,MEDELLIN,CALI,BARRANQUILLA,BUCARAMANGA', ',', G.k) END,
       CASE WHEN C.clase <> 'EMAIL' THEN SPLIT_PART('BOGOTA D.C.,ANTIOQUIA,VALLE DEL CAUCA,ATLANTICO,SANTANDER', ',', G.k) END,
       CASE WHEN C.clase = 'DIR' THEN CAST(SPLIT_PART('-74.081700,-75.581200,-76.532000,-74.781300,-73.122700', ',', G.k) AS DECIMAL(10,6)) + N.numero * 0.001 END,
       CASE WHEN C.clase = 'DIR' THEN CAST(SPLIT_PART('4.609700,6.244200,3.451600,10.968500,7.119300', ',', G.k) AS DECIMAL(10,6)) + N.numero * 0.001 END,
       DATEADD(month, -24 - N.numero, DATE '2026-11-30')::DATE,
       DATEADD(day, -15 * N.numero, DATE '2026-11-30')::DATE,
       N.numero % 3 + 1,
       11 - LEAST(N.numero, 10),
       6 - LEAST(N.numero, 5),
       CASE WHEN C.clase = 'DIR' THEN 'BARRIO MOCK ' || CAST(N.numero AS VARCHAR) END,
       CASE WHEN C.clase = 'DIR' THEN 'LOCALIDAD MOCK ' || CAST(G.k AS VARCHAR) END,
       CASE WHEN C.clase = 'DIR' THEN SPLIT_PART('110111,050001,760001,080001,680001', ',', G.k) END,
       C.clase,
       B.id,
       CASE WHEN C.clase <> 'EMAIL' THEN SPLIT_PART('11001000,05001000,76001000,08001000,68001000', ',', G.k) END,
       82000000 + (B.id - 8200000) * 100 + C.desplazamiento + N.numero,
       1,
       1,
       'mock_general'
FROM bdm_tempo.mat_info_basica B
CROSS JOIN (SELECT 'DIR' AS clase, 0 AS desplazamiento, 10 AS maximo
            UNION ALL SELECT 'TEL', 20, 10
            UNION ALL SELECT 'CEL', 40, 5
            UNION ALL SELECT 'EMAIL', 60, 5) C
JOIN bdm_tempo.mock_numeros N ON N.numero BETWEEN 1 AND C.maximo
-- G.k (1 a 5): ciudad de la ubicacion, rota con la persona y la posicion.
JOIN (SELECT numero AS suma, numero % 5 + 1 AS k FROM bdm_tempo.mock_numeros) G
  ON G.suma = CAST((B.id - 8200000 + N.numero) % 20 + 1 AS INTEGER)
WHERE B.id BETWEEN 8200001 AND 8200020;

------------------------------------------------------------------------------------------
-- 4. Tablas que dependen de la ubicacion (grupos A y B).
------------------------------------------------------------------------------------------
-- Agregado: una fila por ubicacion, con la misma llave (info_basica, dato, clase) que usan los SP.
INSERT INTO bdm_tempo.mat_ubicacion_agregada
    (tipo_identificacion, numero_identificacion, info_basica, codigo_dane, ciudad, departamento, ubicacion_dato,
     ubicacion_reportdesde, ubicacion_ultreporte, ubicacion_numentidades, ubicacion_numreportes, ubicacion_clase,
     ubicacion_orden, ubicacion_indicativo, ubicacion_estrato, ubicacion_zona, ubicacion_ciudad,
     ubicacion_departamento, ubicacion_codigodane, ubicacion_barrio, ubicacion_localidad, ubicacion_codigopostal,
     ubicacion_longitud, ubicacion_latitud, tipo, fuente, id, cod_pais, lote, usuario_bd)
SELECT U.tipo_identificacion, U.numero_identificacion, U.info_basica, U.codigo_dane, U.ciudad, U.departamento, U.dato,
       U.reportado_desde, U.ultimo_reporte, U.numero_entidades, U.numero_reportes, U.clase,
       U.orden, U.indicativo, U.estrato, U.zona, U.ciudad,
       U.departamento, U.codigo_dane, U.barrio, U.localidad, U.codigo_postal,
       U.longitud, U.latitud, SUBSTRING(U.tipo, 1, 1), 'SUS', CAST(U.cod_dw_ubic AS VARCHAR(1000)), 'COL', 1, U.usuario_bd
FROM bdm_tempo.mat_info_ubicacion U
WHERE U.info_basica BETWEEN 8100001 AND 8200020;

-- Contactabilidad de los 3 primeros telefonos y celulares (ubicacion_id = UBICA.id).
INSERT INTO bdm_tempo.mat_info_contactabilidad
    (id, contactabilidad, fecha_ultimo_contacto, fecha_gestion, mejor_dia_gestion, mejor_hora_gestion, reportado_por,
     sector, ubicacion_id, peso, mejor_resultado_3meses, mejor_resultado_6meses, lote, usuario_bd)
SELECT U.id,
       CASE WHEN U.orden = 1 THEN 'SI' ELSE 'NO' END,
       DATEADD(day, -10 * U.orden, TIMESTAMP '2026-11-30 10:00:00'),
       DATEADD(day, -12 * U.orden, TIMESTAMP '2026-11-30 10:00:00'),
       SPLIT_PART('LUNES,MARTES,MIERCOLES', ',', U.orden),
       SPLIT_PART('08:00-10:00,10:00-12:00,14:00-16:00', ',', U.orden),
       U.orden,
       SPLIT_PART('FINANCIERO,REAL,TELCO', ',', U.orden),
       U.id,
       4 - U.orden,
       SPLIT_PART('CONTACTO EFECTIVO,MENSAJE CON TERCERO,NO CONTESTA', ',', U.orden),
       SPLIT_PART('CONTACTO EFECTIVO,CONTACTO EFECTIVO,MENSAJE CON TERCERO', ',', U.orden),
       1,
       U.usuario_bd
FROM bdm_tempo.mat_info_ubicacion U
WHERE U.info_basica BETWEEN 8100001 AND 8200020
  AND U.clase IN ('TEL', 'CEL')
  AND U.orden <= 3;

-- Puntos de interes de las 3 primeras direcciones (ubicacion_id = UBICA.cod_dw_ubic): una entidad financiera
-- (sucursal), un cajero (competidor) y un parque (sin clasificar: no esta en cat_tipo_punto_interes).
INSERT INTO bdm_tempo.mat_info_punto_interes
    (id, nombre, distancia, descripcion_tipo_punto_interes, ubicacion_id, nombre_entidad, nit_entidad, latitud,
     longitud, tipo, lote, usuario_bd)
SELECT U.cod_dw_ubic * 10 + T.k,
       T.nombre || ' ' || CAST(U.orden AS VARCHAR),
       T.base + U.orden * 50,
       T.descripcion,
       U.cod_dw_ubic,
       T.entidad,
       T.nit,
       CAST(U.latitud AS VARCHAR(40)),
       CAST(U.longitud AS VARCHAR(40)),
       T.tipo,
       1,
       U.usuario_bd
FROM bdm_tempo.mat_info_ubicacion U
CROSS JOIN (SELECT 1 AS k, 'OFICINA BANCO MOCK' AS nombre, 120 AS base, 'ENTIDAD FINANCIERA' AS descripcion, 'BANCO MOCK SA' AS entidad, '860000001' AS nit, 'ENT_FIN' AS tipo
            UNION ALL SELECT 2, 'CAJERO MOCK', 300, 'CAJERO ELECTRONICO', 'RED CAJEROS MOCK SA', '860000002', 'CAJ_ELE'
            UNION ALL SELECT 3, 'PARQUE MOCK', 80, 'PARQUE', NULL, NULL, 'PARQUE') T
WHERE U.info_basica BETWEEN 8100001 AND 8200020
  AND U.clase = 'DIR'
  AND U.orden <= 3;

------------------------------------------------------------------------------------------
-- 5. Tablas por persona (grupos A y B).
------------------------------------------------------------------------------------------
INSERT INTO bdm_tempo.mat_info_movilidad
    (id, fecha, descripcion, novedad, info_basica_id, novedad_2, tipo_identificacion, numero_identificacion, lote, usuario_bd)
SELECT B.id * 10 + M.k,
       DATEADD(month, -3 * M.k, DATE '2026-11-30')::DATE,
       M.descripcion,
       M.novedad,
       B.id,
       M.codigo,
       B.tipo_identificacion,
       B.numero_identificacion,
       1,
       B.usuario_bd
FROM bdm_tempo.mat_info_basica B
CROSS JOIN (SELECT 1 AS k, 'La persona cambio de direccion en la misma ciudad' AS descripcion, 'Cambio de Direccion' AS novedad, 'CAM_LOC' AS codigo
            UNION ALL SELECT 2, 'La persona cambio de ciudad de residencia', 'Cambio de Ciudad', 'CAM_CIU'
            UNION ALL SELECT 3, 'La persona cambio de estrato', 'Cambio de Estrato', 'CAM_EST') M
WHERE B.id BETWEEN 8100001 AND 8200020
  AND M.k <= CASE WHEN B.id % 3 = 0 THEN 3 ELSE 2 END;

INSERT INTO bdm_tempo.mat_info_actividad_economica
    (id, ciiu, actividad_economica, version, fecha_reporte, info_basica_id, tipo_identificacion, numero_identificacion, lote, usuario_bd)
SELECT CAST(B.id AS INTEGER),
       COALESCE(B.ciiu, '6201'),
       COALESCE(B.actividad_economica, 'DESARROLLO DE SOFTWARE'),
       4,
       DATE '2026-11-30',
       B.id,
       B.tipo_identificacion,
       B.numero_identificacion,
       1,
       B.usuario_bd
FROM bdm_tempo.mat_info_basica B
WHERE B.id BETWEEN 8100001 AND 8200020;

------------------------------------------------------------------------------------------
-- 6. Verificacion.
------------------------------------------------------------------------------------------
-- Personas: 25 (5 de Validacion y 20 generales).
SELECT usuario_bd, COUNT(*) FROM bdm_tempo.mat_info_basica WHERE id BETWEEN 8100001 AND 8200020 GROUP BY 1;
-- Ubicaciones por clase (grupo B: 200 DIR, 200 TEL, 100 CEL, 100 EMAIL).
SELECT usuario_bd, clase, COUNT(*) FROM bdm_tempo.mat_info_ubicacion WHERE info_basica BETWEEN 8100001 AND 8200020 GROUP BY 1, 2 ORDER BY 1, 2;
-- Resto de tablas.
SELECT 'agregada', COUNT(*) FROM bdm_tempo.mat_ubicacion_agregada WHERE info_basica BETWEEN 8100001 AND 8200020
UNION ALL SELECT 'contactabilidad', COUNT(*) FROM bdm_tempo.mat_info_contactabilidad WHERE ubicacion_id BETWEEN 81000000 AND 82999999
UNION ALL SELECT 'punto_interes', COUNT(*) FROM bdm_tempo.mat_info_punto_interes WHERE ubicacion_id BETWEEN 81000000 AND 82999999
UNION ALL SELECT 'movilidad', COUNT(*) FROM bdm_tempo.mat_info_movilidad WHERE info_basica_id BETWEEN 8100001 AND 8200020
UNION ALL SELECT 'actividad_economica', COUNT(*) FROM bdm_tempo.mat_info_actividad_economica WHERE info_basica_id BETWEEN 8100001 AND 8200020;
