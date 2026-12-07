# Definiciones batch Reconocer (.yml) — resumen para Carlos

> Objetivo: dejar en claro cómo quedaron los 7 `.yml` de los productos Reconocer, qué se tomó de tu propuesta, qué conservamos del contrato de datos, y qué Stored Procedures (SP) hacen falta en Redshift para que el flujo corra de punta a punta.

## 1. Los 7 productos

| Archivo `.yml` | Código | Producto | Sufijo de salida |
|---|---|---|---|
| `PP1001000001.yml` | 1001000001 | Ampliado | AMP |
| `PP1001000002.yml` | 1001000002 | Avanzado | AVZ |
| `PP1001000003.yml` | 1001000003 | Conocimiento del cliente | CDC |
| `PP1001000004.yml` | 1001000004 | Digital | DIG |
| `PP1001000005.yml` | 1001000005 | Entorno | ENT |
| `PP1001000006.yml` | 1001000006 | Esencial | ESC |
| `PP1001000007.yml` | 1001000007 | Validación | VLD |

El nombre de la definición, la carpeta y la Step Function usan `PP` + el código de 10 dígitos.

> **Actualización 2026-11-09.** Las salidas ya no usan el sufijo de 3 letras (AMP, VLD, …) en `origen`: el builder exige que
> el primer grupo sea `PP` + dígitos, así que quedó `(PP1001000001)()(.OUT1)`, `(.OUT2)` y `(.OUT99)`. Los SP de cálculo
> (`bdm_tempo.sp_<producto>_con_datos / sin_datos / inconsistencias`) hacen su propio UNLOAD a
> `mergeTemp/<base>_PP<código>.OUT1 / .OUT2 / .OUT99`, así que ya no hay SP `_out_1` ni `_out_99`. Las secciones 3 y 4
> de este README describen el diseño anterior (SP `bdm_datos.sp_pp..._calculo_*` y `_out_*`) y están desactualizadas.

> **Actualización 2026-12-02 (Excel de alistamiento y hoja Estadísticas).** Los 7 `.yml` cambiaron así:
> - **Nuevo nivel de estadísticas** al final de los cálculos (nivel 5; nivel 6 en Validación por el paso EMR inicial) con
>   `bdm_tempo.sp_<producto>_estadisticas`, que hace su UNLOAD a `mergeTemp/<base>_PP<código>.OUT3`. No depende de los
>   otros tres SP: recalcula la población desde las tablas `.val`, `.inc` y `mat_info_*`.
> - **Cuarta carpeta de salida** `(PP<código>)()(.OUT3)`.
> - **`formato: xlsx` en las cuatro carpetas** (antes vacío; solo Esencial lo tenía). `UnifyFilesGlueJob` las concatena como
>   CSV y `AlistamientoGlueJob` entrega **un solo** `<base>_PP<código>.xlsx` con las hojas Estadísticas, con datos, sin datos e
>   inconsistencias.
> - **Bloque `salidas.alistamiento`** (`aplica: true` y `plantilla`). El Builder lo exige para crear el paso; el job de Glue no
>   lee la plantilla (los encabezados salen del esquema `PP<código>.json` del wheel `reconocer_excel`). Los nombres
>   `Plantillas/ReconocerMaster/<Producto>.json` siguen el que ya usaba Esencial; confirmar cuáles existen en el bucket de
>   definiciones.
> - Sin la carpeta `.OUT3` el Excel sale con las tres hojas de datos de siempre.

## 2. Qué se mezcló

**De tu propuesta** se tomó: el **cálculo en 3 ramas** por producto — con datos de ubicación / sin datos de ubicación / inconsistencias. Las 3 corren en paralelo dentro del nivel de cálculo.

**Del contrato de datos** se conservó (es lo que hace que el flujo funcione de punta a punta):

- Esquema **`bdm_datos`** (en tus `.yml` venía `bdm_tempo`).
- Nombres **por código** `sp_pp100100000X_...` (en tus `.yml` venían por nombre de producto, p. ej. `sp_esencial_...`). El framework pasa el código en los nombres de tabla; el SP no debe tener un código fijo (regla del contrato).
- Niveles de **carga** de insumos y de **salida** `_out_1` / `_out_99`.
- `ruta: PP<código>` (en tus `.yml` venía `PPESENC`, `PPVALID`, …, que rompe el retorno a la 245).
- Sintaxis del framework: EMR como procedimiento `tipo: emr` + `emr_target` (no `step_type: EMR_SERVERLESS`, no ARNs en el `.yml`); sin `pipeline: BATCH`; sin el paso Glue `output_merge` (ese Glue corre solo al final del ciclo, no se declara).

## 3. Estructura de niveles

**Productos 001 a 006:**

1. **Nivel 1 — Carga de insumos** (S3 → tablas en Redshift)
2. **Nivel 2 — Cálculo** (3 ramas, en paralelo) — *tus 21 SP*
3. **Nivel 3 — Salida OUT1** (resultado para el cliente)
4. **Nivel 4 — Salida OUT99** (inconsistencias)

**Producto 007 (Validación):** igual, pero con un nivel extra al inicio:

1. **Nivel 1 — Estandarización EMR Serverless** (`tipo: emr`, `emr_target: CONTACTDATASTDR`)
2. Nivel 2 — Carga
3. Nivel 3 — Cálculo (3 ramas)
4. Nivel 4 — Salida OUT1
5. Nivel 5 — Salida OUT99

## 4. Los SP que referencian los `.yml`

### 4.1 Cálculo — 21 SP (los tuyos)

3 por producto × 7 productos. Esquema `bdm_datos`, nombre por código:

```
bdm_datos.sp_pp1001000001_calculo_con_datos
bdm_datos.sp_pp1001000001_calculo_sin_datos
bdm_datos.sp_pp1001000001_calculo_inconsistencias
... (igual para 1001000002 .. 1001000007)
```

### 4.2 Salida — 14 SP

2 por producto × 7. Exportan el resultado de Redshift a S3 (`UNLOAD`) para que el `output_merge` arme el Excel y vuelva a la 245:

```
bdm_datos.sp_pp1001000001_out_1    # resultado para el cliente  -> <base>_AMP.OUT1
bdm_datos.sp_pp1001000001_out_99   # inconsistencias            -> <base>_AMP.OUT99
... (igual para cada producto, con su sufijo)
```

### 4.3 Carga — 4 SP (YA EXISTEN, compartidos — no hay que crearlos)

Cargan los archivos de entrada como tablas en Redshift antes del cálculo:

```
bdm_datos.sp_cargar_validos        # .val  (de PESVNO)
bdm_datos.sp_cargar_inc            # .inc  (de PESVNO)
bdm_datos.sp_cargar_baseentrada    # .BASEENTRADA
bdm_datos.sp_cargar_par            # .PAR
```

**Estos 4 ya existen en Redshift y son genéricos.** El producto `PP0742`, que ya corre
en PRODUCCIÓN en el framework, los usa con estos mismos nombres exactos (ver
`tf_fw_dynbtch/src/dynamicProcessDefinitions/PP0742.yml`, nivel 1). No llevan el código
del producto en el nombre (es `sp_cargar_par`, no `sp_cargar_par_pp0742`): leen el archivo
según los 6 parámetros que el framework les pasa. Reconocer los reutiliza tal cual.

### Resumen de conteo — SP nuevos a crear = 35 (no 21)

| Tipo | Cantidad | ¿Por producto? | ¿Ya existe? |
|---|---|---|---|
| Carga | 4 | no — compartidos | **Sí** (los usa PP0742 en prod) — **no se crean** |
| Cálculo | 21 | sí (3 c/u) | No — **los tuyos** |
| Salida `_out_1` / `_out_99` | 14 | sí (2 c/u) | No — por crear (contrato: "No existen") |

Total de SP **nuevos** para Reconocer: **35** (21 cálculo + 14 salida). Los 4 de carga ya están.

> Referencia del patrón: `PP0742` tiene el cálculo en **un solo** SP (`sp_pp0742`) + 2 de
> salida (`sp_pp0742_out1`, `sp_pp0742_out99`) = 3 por producto. Tú partiste el cálculo en
> 3 ramas, por eso el cálculo sube de 7 a 21; las salidas siguen siendo 2 por producto.

## 5. Por qué hay carga y salida, y no solo los 21 de cálculo

El framework corre en niveles secuenciales y cada uno cumple un rol en el viaje del dato:

```
Archivos en S3 (.val .inc .BASEENTRADA .PAR)   <- están en S3, no dentro de Redshift
        v
[Carga]    S3  ->  tablas en Redshift
        v
[Cálculo]  lee esas tablas y calcula            <- tus 21 SP
        v
[Salida]   Redshift  ->  S3 (.OUT1 / .OUT99)
        v
output_merge -> Excel -> vuelve a la 245
```

- **Carga:** Redshift no calcula sobre un archivo suelto en S3; necesita los insumos como **tablas**. Sin la carga, el cálculo falla con `relation ... does not exist`.
- **Salida:** el resultado del cálculo queda **dentro de Redshift**; para que vuelva al cliente tiene que salir a S3 como archivo plano (`UNLOAD`). Sin la salida, nada vuelve a la 245.

Los 21 de cálculo (los tuyos) son el corazón: la lógica de negocio por producto. Carga y salida son el "cableado" que conecta ese cálculo con la entrada y la entrega.

## 6. Preguntas para confirmar contigo

1. **Carga (4 SP):** ¿confirmas que reutilizamos los `sp_cargar_*` genéricos que ya usa PP0742 en prod, o para Reconocer hace falta una carga distinta? (Nuestra lectura: se reutilizan tal cual.)
2. **Salida (14 SP):** ¿los asumes tú o el equipo batch? Hoy los `.yml` los nombran (`_out_1`/`_out_99` por producto) pero no existen en Redshift.
3. **¿Tus SP de cálculo ya hacen el `UNLOAD` a S3 por dentro?** Si calculas y exportas en el mismo SP, no harían falta los 14 de salida y el total bajaría. Si no (como en PP0742, que los tiene separados), hacen falta los 14.
4. **¿Esquema definitivo `bdm_datos`?** Lo dejamos así por el contrato y porque es el que usa PP0742; tus `.yml` traían `bdm_tempo`. Confirmemos cuál es el bueno.
5. **¿Las 3 ramas aplican a los 7 productos por igual?** Lo asumimos uniforme; si algún producto no se parte en 3, lo ajustamos.

## 7. Puntos del framework a tener en cuenta (ajustes vs. tus `.yml` originales)

- `step_type: "EMR_SERVERLESS"` → `tipo: emr` (procedimiento, no nivel). El `application_id`, el `execution_role_arn` y el rol cross-account los resuelve el framework desde `emr_targets` de Terraform; no van en el `.yml`.
- `step_type: "GLUE"` / `output_merge` como nivel → se quita. El Glue `output-merge` corre automáticamente al final del ciclo.
- `pipeline: BATCH` → no es una clave válida; se quita.
- `ruta: PPESENC` / `PPVALID` / … → debe ser `PP<código>` exacto (mayúsculas incluidas), o las salidas no vuelven y da `ProductIDExtractionError`.
- Obligatorios: `.val`, `.inc`, `.BASEENTRADA`, `.PAR` (no solo `.val`).
- `PPVali01.yml` tenía la indentación mal en el nivel 1 (no parseaba).
- `execution_role_arn` que usaste (`...rcncr-ws5-emr-exec`) es el del PoC; el vigente en dev es `BURoleForEMRServerless_SPLatam`. De todos modos ya no va en el `.yml`.
