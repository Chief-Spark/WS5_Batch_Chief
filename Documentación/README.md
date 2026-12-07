# Documentación — Reconocer Batch / producto Validación (PP1001000007)

Carpeta viva: aquí se suman diagramas, correos, decisiones y referencias a medida que avanza el análisis.

## Contenido

| Ruta | Qué es |
|---|---|
| `diagramas/secuencia_ida_vuelta_245.png` | Secuencia completa ida y vuelta: 245 → Framework Batch → 245 |
| `diagramas/diagrama_validacion_emr.svg` | Producto Validación desde la 245 hasta la estandarización en EMR Serverless (verde = por construir) |
| `correo_prueba_end_to_end/Excelentes noticias!.msg` | Correo de Carlos Calvo (5-dic-2026): prueba end-to-end de CSV + alistamiento exitosa en dev |
| `correo_prueba_end_to_end/Alistamiento End-to-End.docx` | Evidencias de la prueba (Glue jobs, Lambda builder, wheels, ejecución con Esencial) |
| `correo_prueba_end_to_end/datval617800-1001000006-2611_PP1001000006.xlsx` | Excel generado por el alistamiento en la prueba (Esencial) |
| `correo_prueba_end_to_end/ymls/` | Los 7 `.yml` de Reconocer (PP1001000001 a PP1001000007) y su README |
| `referencias/Reconocer_Validacion.xlsx` | Excel objetivo del producto Validación (hojas Estadísticas, Con datos, Sin datos, Inconsistencias) |
| `referencias/sp_cargar_baseentrada_dev.sql` | Código del SP genérico `bdm_datos.sp_cargar_baseentrada`, tomado de Redshift dev (no está en ningún repo) |
| `ymls/PP1001000007.yml` | YAML de Validación ajustado (SP nuevo en nivel 2, EMR en nivel 3). Se sube a mano a la raíz del bucket de definiciones |
| `plan1_guia_despliegue_y_pruebas.md` | Pasos con acceso a AWS: prueba del SP, solicitud de permisos, prueba manual del EMR, YAML y end-to-end |

## Estado de la prueba end-to-end (correo del 5-dic-2026)

- Probado en dev con Esencial (`PP1001000006`), rama `feature/SLCOPRBA-1999-creacion-de-job-alistamiento` de `tf_fw_dynbtch`.
- Flujo validado: `.val` → SF principal → SF hija → SP de carga y cálculo → `UnifyFilesGlueJob` → `AlistamientoGlueJob` → un `.xlsx` en el bucket de resultados.
- SP de Reconocer: HU SLCOPRBA-1579 (subtareas 1580 STRCT, 1581 PGM, 1582 DT). Solo están en ramas feature, no en `master`.

## Decisiones tomadas — Validación (PP1001000007)

1. **SP exclusivo** `bdm_tempo.sp_validacion_cargar_baseentrada`. No se modifica el genérico: solo admite 2 a 8 columnas con significado fijo de cartera (`mora`, `calificacion`, …) y deduplica con `MAX()`.
2. **Layout propuesto del `.BASEENTRADA`** (separador `;`), según la sección "Datos entregados por el cliente" del Excel:
   `tipo_id; numero_id; direccion; ciudad_direccion; departamento_direccion; telefono; departamento_telefono; ciudad_telefono; celular; email`.
3. **El `.val` es el universo.** El SP cruza la base de entrada con la tabla `_val` por `tipo_id` + `numero_id` normalizados. Las reglas de normalización del documento (tipo 4 y NIT tipo 2) son las mismas de PESVNO: **confirmado**.
4. **Casos del cruce:**
   - En `.val` y en `.BASEENTRADA`: se valida y su dirección va al EMR.
   - En `.val` sin `.BASEENTRADA`: sale en el Excel con las columnas de validación vacías.
   - En `.BASEENTRADA` sin `.val`: no se procesa (ya debería estar en el `.inc` de PESVNO).
5. **Orden de niveles:** nivel 1 cargas existentes en paralelo (`validos`, `inc`, `par`) → nivel 2 SP nuevo (carga + validación + cruce + `UNLOAD`) → nivel 3 paso `tipo: emr`.
6. **Intercambio con EMR por S3 en Parquet**, en `result-repository/emrTemp/PP1001000007/<package_id>/entrada/` y `.../salida/`. Solo viajan `id_registro, direccion, ciudad, depto`.
7. **Script PySpark propio** que llama a la librería con `java_method('com.matchory.packages.jpostal.colombia.SimpleAddressProcessor', 'standardizeRawToLocationJson', direccion, ciudad)`. La librería (repo `stndrztn`) es Java puro para Colombia; no necesita `libpostal` ni modelos nativos.
8. Las direcciones de Reconocer (`mat_info_ubicacion.dato`) ya están estandarizadas; solo se estandariza la del cliente.

## Avance

### Plan 1 — estado (5-dic-2026)

| Paso | Estado |
|---|---|
| SP de carga, cruce y UNLOAD | Commit `b973480` en `pgm`, desplegado en dev |
| Script, subida de script y JARs, permisos (definition `scripts/*` y `jars/*`, `DeleteObject` en `emrTemp/*`) | Commit `beedd3d` en `tf_fw_dynbtch`, rama `feature/SLCOPRBA-1999-creacion-de-job-alistamiento` |
| Destino `CONTACTDATASTDR_EXEC` (rol propio `...-fwdynbtch-emr-exec`) | Comentado en `develop/terraform.tfvars`; descomentar cuando exista el rol |
| JARs en `src/dynamicBatchEmr/jars/` | Pendiente: copiar los 4 JARs (1.1.3 y Jackson 2.18.9) |
| YAML `ymls/PP1001000007.yml` (`emr_target: CONTACTDATASTDR_EXEC`) | Subir a S3 al final, cuando el destino nuevo funcione |
| Despliegue, permisos del lado identidad y pruebas | Pendiente, con acceso a AWS: ver `plan1_guia_despliegue_y_pruebas.md` |

### Script del EMR y Terraform (tf_fw_dynbtch)

- `src/dynamicBatchEmr/estandarizar_direcciones.py`: lee `--entrada` (Parquet del SP), descarta direcciones vacías, llama a `SimpleAddressProcessor.standardizeRawToLocationJson(direccion, ciudad)` con `java_method` y escribe `--salida` en Parquet `overwrite`. Si la entrada no existe o viene sin columnas, escribe la salida vacía con su esquema.
- El bucket llega con `--conf spark.reconocer.bucket=...` en `emr_targets` (sin cambios al builder).
- `glue.tf`: `aws_s3_object.emr_estandarizar_direcciones_script` → `definition-repository/scripts/estandarizar_direcciones.py`.
- `data.tf`: lectura de `scripts/*` en el bucket de definiciones y `s3:DeleteObject` bajo `result-repository/emrTemp/*` para los execution roles de EMR cross-account.
- YAML: el paso EMR recibe `--entrada emrTemp/{product_id}/{package_id}/entrada/ --salida emrTemp/{product_id}/{package_id}/salida/`. `{package_id}` es el nombre del archivo sin extensión, el mismo paquete que arma el SP.

### SP de carga, cruce y UNLOAD (5-dic-2026)

- Repo `sp_rcncr_btch_rdshft_pgm`, rama `feature/SLCOPRBA-1581-pgm-sp-batch`. En `strct` y `dt` no hace falta nada: las tablas se crean por solicitud dentro del SP.
- `deploy/redshift/reconocer/SQL/sp_validacion_cargar_baseentrada.sql` → `bdm_tempo.sp_validacion_cargar_baseentrada` (mismos 6 parámetros que los demás SP).
- `RevSQL/sp_validacion_cargar_baseentrada.sql` (DROP PROCEDURE) y una línea en `deploy.par` / `rollback.par`.
- Resultado por solicitud:
  - `bdm_tempo.<pp>_<solicitud>_baseentrada`: filas válidas, una por línea (sin deduplicar), `id_registro` fijo y `en_val` (1 = está en el `.val`).
  - `bdm_tempo.<pp>_<solicitud>_baseentrada_inc`: documento inválido o una cantidad de columnas distinta de 10.
  - Parquet en `result-repository/emrTemp/PP1001000007/<paquete>/entrada/` con `id_registro, direccion, ciudad_direccion, departamento_direccion` (solo `en_val = 1`).
- Diferencias con el SP genérico: valida cada línea (no solo la primera), sin `MAX()`, `COPY` con delimitador TAB, un documento no numérico va a `_inc` en lugar de abortar la carga, `UNLOAD ... CLEANPATH` para reprocesos.
- En el YAML (fase 3), el SP va en el nivel 2, después de `sp_cargar_validos`, y reemplaza a `bdm_datos.sp_cargar_baseentrada` para este producto.

## Pendientes

- Confirmar el layout real del `.BASEENTRADA` de Validación (orden, separador, si la ciudad viene como nombre o código DANE).
- Infraestructura: permisos del lado identidad en `BURoleForEMRServerless_SPLatam` (texto listo en la guía, sección 2).
- Confirmar qué deja un `UNLOAD` sin filas y la duración del EMR con 3 millones de direcciones.
- Si una dirección hace fallar a la librería (excepción Java), falla todo el job: revisar en la prueba de volumen.
- Para QA, STG y PRD: replicar `entry_point` y `spark.reconocer.bucket` en el `terraform.tfvars` de cada ambiente.
- Regla del "% Coincidencia" (aún no definida por negocio).
- Siguiente etapa: `COPY` de la salida del EMR a Redshift, comparación y llenado de las columnas de validación del Excel.
