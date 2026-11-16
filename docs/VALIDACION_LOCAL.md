# Validación local de LawWare v2.1

El 16 de noviembre de 2026 se ejecutó la instalación y la validación reorganizada dos veces sobre bases desechables. Los logs incluyen `SELECT version()`, comandos y hashes SHA-256 de SQL, fixtures, pruebas, scripts comparadores y DBML. Se utilizó **PostgreSQL 17.11 en Windows**. Las muestras y credenciales de prueba son ficticias. No se accedió a Render.

Los logs históricos originales y los cuatro documentos originales previos están preservados en `_local/imports/estado_previo/` y en el respaldo verificado. Los documentos originales tenían algunos acentos reemplazados por `?`; esta es una versión legible reconstruida y actualizada, no una copia byte a byte. Los logs en este repositorio son copias con rutas del perfil local anonimizadas; [MANIFIESTO_EVIDENCIA.json](test-results/MANIFIESTO_EVIDENCIA.json) identifica los hashes originales y de las copias.

## Repetir en la máquina de desarrollo

Se necesita PostgreSQL 16 o superior y Python 3; solo se ha probado 17.11. El directorio de datos local es `../_local/temporary/pg-local`, fuera de los repositorios. El clúster se configuró con `trust` y escucha únicamente en localhost: mientras esté activo cualquier usuario local puede suplantar un rol. Usarlo solo en una máquina de desarrollo confiable y con datos ficticios; no usarlo para producción.

En PowerShell desde la raíz compartida `LawWare/`:

```powershell
$pgBin = 'C:\Program Files\PostgreSQL\17\bin'
New-Item -ItemType Directory -Force -Path '_local\temporary' | Out-Null
# Solo si el directorio no existe; se requiere PostgreSQL 16+.
# & "$pgBin\initdb.exe" -D '_local\temporary\pg-local' --auth=trust --username=postgres --encoding=UTF8 --no-locale
& "$pgBin\pg_ctl.exe" -D '_local\temporary\pg-local' -l '_local\temporary\postgres.log' -o '-h 127.0.0.1 -p 55439' start
$env:PGHOST = '127.0.0.1'
$env:PGPORT = '55439'
$env:PYTHONUTF8 = '1'
Set-Location LawWare-database
python scripts/validation/ejecutar_validacion_local.py
# Para guardar un log UTF-8 nuevo fuera del repositorio, en lugar del comando anterior:
# python scripts/validation/capturar_validacion.py --output validacion_nueva.log
Set-Location ..
& "$pgBin\pg_ctl.exe" -D '_local\temporary\pg-local' stop -m fast
```

Los scripts buscan `psql` en `PATH`; `PSQL` puede señalar otro ejecutable local. Si no se encuentra en Windows, se intenta la ruta habitual de PostgreSQL 17. El ejecutor comprueba que el servidor en `127.0.0.1:55439` usa exactamente el directorio esperado **antes de modificarlo**; también rechaza `PGHOSTADDR` no local, `PGSERVICE`, `PGSERVICEFILE` y `PGOPTIONS` para evitar desviaciones de conexión. Crea roles exclusivamente en ese clúster, instala en bases nuevas con `psql -X -v ON_ERROR_STOP=1` y elimina esas bases desechables al finalizar. El migrador local no es superusuario, pero tiene `CREATEROLE` y membresías de prueba para `SET ROLE`. Las cuentas de aplicación no deben usar esa identidad. Las pruebas concurrentes confirman fixtures ficticios en bases separadas y luego las bases se eliminan.

Para reproducirlo en otra computadora, clone este repositorio en una carpeta y cree `_local/temporary/pg-local` como carpeta hermana del clon; instale PostgreSQL y Python localmente, use un puerto 55439 libre y ajuste la ubicación de `pgBin` en los comandos anteriores. En Linux o macOS, use los ejecutables `initdb`, `pg_ctl` y `psql` instalados, ejecute PostgreSQL como usuario no privilegiado y conserve la misma estructura y variables `PGHOST`/`PGPORT`. Esas plataformas aún no se han probado en esta etapa. El ejecutor rechaza cualquier directorio de datos distinto al esperado.

El orden de instalación es `sql/baseline/LawWare_v2_00_esquema.sql`, `LawWare_v2_01_integridad.sql`, `LawWare_v2_02_seguridad_rls.sql`, y `sql/migrations/v2.1/01_migracion_trazabilidad_auditoria_v2_1.sql`. El ejecutor corre las baterías históricas, los comparadores y cada caso nuevo individualmente y luego en orden inverso. Ejemplo para un caso individual, una vez instalada la base desechable y configurados `PGHOST`, `PGPORT`, `PGUSER` y `PGDATABASE`:

```powershell
python tests/security/casos_independientes.py --case app_identidad_a
python tests/privacy/casos_independientes.py --case token_incorrecto
python tests/audit/casos_independientes.py --case rbac_actor_correlacion
```

Las carreras de vinculación y revocación admiten `--case vinculo` y `--case revocacion`; requieren cada una una **base vacía independiente** y el login técnico de pruebas preparado por el ejecutor. No ejecutar estos scripts contra una base que se desee conservar.

## Resultados y límites

Dos ejecuciones completas reorganizadas finalizaron correctamente: [primera](test-results/reorganizado_validacion_final_1.log) y [segunda](test-results/reorganizado_validacion_final_2.log). Los hashes de estos logs identifican los archivos tal como se ejecutaron entonces; posteriormente se ajustaron los scripts de localización de `psql` y las protecciones de entorno para la revisión prepublicación, sin cambiar el DDL. Cada ejecución histórica prueba individualmente 15 casos de seguridad, 10 de privacidad y 5 de auditoría; también los repite en orden inverso. Las dos carreras se ejecutan en bases distintas con conexiones separadas bajo READ COMMITTED. Las baterías históricas se conservan como pruebas integradas: algunos de sus controles siguen encadenados, por lo que su independencia individual no está aprobada.

La comparación de catálogo verificó 31 tablas, 223 columnas, 50 FK, 31 PK, nulabilidad, 57 índices únicos no parciales, 30 funciones y 57 triggers. El inventario registra 88 índices en SQL: 31 índices no están representados en el DBML; además, el DBML no expresa 60 CHECK, 78 defaults y las acciones de las 50 FK. Las definiciones detalladas están en [comparacion_restricciones.json](test-results/comparacion_restricciones.json). El comparador identifica esas omisiones y no las interpreta como equivalencia completa; no compara exhaustivamente cuerpos de funciones ni semántica de todas las políticas RLS.

La prueba de contexto manipulado confirma que un cliente con SQL arbitrario puede cambiar `app.user_id`; no se considera un control de identidad fuerte. Se comprobó que un valor fijado para una transacción no persiste tras `ROLLBACK` en la misma conexión de prueba, pero esto no sustituye una prueba con un pool real. La cobertura de los ocho roles es parcial: algunos casos verifican permisos con consultas vacías, aunque progreso y evaluación también se probaron con filas de dos usuarios. Auth0, pool real, logs externos, otras versiones/aislamientos y restauración siguen pendientes.
