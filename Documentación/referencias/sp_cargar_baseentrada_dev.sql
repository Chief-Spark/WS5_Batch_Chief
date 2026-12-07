-- Definición de bdm_datos.sp_cargar_baseentrada tomada de Redshift DESARROLLO el 2026-12-05
-- (SHOW PROCEDURE). No está versionada en ningún repo. SP genérico compartido (lo usa PP0742 en producción).
CREATE OR REPLACE PROCEDURE bdm_datos.sp_cargar_baseentrada(in_solicitud character varying(256), in_nit_suscriptor character varying(256), in_path_archivo character varying(256), in_nemotecnico character varying(256), in_id_facturacion character varying(256), in_fecha_ejecucion character varying(256))
 NONATOMIC
 LANGUAGE plpgsql
AS $_$
DECLARE
    var_exe_cmdsql CHARACTER VARYING(65535);
    var_ctl_paso VARCHAR := '0';
    var_ctl_msjerr VARCHAR(32000);
    var_extension VARCHAR(20) := 'BASEENTRADA';
    var_ambiente VARCHAR(25);
    var_bucket_fuentes VARCHAR(512);
    var_roles VARCHAR(512);
    var_codigo_proceso VARCHAR(6);
    var_prefijo_tabla VARCHAR(80);
    var_tabla_carga VARCHAR(120);
    var_tabla_inc VARCHAR(120);
    var_tabla_stage VARCHAR(120);
    var_tabla_raw VARCHAR(120);
    var_tabla_filtro VARCHAR(120);
    var_nombre_archivo VARCHAR(300);
    var_registros_cargados INTEGER;
    var_tcampos INTEGER;
    var_tcampos_semi INTEGER;
    var_filas_raw INTEGER;
    var_filas_filtro INTEGER;
    var_primera_linea VARCHAR(4000);
    var_max_col INTEGER;

BEGIN
    var_codigo_proceso := SUBSTRING(in_path_archivo, 1, 6);
    var_prefijo_tabla := 'bdm_tempo.' || var_codigo_proceso || '_' || in_solicitud;
    var_nombre_archivo := in_path_archivo || '/' ||
                          in_nemotecnico ||
                          in_solicitud || '-' ||
                          in_id_facturacion || '-' ||
                          in_fecha_ejecucion;
    var_tabla_carga := var_prefijo_tabla || '_' || var_extension;
    var_tabla_inc := var_prefijo_tabla || '_' || var_extension || '_INC' ;
    var_tabla_stage := var_prefijo_tabla || '_TRABAJO_1_BASEENTRADA';
    var_tabla_raw := var_prefijo_tabla || '_TRABAJO_RAW_BASEENTRADA';
    var_tabla_filtro := var_prefijo_tabla || '_TRABAJO_FILTRO_BASEENTRADA';

    EXECUTE 'SELECT valor_parametro FROM bdm_datos.parametros_proceso WHERE parametro = ''AMBIENTE'''
    INTO var_ambiente;

    IF var_ambiente = 'DESARROLLO' THEN
        var_bucket_fuentes := 's3://dev-651706752126-fwdynbtch-dynamic-batch-source-repository/';
        var_roles := 'arn:aws:iam::651706752126:role/BURoleFor-dev-651706752126-procs-espec-batch';
    ELSIF var_ambiente = 'QA' THEN
        var_bucket_fuentes := 's3://qa-124355679563-fwdynbtch-dynamic-batch-source-repository/';
        var_roles := 'arn:aws:iam::124355679563:role/BURoleFor-qa-124355679563-procs-espec-batch';
    ELSIF var_ambiente = 'DEMO' THEN
        var_bucket_fuentes := 's3://stg-311141534073-fwdynbtch-dynamic-batch-source-repository/';
        var_roles := 'arn:aws:iam::311141534073:role/BURoleFor-stg-311141534073-procs-espec-batch';
    ELSIF var_ambiente = 'PRODUCCION' THEN
        var_bucket_fuentes := 's3://prd-324037294240-fwdynbtch-dynamic-batch-source-repository/';
        var_roles := 'arn:aws:iam::324037294240:role/BURoleFor-pro-324037294240-procs-espec-batch';
    ELSE
        RAISE EXCEPTION 'Ambiente no reconocido: %', var_ambiente;
    END IF;

    -- Limpieza
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_carga || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_inc || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_stage || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_raw || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_filtro || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);

    -- Carga raw + dummy si archivo vacio (JAAC013/VACIOS)
    var_ctl_paso := '1';
    var_exe_cmdsql := 'CREATE TABLE ' || var_tabla_raw || ' (linea VARCHAR(4000));';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Creacion Completada', var_ctl_msjerr);

    var_ctl_paso := '2';
    var_exe_cmdsql := 'COPY ' || var_tabla_raw ||
                      ' FROM ''' || var_bucket_fuentes || var_nombre_archivo || '.' || var_extension || ''' ' ||
                      'IAM_ROLE ''' || var_roles || ''' ' ||
                      'ACCEPTINVCHARS ''?'' ' ||
                      'REGION ''us-east-1'';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Carga Completada', var_ctl_msjerr);

    EXECUTE 'SELECT COUNT(*) FROM ' || var_tabla_raw INTO var_filas_raw;
    IF var_filas_raw = 0 THEN
        var_exe_cmdsql := 'INSERT INTO ' || var_tabla_raw || ' (linea) VALUES (''0;1234567890123'');';
        CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Dummy vacio', var_ctl_msjerr);
    END IF;

    -- grep ^"[0-9];[0-9]" del FLD
    var_ctl_paso := '3';
    var_exe_cmdsql := 'CREATE TABLE ' || var_tabla_filtro || ' AS ' ||
                      'SELECT TRIM(linea) AS linea FROM ' || var_tabla_raw || ' ' ||
                      'WHERE TRIM(linea) ~ ''^[0-9];[0-9]'' AND LENGTH(TRIM(linea)) > 0';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Filtro grep', var_ctl_msjerr);

    EXECUTE 'SELECT COUNT(*) FROM ' || var_tabla_filtro INTO var_filas_filtro;
    IF var_filas_filtro = 0 THEN
        RAISE EXCEPTION '[%] Insumo BASEENTRADA sin informacion para el proceso (FLD exit 13)', var_codigo_proceso;
    END IF;

    -- Deteccion TCAMPOS
    EXECUTE 'SELECT linea FROM ' || var_tabla_filtro || ' LIMIT 1' INTO var_primera_linea;
    var_tcampos_semi := LENGTH(var_primera_linea) - LENGTH(REPLACE(var_primera_linea, ';', '')) + 1;
    IF var_tcampos_semi = 1 THEN
        var_tcampos := LENGTH(var_primera_linea) - LENGTH(REPLACE(var_primera_linea, '=', '')) + 1;
    ELSE
        var_tcampos := var_tcampos_semi;
    END IF;

    IF var_tcampos NOT IN (2, 3, 4, 5, 6, 7, 8) THEN
        RAISE EXCEPTION '[%] Insumo BASEENTRADA con % columnas no definidas en el proceso (FLD exit 2)', var_codigo_proceso, var_tcampos;
    END IF;

    RAISE NOTICE '[%] BASEENTRADA TCAMPOS=%', var_codigo_proceso, var_tcampos;

    -- TCAMPOS=6 invoca Formato5 en el FLD (solo 5 columnas de archivo)
    IF var_tcampos = 6 THEN
        var_max_col := 5;
    ELSE
        var_max_col := var_tcampos;
    END IF;

    -- Stage FastLoad equivalente (FormatoN)
    var_ctl_paso := '4';
    var_exe_cmdsql := 'CREATE TABLE ' || var_tabla_stage || ' AS ' ||
                      'SELECT ' ||
                      'ROW_NUMBER() OVER (ORDER BY 1) AS cod_dw_idx, ' ||
                      'TRIM(SPLIT_PART(linea, '';'', 1)) AS tipo_id, ' ||
                      'TRIM(SPLIT_PART(linea, '';'', 2)) AS numero_clie, ' ||
                      'TRIM(SPLIT_PART(linea, '';'', 2)) AS numero_id, ' ||
                      'TRIM(SPLIT_PART(linea, '';'', 2)) AS documento, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 3 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 3)), '''') END AS mora, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 4 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 4)), '''') END AS calificacion, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 5 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 5)), '''') END AS tipocartera, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 6 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 6)), '''') END AS saldo, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 7 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 7)), '''') END AS ingreso, ' ||
                      'CASE WHEN ' || var_max_col || ' >= 8 THEN NULLIF(TRIM(SPLIT_PART(linea, '';'', 8)), '''') END AS fecha, ' ||
                      'CAST(NULL AS VARCHAR(20)) AS numero_tmp, ' ||
                      'CAST(NULL AS CHAR(3)) AS numero_3, ' ||
                      'CAST(0 AS SMALLINT) AS length_id, ' ||
                      'CAST(0 AS SMALLINT) AS error_id ' ||
                      'FROM ' || var_tabla_filtro;
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Stage FastLoad', var_ctl_msjerr);

    -- BTEQ PASO 0: borrar comodin dummy
    var_ctl_paso := '5';
    var_exe_cmdsql := 'DELETE FROM ' || var_tabla_stage || ' WHERE tipo_id = ''0'' AND numero_id = ''1234567890123'';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 0', var_ctl_msjerr);

    -- BTEQ PASO 1: rellenar zeros documento a 16
    var_ctl_paso := '6';
    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET documento = ' ||
                      'SUBSTRING(''0000000000000000'' FROM 1 FOR (16 - LENGTH(TRIM(numero_id)))) || TRIM(numero_id) ' ||
                      'WHERE LENGTH(TRIM(numero_id)) > 1 AND LENGTH(TRIM(numero_id)) < 16;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 1', var_ctl_msjerr);

    -- BTEQ PASO 2: marcar invalidos error_id=1
    var_ctl_paso := '7';
    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET error_id = 1 ' ||
                      'WHERE tipo_id NOT IN (''0'',''1'',''2'',''3'',''4'',''5'',''6'',''7'',''8'',''9'') ' ||
                      'OR documento IS NULL ' ||
                      'OR documento = ''0000000000000000'' ' ||
                      'OR SUBSTRING(documento, 1, 11) !~ ''^[0-9]{11}'';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 2', var_ctl_msjerr);

    -- BTEQ PASO 3: numero_tmp y numero_3
    var_ctl_paso := '8';
    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET ' ||
                      'numero_tmp = CAST(CAST(documento AS BIGINT) AS VARCHAR(20)), ' ||
                      'numero_3 = CASE WHEN tipo_id = ''2'' THEN SUBSTRING(CAST(CAST(documento AS BIGINT) AS VARCHAR(20)), 1, 3) ELSE NULL END ' ||
                      'WHERE tipo_id IN (''0'',''1'',''2'',''3'',''4'',''5'',''6'',''7'',''8'',''9'') AND error_id = 0;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 3', var_ctl_msjerr);

    -- BTEQ PASO 4: length_id y error longitud > 11 (no NIT)
    var_ctl_paso := '9';
    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET length_id = LENGTH(numero_tmp) ' ||
                      'WHERE error_id = 0 AND numero_tmp IS NOT NULL AND LENGTH(TRIM(numero_tmp)) > 0;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 4a', var_ctl_msjerr);

    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET error_id = 1 ' ||
                      'WHERE tipo_id IN (''0'',''1'',''3'',''4'',''5'',''6'',''7'',''8'',''9'') ' ||
                      'AND error_id = 0 AND length_id > 11;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 4b', var_ctl_msjerr);

    -- BTEQ PASO 5: normalizacion NIT tipo 2
    var_ctl_paso := '10';
    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET numero_id = CASE ' ||
                      'WHEN numero_3 BETWEEN ''600'' AND ''900'' THEN ''00'' || SUBSTRING(numero_tmp, 1, 9) ' ||
                      'ELSE SUBSTRING(numero_tmp, 1, 11) END ' ||
                      'WHERE tipo_id = ''2'' AND LENGTH(TRIM(numero_tmp)) > 9 AND error_id = 0;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 5a', var_ctl_msjerr);

    var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET error_id = 1 ' ||
                      'WHERE tipo_id = ''2'' AND error_id = 0 AND length_id > 11 AND numero_3 IS NULL;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 5b', var_ctl_msjerr);

    -- BTEQ PASO 6: default MORA para PP0504
    IF var_codigo_proceso = 'PP0504' THEN
        var_ctl_paso := '11';
        var_exe_cmdsql := 'UPDATE ' || var_tabla_stage || ' SET mora = ''1'' ' ||
                          'WHERE (TRIM(COALESCE(mora, '''')) = '''' OR mora IS NULL);';
        CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 6', var_ctl_msjerr);
    END IF;

    -- BTEQ PASO 7: tabla _INC (inconsistencias)
    var_ctl_paso := '12';
    var_exe_cmdsql := 'CREATE TABLE ' || var_tabla_inc || ' AS ' ||
                      'SELECT ROW_NUMBER() OVER (ORDER BY 1) AS cod_dw_idx, ' ||
                      'CAST(1 AS SMALLINT) AS codigo_fte, ' ||
                      'tipo_id, numero_id, ' ||
                      'MAX(mora) AS mora, MAX(calificacion) AS calificacion, MAX(tipocartera) AS tipocartera, ' ||
                      'MAX(CASE WHEN saldo ~ ''^[0-9]+$'' THEN CAST(saldo AS BIGINT) ELSE NULL END) AS saldo, ' ||
                      'MAX(CASE WHEN ingreso ~ ''^[0-9]+$'' THEN CAST(ingreso AS BIGINT) ELSE NULL END) AS ingreso, ' ||
                      'MAX(fecha) AS fecha ' ||
                      'FROM ' || var_tabla_stage || ' WHERE error_id = 1 GROUP BY tipo_id, numero_id;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 7', var_ctl_msjerr);

    -- BTEQ PASO 8: tabla validos con transform tipo 4 + LPAD y dedup GROUP BY
    var_ctl_paso := '13';
    var_exe_cmdsql := 'CREATE TABLE ' || var_tabla_carga || ' AS ' ||
                      'SELECT ROW_NUMBER() OVER (ORDER BY 1) AS cod_dw_idx, ' ||
                      'CAST(1 AS SMALLINT) AS codigo_fte, ' ||
                      'tipo_id, numero_id, mora, calificacion, tipocartera, saldo, ingreso, fecha FROM (' ||
                      'SELECT ' ||
                      'CASE WHEN TRIM(tipo_id) = ''4'' AND LENGTH(TRIM(numero_id)) = 11 AND SUBSTRING(TRIM(numero_id), 1, 1) BETWEEN ''5'' AND ''9'' ' ||
                      '     THEN SUBSTRING(TRIM(numero_id), 1, 1) ELSE TRIM(tipo_id) END AS tipo_id, ' ||
                      'CASE WHEN ''' || var_codigo_proceso || ''' IN (''PP0833'', ''PP1024'', ''P0922'', ''PP0200'', ''PP0961'') ' ||
                      '     THEN CASE WHEN TRIM(tipo_id) = ''4'' AND LENGTH(TRIM(numero_id)) = 11 AND SUBSTRING(TRIM(numero_id), 1, 1) BETWEEN ''5'' AND ''9'' ' ||
                      '               THEN LPAD(TRIM(''0'' || SUBSTRING(TRIM(numero_id), 2, LENGTH(TRIM(numero_id)))), 11, ''0'') ' ||
                      '               ELSE LPAD(TRIM(numero_id), 11, ''0'') END ' ||
                      '     ELSE CASE WHEN TRIM(tipo_id) = ''4'' AND LENGTH(TRIM(numero_id)) = 11 AND SUBSTRING(TRIM(numero_id), 1, 1) BETWEEN ''5'' AND ''9'' ' ||
                      '               THEN LTRIM(SUBSTRING(TRIM(numero_id), 2), ''0'') ' ||
                      '               ELSE LTRIM(TRIM(numero_id), ''0'') END ' ||
                      '     END AS numero_id, ' ||
                      'MAX(mora) AS mora, MAX(calificacion) AS calificacion, MAX(tipocartera) AS tipocartera, ' ||
                      'MAX(CASE WHEN saldo ~ ''^[0-9]+$'' THEN CAST(saldo AS BIGINT) ELSE NULL END) AS saldo, ' ||
                      'MAX(CASE WHEN ingreso ~ ''^[0-9]+$'' THEN CAST(ingreso AS BIGINT) ELSE NULL END) AS ingreso, ' ||
                      'MAX(fecha) AS fecha ' ||
                      'FROM ' || var_tabla_stage || ' WHERE error_id = 0 ' ||
                      'GROUP BY 1, 2) t;';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'BTEQ PASO 8', var_ctl_msjerr);

    -- Limpieza staging
    var_ctl_paso := '14';
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_stage || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_raw || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);
    var_exe_cmdsql := 'DROP TABLE IF EXISTS ' || var_tabla_filtro || ';';
    CALL bdm_datos.sp_execstring_des(var_ctl_paso, var_codigo_proceso, in_solicitud, 'Carga Insumos', GETDATE(), var_exe_cmdsql, 'Limpieza de Recursos', var_ctl_msjerr);

    EXECUTE 'SELECT COUNT(*) FROM ' || var_tabla_carga INTO var_registros_cargados;
    RAISE NOTICE '[%] Carga BASEENTRADA completada. Validos: %', var_codigo_proceso, var_registros_cargados;

EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION '[%] Error en carga de archivo BASEENTRADA: %', var_codigo_proceso, SQLERRM;

END;
$_$
