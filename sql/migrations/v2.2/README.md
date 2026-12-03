# Autenticación local v2.2 (candidata)

`00_autenticacion_local.sql` es una migración aditiva de desarrollo que permite correo y contraseña sin un proveedor externo. Reutiliza `usuario` como tabla de identidad y agrega las tablas mínimas para sesiones, credenciales y aceptación legal. Los hashes de contraseña los administra Better Auth; el SQL no recibe contraseñas en texto claro.

La migración requiere el esquema y la migración v2.1. Debe ejecutarse una sola vez con `lawware_migrador`, dentro de una copia local aislada. No cambia baselines históricos ni autoriza despliegue. La instancia vigente del aviso simplificado debe ser revisada y aprobada antes de recolectar datos reales; el aviso `0-lab` es sintético.

La cuenta se crea en `PENDIENTE_REGISTRO`. La aceptación del aviso y los términos se guarda vinculada al prerregistro, y una persona autorizada debe activar la cuenta antes de otorgar acceso académico. La migración no verifica propiedad del correo ni configura un servicio de email.
