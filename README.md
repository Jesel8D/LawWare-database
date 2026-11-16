# LawWare Database

Modelo físico LawWare v2.1. **Estado: validado en desarrollo local, con observaciones; no aprobado para producción ni como dictamen jurídico.** La fuente de verdad es el SQL en `sql/`, aplicado en el orden indicado en [validación local](docs/VALIDACION_LOCAL.md). Los tres archivos de baseline se conservan sin cambios y la migración v2.1 incluye las correcciones de la auditoría local.

- `sql/baseline/` y `sql/migrations/v2.1/`: esquema e integridad, seguridad y migración.
- `tests/`: baterías conservadas, fixtures sintéticos y casos independientes de privacidad, seguridad, auditoría y concurrencia.
- `diagrams/`: DBML de las entidades, columnas, PK, FK y unicidad representadas. Los CHECK, defaults, acciones de FK y algunos índices se documentan en SQL y en el [inventario de catálogo](docs/test-results/comparacion_restricciones.json).
- `scripts/validation/`: instalación y comprobaciones reproducibles para el clúster local aislado.
- `docs/test-results/`: resultados anonimizados, manifiesto de evidencia e inventario de restricciones.

PostgreSQL 17.11 se probó localmente. No se ha verificado la versión, configuración ni capacidades de Render. Esta migración requiere una base nueva sin historial de privacidad o auditoría; una base existente necesita una migración de datos separada.

La documentación general y las decisiones están en el repositorio hermano [LawWare-context](https://github.com/Jesel8D/LawWare-context). Los contratos de integración están en [LawWare-backend](https://github.com/Jesel8D/LawWare-backend); la interfaz futura está en [LawWare-frontend](https://github.com/Jesel8D/LawWare-frontend). Los repositorios son independientes y no se han publicado los cambios de esta etapa.
