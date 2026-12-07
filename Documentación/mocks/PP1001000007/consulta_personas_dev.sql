-- Redshift DEV: personas reales para los mocks del Plan 2 (rcbval9990004-1001000007-2612).
-- Devuelve personas con direcciones, telefonos y correo en Reconocer, numerados igual que
-- bdm_tempo.sp_validacion_con_datos (direccion_N, numero_telefono_N y correo_N del Excel).
-- Pasarle al asistente el resultado (5 filas) para armar el .val y la .BASEENTRADA.
WITH personas AS (
    SELECT BASIC.id,
           BASIC.cod_tipo_ident_fte,
           BASIC.numero_identificacion,
           BASIC.nombre_completo
    FROM bdm_tempo.mat_info_basica BASIC
    WHERE BASIC.id IS NOT NULL
      AND BASIC.id NOT BETWEEN 9000000 AND 9999999
      AND LTRIM(TRIM(CAST(BASIC.cod_tipo_ident_fte AS VARCHAR)), '0') = '1'
),
ubica AS (
    SELECT UBICA.info_basica,
           UBICA.clase,
           UBICA.dato,
           UBICA.ciudad,
           UBICA.departamento,
           ROW_NUMBER() OVER (PARTITION BY UBICA.info_basica, UBICA.clase
                              ORDER BY UBICA.orden ASC NULLS LAST, UBICA.id ASC NULLS LAST) AS posicion
    FROM bdm_tempo.mat_info_ubicacion UBICA
    WHERE UBICA.info_basica IN (SELECT id FROM personas)
),
pivote AS (
    SELECT info_basica,
           MAX(CASE WHEN clase = 'DIR' AND posicion = 1 THEN dato END) AS direccion_1,
           MAX(CASE WHEN clase = 'DIR' AND posicion = 1 THEN ciudad END) AS ciudad_direccion_1,
           MAX(CASE WHEN clase = 'DIR' AND posicion = 1 THEN departamento END) AS departamento_direccion_1,
           MAX(CASE WHEN clase = 'DIR' AND posicion = 2 THEN dato END) AS direccion_2,
           MAX(CASE WHEN clase = 'DIR' AND posicion = 3 THEN dato END) AS direccion_3,
           MAX(CASE WHEN clase = 'TEL' AND posicion = 1 THEN dato END) AS telefono_1,
           MAX(CASE WHEN clase = 'TEL' AND posicion = 2 THEN dato END) AS telefono_2,
           MAX(CASE WHEN clase = 'TEL' AND posicion = 3 THEN dato END) AS telefono_3,
           MAX(CASE WHEN clase = 'EMAIL' AND posicion = 1 THEN dato END) AS correo_1,
           MAX(CASE WHEN clase = 'EMAIL' AND posicion = 2 THEN dato END) AS correo_2
    FROM ubica
    GROUP BY info_basica
)
SELECT P.cod_tipo_ident_fte,
       P.numero_identificacion,
       P.nombre_completo,
       PV.*
FROM personas P
JOIN pivote PV ON PV.info_basica = P.id
WHERE PV.direccion_2 IS NOT NULL
  AND PV.telefono_2 IS NOT NULL
  AND PV.correo_1 IS NOT NULL
LIMIT 5;
