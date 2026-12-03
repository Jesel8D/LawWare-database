# LawWare Database

Modelo físico LawWare v2.1. **Estado: validado en desarrollo local, con observaciones; no aprobado para producción ni como dictamen jurídico.** La fuente de verdad es el SQL en `sql/`, aplicado en el orden indicado en [validación local](docs/VALIDACION_LOCAL.md). Los tres archivos de baseline y la migración histórica v2.1 se conservan sin cambios. `sql/migrations/v2.2/00_autenticacion_local.sql` es una migración candidata, aditiva y probada en un clúster temporal; no está desplegada ni reemplaza una revisión legal.

- `sql/baseline/` y `sql/migrations/v2.1/`: esquema e integridad, seguridad y migración.
- `sql/migrations/v2.2/`: identidad local, sesiones, credenciales y evidencia mínima de aceptación como cambio candidato separado.
- `tests/`: baterías conservadas, fixtures sintéticos y casos independientes de privacidad, seguridad, auditoría y concurrencia.
- `diagrams/`: DBML de las entidades, columnas, PK, FK y unicidad representadas. Los CHECK, defaults, acciones de FK y algunos índices se documentan en SQL y en el [inventario de catálogo](docs/test-results/comparacion_restricciones.json).
- `scripts/validation/`: instalación y comprobaciones reproducibles para el clúster local aislado.
- `docs/test-results/`: resultados anonimizados, manifiesto de evidencia e inventario de restricciones.

PostgreSQL 17.11 se probó localmente. No se ha verificado la versión, configuración ni capacidades de Render. Esta migración requiere una base nueva sin historial de privacidad o auditoría; una base existente necesita una migración de datos separada.

La documentación general y las decisiones están en el repositorio hermano [LawWare-context](https://github.com/Jesel8D/LawWare-context). Los contratos de integración están en [LawWare-backend](https://github.com/Jesel8D/LawWare-backend), y la interfaz está en [LawWare-frontend](https://github.com/Jesel8D/LawWare-frontend). La migración candidata v2.2 se publicó en la rama `feat/esquema-autenticacion-local`; no se ha integrado a `main` ni desplegado en una base persistente.
