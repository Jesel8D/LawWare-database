-- Migración aditiva candidata para autenticación local con contraseña.
-- Revisar y ejecutar con el rol migrador en una copia de la base.
-- No usar en producción hasta aprobar el aviso de privacidad institucional.
BEGIN;
SET LOCAL search_path = lawware, pg_catalog, pg_temp;

ALTER TABLE lawware.usuario
  ADD COLUMN id uuid GENERATED ALWAYS AS (id_usuario) STORED,
  ADD COLUMN correo_verificado boolean NOT NULL DEFAULT false,
  ADD COLUMN imagen_url text,
  ADD COLUMN auth_local boolean NOT NULL DEFAULT false;

ALTER TABLE lawware.usuario DROP CONSTRAINT ck_usuario_autenticado;
ALTER TABLE lawware.usuario ADD CONSTRAINT ck_usuario_autenticado
  CHECK (estado <> 'ACTIVO' OR auth0_id IS NOT NULL OR auth_local);
CREATE UNIQUE INDEX uq_usuario_id_auth ON lawware.usuario(id);
CREATE UNIQUE INDEX uq_usuario_correo_auth ON lawware.usuario(correo);

CREATE TABLE lawware.session (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  "expiresAt" timestamptz NOT NULL,
  token text NOT NULL UNIQUE,
  "createdAt" timestamptz NOT NULL DEFAULT clock_timestamp(),
  "updatedAt" timestamptz NOT NULL DEFAULT clock_timestamp(),
  "ipAddress" text,
  "userAgent" text,
  "userId" uuid NOT NULL REFERENCES lawware.usuario(id) ON DELETE CASCADE
);
CREATE INDEX ix_session_user_id ON lawware.session("userId");
CREATE INDEX ix_session_expires_at ON lawware.session("expiresAt");

CREATE TABLE lawware.account (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  "accountId" text NOT NULL,
  "providerId" text NOT NULL,
  "userId" uuid NOT NULL REFERENCES lawware.usuario(id) ON DELETE CASCADE,
  "accessToken" text,
  "refreshToken" text,
  "idToken" text,
  "accessTokenExpiresAt" timestamptz,
  "refreshTokenExpiresAt" timestamptz,
  scope text,
  password text,
  "createdAt" timestamptz NOT NULL DEFAULT clock_timestamp(),
  "updatedAt" timestamptz NOT NULL DEFAULT clock_timestamp(),
  UNIQUE ("providerId", "accountId")
);
CREATE INDEX ix_account_user_id ON lawware.account("userId");

CREATE TABLE lawware.verification (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  identifier text NOT NULL,
  value text NOT NULL,
  "expiresAt" timestamptz NOT NULL,
  "createdAt" timestamptz NOT NULL DEFAULT clock_timestamp(),
  "updatedAt" timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX ix_verification_identifier ON lawware.verification(identifier);

CREATE TABLE lawware.aceptacion_legal (
  id_presentacion uuid PRIMARY KEY REFERENCES lawware.aviso_presentacion(id_presentacion) ON DELETE RESTRICT,
  id_usuario uuid NOT NULL REFERENCES lawware.usuario(id_usuario) ON DELETE RESTRICT,
  version_terminos varchar(40) NOT NULL,
  fecha_aceptacion timestamptz NOT NULL
);
ALTER TABLE lawware.aceptacion_legal ENABLE ROW LEVEL SECURITY;
CREATE POLICY p_aceptacion_legal_privacy ON lawware.aceptacion_legal
  FOR ALL TO lawware_privacy_service USING (true) WITH CHECK (true);
GRANT SELECT, INSERT ON lawware.aceptacion_legal TO lawware_privacy_service;
GRANT EXECUTE ON FUNCTION lawware.fn_minimizar_ip_presentacion(uuid) TO lawware_privacy_service;

DO $policy$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['session','account','verification'] LOOP
    EXECUTE format('ALTER TABLE lawware.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('CREATE POLICY %I ON lawware.%I FOR ALL TO lawware_auth_service USING (true) WITH CHECK (true)', 'auth_service_' || t, t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON lawware.%I TO lawware_auth_service', t);
  END LOOP;
END $policy$;

GRANT SELECT, INSERT, UPDATE ON lawware.usuario TO lawware_auth_service;
GRANT SELECT(id_usuario,nombre,correo,estado,fecha_registro,fecha_activacion,auth_local,correo_verificado)
  ON lawware.usuario TO lawware_auth_service;

CREATE OR REPLACE FUNCTION lawware.fn_vincular_prerregistro(
  p_id_presentacion uuid, p_id_usuario uuid, p_token_seguro text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,lawware,pg_temp AS $fn$
DECLARE v_p lawware.aviso_presentacion%ROWTYPE;
BEGIN
  IF p_id_usuario IS DISTINCT FROM lawware.fn_app_user_id() THEN
    RAISE EXCEPTION 'La identidad local verificada no corresponde al titular';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM lawware.usuario WHERE id_usuario=p_id_usuario
      AND (auth0_id IS NOT NULL OR auth_local)
      AND estado IN ('PENDIENTE_REGISTRO','ACTIVO')) THEN
    RAISE EXCEPTION 'Usuario autenticable inexistente';
  END IF;
  SELECT * INTO v_p FROM lawware.aviso_presentacion WHERE id_presentacion=p_id_presentacion FOR UPDATE;
  IF NOT FOUND OR p_token_seguro IS NULL OR length(p_token_seguro)<32 OR length(p_token_seguro)>256
    OR lower(btrim(v_p.hash_token_vinculacion)) IS DISTINCT FROM encode(sha256(convert_to(p_token_seguro,'UTF8')),'hex')
    OR v_p.id_usuario IS NOT NULL OR v_p.fecha_presentacion<clock_timestamp()-interval '24 hours' THEN
    RAISE EXCEPTION 'Prerregistro inexistente, expirado o ya vinculado';
  END IF;
  UPDATE lawware.aviso_presentacion SET id_usuario=p_id_usuario WHERE id_presentacion=p_id_presentacion;
  UPDATE lawware.consentimiento SET id_usuario=p_id_usuario WHERE id_presentacion=p_id_presentacion AND id_usuario IS NULL;
  RETURN true;
END $fn$;
ALTER FUNCTION lawware.fn_vincular_prerregistro(uuid,uuid,text) OWNER TO lawware_migrador;
REVOKE ALL ON FUNCTION lawware.fn_vincular_prerregistro(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION lawware.fn_vincular_prerregistro(uuid,uuid,text) TO lawware_privacy_service;
COMMIT;
