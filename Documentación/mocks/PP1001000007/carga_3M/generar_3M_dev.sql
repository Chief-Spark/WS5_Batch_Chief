-- Redshift DEV: prueba de carga de Validacion (PP1001000007) con 3.000.000 de lineas de BASEENTRADA.
-- Paquete: rcbval9990005-1001000007-2612.
--   80% (2.400.000 lineas): 2.400.000 personas distintas, una linea cada una.
--   20% (  600.000 lineas):   200.000 personas repetidas, tres lineas cada una (direccion 1, 2 y 3 de Reconocer).
--   .val: las 2.600.000 personas (universo).
-- Personas reales tipo 1 con al menos una direccion en Reconocer y un solo BASIC.id por documento, para que
-- cada linea llegue una sola vez al EMR. La direccion de cada linea varia para que la similitud no sea siempre 100%:
--   igual a Reconocer / con abreviaturas / con apartamento / direccion inventada.
-- Ejecutar paso a paso. Los archivos quedan en result-repository/pruebas_carga/3M/.

-- Paso 0: personas disponibles (debe dar >= 2.600.000).
SELECT COUNT(*)
FROM (
    SELECT LTRIM(TRIM(CAST(B.numero_identificacion AS VARCHAR)), '0') AS numero
    FROM bdm_tempo.mat_info_basica B
    WHERE B.id IS NOT NULL
      AND B.id NOT BETWEEN 9000000 AND 9999999
      AND LTRIM(TRIM(CAST(B.cod_tipo_ident_fte AS VARCHAR)), '0') = '1'
      AND EXISTS (SELECT 1 FROM bdm_tempo.mat_info_ubicacion U
                  WHERE U.info_basica = B.id AND U.clase = 'DIR' AND U.dato IS NOT NULL)
    GROUP BY 1
    HAVING COUNT(*) = 1
       AND MAX(LTRIM(TRIM(CAST(B.numero_identificacion AS VARCHAR)), '0')) ~ '^[0-9]{1,11}$'
) X;

-- Paso 1: personas de la prueba con sus 3 primeras direcciones (misma numeracion que sp_validacion_con_datos).
DROP TABLE IF EXISTS bdm_tempo.prueba_3m_personas;
CREATE TABLE bdm_tempo.prueba_3m_personas AS
WITH docs AS (
    SELECT LTRIM(TRIM(CAST(numero_identificacion AS VARCHAR)), '0') AS numero,
           MIN(id) AS id,
           MIN(nombre_completo) AS nombre
    FROM bdm_tempo.mat_info_basica
    WHERE id IS NOT NULL
      AND id NOT BETWEEN 9000000 AND 9999999
      AND LTRIM(TRIM(CAST(cod_tipo_ident_fte AS VARCHAR)), '0') = '1'
    GROUP BY 1
    HAVING COUNT(*) = 1
),
dir AS (
    SELECT info_basica, dato, ciudad, departamento,
           ROW_NUMBER() OVER (PARTITION BY info_basica ORDER BY orden ASC NULLS LAST, id ASC NULLS LAST) AS pos
    FROM bdm_tempo.mat_info_ubicacion
    WHERE clase = 'DIR' AND dato IS NOT NULL
),
pivote AS (
    SELECT D.id, D.numero, D.nombre,
           MAX(CASE WHEN R.pos = 1 THEN R.dato END) AS dir1,
           MAX(CASE WHEN R.pos = 1 THEN R.ciudad END) AS ciudad1,
           MAX(CASE WHEN R.pos = 1 THEN R.departamento END) AS depto1,
           MAX(CASE WHEN R.pos = 2 THEN R.dato END) AS dir2,
           MAX(CASE WHEN R.pos = 3 THEN R.dato END) AS dir3
    FROM docs D
    JOIN dir R ON R.info_basica = D.id AND R.pos <= 3
    WHERE D.numero ~ '^[0-9]{1,11}$'
    GROUP BY D.id, D.numero, D.nombre
)
SELECT *
FROM (SELECT P.*, ROW_NUMBER() OVER (ORDER BY MD5(P.numero)) AS n FROM pivote P WHERE P.dir1 IS NOT NULL) T
WHERE n <= 2600000;

SELECT COUNT(*) AS personas, SUM(CASE WHEN n > 2400000 THEN 1 ELSE 0 END) AS repetidas
FROM bdm_tempo.prueba_3m_personas;

-- Paso 2: lineas de la BASEENTRADA (10 columnas ';', sin telefonos ni correo).
DROP TABLE IF EXISTS bdm_tempo.prueba_3m_baseentrada;
CREATE TABLE bdm_tempo.prueba_3m_baseentrada AS
WITH k AS (SELECT 1 AS k UNION ALL SELECT 2 UNION ALL SELECT 3),
lineas AS (
    SELECT P.n, K.k, P.numero, P.ciudad1, P.depto1,
           CASE K.k WHEN 1 THEN P.dir1 WHEN 2 THEN COALESCE(P.dir2, P.dir1) ELSE COALESCE(P.dir3, P.dir1) END AS base
    FROM bdm_tempo.prueba_3m_personas P
    CROSS JOIN k K
    WHERE K.k = 1 OR P.n > 2400000
),
variadas AS (
    SELECT n, k, numero, ciudad1, depto1,
           CASE MOD(n + k, 4)
               WHEN 0 THEN base
               WHEN 1 THEN REPLACE(REPLACE(REPLACE(UPPER(base), 'CALLE', 'CL'), 'CARRERA', 'KR'), 'AVENIDA', 'AV')
               WHEN 2 THEN base || ' APTO ' || CAST(MOD(n, 900) + 101 AS VARCHAR)
               ELSE 'CL ' || CAST(MOD(n, 200) + 1 AS VARCHAR) || ' # ' || CAST(MOD(n * 7, 100) + 1 AS VARCHAR)
                    || '-' || CAST(MOD(n * 13, 99) + 1 AS VARCHAR)
           END AS direccion
    FROM lineas
)
SELECT n, k,
       CAST('1;' || numero
            || ';' || LEFT(REGEXP_REPLACE(COALESCE(direccion, ''), '[;\\t\\r\\n|]', ' '), 200)
            || ';' || LEFT(REGEXP_REPLACE(COALESCE(CAST(ciudad1 AS VARCHAR), ''), '[;\\t\\r\\n|]', ' '), 60)
            || ';' || LEFT(REGEXP_REPLACE(COALESCE(CAST(depto1 AS VARCHAR), ''), '[;\\t\\r\\n|]', ' '), 60)
            || ';;;;;' AS VARCHAR(500)) AS linea
FROM variadas;

SELECT COUNT(*) AS lineas FROM bdm_tempo.prueba_3m_baseentrada;

-- Paso 3: lineas del .val (ancho fijo de 104, mismo layout que los mocks: tipo 1, numero 11, nombre 45,
-- fecha 8, ciudad 15, departamento 15, resto fijo). El nombre se deja en ASCII para no correr el ancho fijo.
DROP TABLE IF EXISTS bdm_tempo.prueba_3m_val;
CREATE TABLE bdm_tempo.prueba_3m_val AS
SELECT n,
       CAST('1' || LPAD(numero, 11, '0')
            || RPAD(LEFT(REGEXP_REPLACE(TRANSLATE(UPPER(COALESCE(nombre, 'SIN NOMBRE')), 'ÁÉÍÓÚÜÑ', 'AEIOUUN'), '[^A-Z0-9 ]', ' '), 45), 45, ' ')
            || '19800101'
            || RPAD('BOGOTA D.C.', 15, ' ')
            || RPAD('CUNDINAMAR', 15, ' ')
            || '00M09066+' AS VARCHAR(104)) AS linea
FROM bdm_tempo.prueba_3m_personas;

SELECT COUNT(*) AS personas_val, MIN(LEN(linea)) AS ancho_min, MAX(LEN(linea)) AS ancho_max
FROM bdm_tempo.prueba_3m_val;

-- Paso 4: archivos en S3 (un solo archivo por UNLOAD: baseentrada_000 y val_000).
UNLOAD ('SELECT linea FROM bdm_tempo.prueba_3m_baseentrada ORDER BY n, k')
TO 's3://dev-651706752126-fwdynbtch-dynamic-batch-result-repository/pruebas_carga/3M/baseentrada_'
IAM_ROLE 'arn:aws:iam::651706752126:role/BURoleFor-dev-651706752126-procs-espec-batch'
PARALLEL OFF ALLOWOVERWRITE;

UNLOAD ('SELECT linea FROM bdm_tempo.prueba_3m_val ORDER BY n')
TO 's3://dev-651706752126-fwdynbtch-dynamic-batch-result-repository/pruebas_carga/3M/val_'
IAM_ROLE 'arn:aws:iam::651706752126:role/BURoleFor-dev-651706752126-procs-espec-batch'
PARALLEL OFF ALLOWOVERWRITE;

-- Paso 5 (al terminar la prueba): limpieza.
-- DROP TABLE IF EXISTS bdm_tempo.prueba_3m_personas;
-- DROP TABLE IF EXISTS bdm_tempo.prueba_3m_baseentrada;
-- DROP TABLE IF EXISTS bdm_tempo.prueba_3m_val;
