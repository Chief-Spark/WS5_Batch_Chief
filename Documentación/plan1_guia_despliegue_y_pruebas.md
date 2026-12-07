# Plan 1 — Guía de despliegue y pruebas (estandarización de direcciones, PP1001000007)

Pasos que requieren acceso a AWS (dev). El código ya está listo; aquí está qué hacer, en qué orden y qué esperar.

Valores de dev usados abajo:

| Qué | Valor |
|---|---|
| Source repository | `dev-651706752126-fwdynbtch-dynamic-batch-source-repository` |
| Result repository | `dev-651706752126-fwdynbtch-dynamic-batch-result-repository` |
| Definition repository | `dev-651706752126-fwdynbtch-dynamic-batch-definition-repository` |
| Aplicación EMR | `00g9gc73posr6j09` (cuenta 647096294147) |
| Execution role del job | `arn:aws:iam::647096294147:role/BURoleForEMRServerless_SPLatam` |

## 1. SP en Redshift dev (fase 1)

1. Desplegar `sp_rcncr_btch_rdshft_pgm` (rama `feature/SLCOPRBA-1581-pgm-sp-batch`, commit `b973480`) con el pipeline de siempre. Solo agrega `sp_validacion_cargar_baseentrada.sql` en `deploy.par`.
2. Subir `docs/pruebas/insumos/tstval9990001-1001000007-2612.BASEENTRADA` (del repo `pgm`) a
   `s3://<source-repository>/PP1001000007/tstval9990001-1001000007-2612.BASEENTRADA`.
3. Ejecutar `docs/pruebas/pruebas_validacion_cargar_baseentrada.sql` paso a paso.
4. Esperado: 5 válidas, 2 en `_inc`, 3 filas en `result-repository/emrTemp/PP1001000007/tstval9990001-1001000007-2612/entrada/`.
5. **Anotar** qué deja el `UNLOAD` cuando no hay filas (paso 5 del script): ningún archivo o un Parquet vacío. El script del EMR tolera los dos casos.

## 2. Permisos (solicitud a infraestructura)

El Terraform del framework ya cubre el **lado recurso** para los execution roles de `emr_targets` con `assume_role_arn`:

- `definition-repository`: lectura de `scripts/*` (statement nuevo `AllowEmrTargetsCrossAccountScriptsRead`).
- `result-repository`: lectura y escritura (`AllowEmrTargetsCrossAccountRW`, ya existía) y borrado bajo `emrTemp/*` (statement nuevo `AllowEmrTargetsCrossAccountTempDelete`).
- KMS del framework: el rol ya está en la key policy.

Falta el **lado identidad** en la cuenta 647096294147. Texto para pedirlo:

> Agregar a la policy del rol `BURoleForEMRServerless_SPLatam` (cuenta 647096294147):
>
> ```json
> {
>   "Version": "2012-10-17",
>   "Statement": [
>     {
>       "Sid": "LeerScriptFramework",
>       "Effect": "Allow",
>       "Action": ["s3:GetObject", "s3:GetObjectVersion"],
>       "Resource": "arn:aws:s3:::dev-651706752126-fwdynbtch-dynamic-batch-definition-repository/scripts/*"
>     },
>     {
>       "Sid": "ListarResultRepository",
>       "Effect": "Allow",
>       "Action": ["s3:ListBucket", "s3:GetBucketLocation"],
>       "Resource": "arn:aws:s3:::dev-651706752126-fwdynbtch-dynamic-batch-result-repository"
>     },
>     {
>       "Sid": "LeerEscribirEmrTemp",
>       "Effect": "Allow",
>       "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
>       "Resource": "arn:aws:s3:::dev-651706752126-fwdynbtch-dynamic-batch-result-repository/emrTemp/*"
>     },
>     {
>       "Sid": "KmsFramework",
>       "Effect": "Allow",
>       "Action": ["kms:Decrypt", "kms:GenerateDataKey", "kms:DescribeKey"],
>       "Resource": "<ARN de la KMS del framework en 651706752126 (output kms / consola)>"
>     }
>   ]
> }
> ```

## 3. Script en S3 y prueba manual del EMR (fase 2)

1. Desplegar `tf_fw_dynbtch` (cambios en `trunk/glue.tf`, `trunk/data.tf`, `develop/terraform.tfvars` y `src/dynamicBatchEmr/estandarizar_direcciones.py`). Queda en `s3://<definition-repository>/scripts/estandarizar_direcciones.py`.
   - Antes de que Terraform suba el script, se puede subir a mano a esa misma ruta para probar.
2. Con la entrada de la prueba 1 ya en S3, lanzar el job a mano (consola de EMR Serverless → aplicación `00g9gc73posr6j09` → Submit job, o CLI con credenciales de la cuenta 647096294147):

```bash
aws emr-serverless start-job-run \
  --application-id 00g9gc73posr6j09 \
  --execution-role-arn arn:aws:iam::647096294147:role/BURoleForEMRServerless_SPLatam \
  --name prueba-estandarizar-direcciones \
  --job-driver '{
    "sparkSubmit": {
      "entryPoint": "s3://dev-651706752126-fwdynbtch-dynamic-batch-definition-repository/scripts/estandarizar_direcciones.py",
      "entryPointArguments": ["--entrada", "emrTemp/PP1001000007/tstval9990001-1001000007-2612/entrada/",
                              "--salida",  "emrTemp/PP1001000007/tstval9990001-1001000007-2612/salida/"],
      "sparkSubmitParameters": "--conf spark.jars=s3://dev-647096294147-emrsless-reconocer-lib/jars/address-standardization-j17-1.1.3.jar,s3://dev-647096294147-emrsless-reconocer-lib/jars/jackson-databind-2.18.9.jar,s3://dev-647096294147-emrsless-reconocer-lib/jars/jackson-core-2.18.9.jar,s3://dev-647096294147-emrsless-reconocer-lib/jars/jackson-annotations-2.18.9.jar --conf spark.reconocer.bucket=dev-651706752126-fwdynbtch-dynamic-batch-result-repository"
    }
  }'
```

3. Esperado: job `SUCCESS`; en `.../salida/` un Parquet con 3 filas y las columnas
   `id_registro, contactstandardized, contactstandardizedscore, standardizedmunicipality, standardizeddepartment, standardizeddanecode`.
   En el log del driver: `Filas de entrada: 3`.
4. Entrada vacía: repetir con `tstval9990002-...` (paso 5 de la prueba 1). Debe terminar en `SUCCESS` con un Parquet sin filas.
5. Volumen: con un `.BASEENTRADA` de ~3 millones de filas, medir duración y costo. Si pasa de 2 horas, subir `timeout_segundos` del paso EMR en el YAML.

Errores típicos:

| Mensaje | Causa |
|---|---|
| `Access Denied` al leer el `entryPoint` | Falta la lectura de `scripts/*` (sección 2) o no se desplegó la bucket policy |
| `ClassNotFoundException ... SimpleAddressProcessor` | JAR mal referenciado en `spark.jars` |
| `NoSuchElementException: spark.reconocer.bucket` | Falta el `--conf spark.reconocer.bucket=...` |
| `Access Denied` / `KMS` al escribir `salida/` | Falta la escritura o la KMS en el rol (sección 2) |

## 4. YAML y destino EMR (fase 3)

1. `develop/terraform.tfvars` → `emr_targets.CONTACTDATASTDR` ya apunta a `scripts/estandarizar_direcciones.py` y lleva `spark.reconocer.bucket`. Se aplica con el despliegue del punto 3.1.
2. Subir a mano `Documentación/ymls/PP1001000007.yml` a `s3://<definition-repository>/PP1001000007.yml` (reemplaza al del correo).

## 5. Prueba end-to-end (fase 4)

1. Dejar en la 245 un `.val` real de Validación con su `.inc`, `.PAR` y un `.BASEENTRADA` de 10 columnas.
2. Revisar en la Step Function hija: nivel 1 (cargas) → nivel 2 (`sp_validacion_cargar_baseentrada`) → nivel 3 (EMR `SUCCESS`) → niveles 4 a 7.
3. Verificar en S3 `emrTemp/PP1001000007/<paquete>/entrada/` y `salida/`, y en Redshift `bdm_tempo.<pp>_<solicitud>_baseentrada`.
4. Idempotencia: reprocesar el mismo paquete. Las tablas se recrean, `entrada/` se limpia (`CLEANPATH`) y `salida/` se reemplaza (`overwrite`).
5. Cerrar con: duración del EMR, filas estandarizadas y cualquier ajuste al layout.
