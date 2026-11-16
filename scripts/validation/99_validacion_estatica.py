"""Validacion ESTATICA (no sustituye ejecutar PostgreSQL): LawWare v2 + v2.1."""
from __future__ import annotations
from pathlib import Path
import re, json

ROOT = Path(__file__).resolve().parents[2]
DBML = ROOT / 'diagrams' / 'modelo_dbdiagram_v2_1.dbml'
MIGRATION = ROOT / 'sql' / 'migrations' / 'v2.1' / '01_migracion_trazabilidad_auditoria_v2_1.sql'
BASE_SCHEMA = ROOT / 'sql' / 'baseline' / 'LawWare_v2_00_esquema.sql'
BASE_INTEGRITY = ROOT / 'sql' / 'baseline' / 'LawWare_v2_01_integridad.sql'
BASE_SECURITY = ROOT / 'sql' / 'baseline' / 'LawWare_v2_02_seguridad_rls.sql'

def tables_and_columns(raw):
    tables={}
    for m in re.finditer(r'(?m)^Table\s+(\w+)\s*\{',raw):
        name=m.group(1); j=m.end(); depth=1
        while depth and j<len(raw):
            depth += (raw[j]=='{')-(raw[j]=='}'); j+=1
        block=raw[m.end():j-1]
        body=re.sub(r'(?ms)^\s*indexes\s*\{.*?\n\s*\}', '', block)
        cols={}
        for line in body.splitlines():
            line=line.strip()
            if not line or line.startswith(('//','Note:', '#')): continue
            c=re.match(r'(\w+)\s+(uuid|varchar(?:\(\d+\))?|char(?:\(\d+\))?|text|smallint|integer|int|boolean|timestamptz|inet|jsonb|numeric(?:\([^)]*\))?)',line)
            if c: cols[c.group(1)]=c.group(2)
        tables[name]=cols
    return tables

raw=DBML.read_text(encoding='utf-8')
migration=MIGRATION.read_text(encoding='utf-8')
base=BASE_SCHEMA.read_text(encoding='utf-8')
base_integrity=BASE_INTEGRITY.read_text(encoding='utf-8')
base_security=BASE_SECURITY.read_text(encoding='utf-8')
tables=tables_and_columns(raw)
refs=[]
for line in raw.splitlines():
    if not line.startswith('Ref: '): continue
    lhs,rhs=line[5:].split(' > ')
    def parse_side(side):
        match=re.fullmatch(r'(\w+)\.\(([^)]+)\)',side.strip())
        if match: return match.group(1),[s.strip() for s in match.group(2).split(',')]
        match=re.fullmatch(r'(\w+)\.(\w+)',side.strip())
        if match: return match.group(1),[match.group(2)]
        raise ValueError('Referencia DBML no reconocida: '+side)
    a=parse_side(lhs); b=parse_side(rhs)
    refs.append((a,b))
    if a[0] not in tables or b[0] not in tables:
        raise AssertionError(f'Referencia a tabla inexistente {a} / {b}')
    for col in a[1]:
        if col not in tables[a[0]]: raise AssertionError(f'Columna FK origen ausente: {a[0]}.{col}')
    for col in b[1]:
        if col not in tables[b[0]]: raise AssertionError(f'Columna FK destino ausente: {b[0]}.{col}')
    if len(a[1])!=len(b[1]): raise AssertionError('FK compuesta de distinta aridad')

checks={
 'modelo_31_tablas': len(tables)==31,
 'campos_223': sum(map(len,tables.values()))==223,
 'fks_dbml_50':len(refs)==50,
 'sin_relacion_usuario_modulo': 'creado_por' not in tables['modulo'],
 'origen_revocacion_fk':any(a[0]=='consentimiento' and a[1]==['id_evento_origen','id_aviso'] for a,b in refs),
 'actor_db_auditoria': 'rol_sesion_db' in tables['auditoria'] and 'session_user' in migration,
 'token_hash_no_secreto': 'hash_token_vinculacion' in tables['aviso_presentacion'],
 'consentimiento_completo_deferido': 'DEFERRABLE INITIALLY DEFERRED' in migration,
 'hash_evidencia_sha256': 'sha256(convert_to(' in migration,
 'revocacion_relacionada': 'id_evento_origen' in tables['consentimiento'],
 'auditoria_nueva_cobertura': migration.count('CREATE TRIGGER tr_auditoria_')>=16,
 'sin_insercion_directa_api_auditoria': 'GRANT INSERT ON lawware.auditoria TO lawware_audit_writer;' in base_security,
 'sin_update_auditoria': 'tr_auditoria_append_only' in base_integrity,
 'control_preflight_existentes': 'requiere una BD de desarrollo sin evidencia historica' in migration,
 'revocar_escritura_directa_consentimiento': 'REVOKE UPDATE(id_usuario)' in migration,
 'consentimiento_tiene_sello_cierre': 'fn_sellar_evento_consentimiento' in migration,
 'fuentes_de_logs_fallidos_separadas': 'fn_timestamp_auditoria' in migration,
}
result={
 'resultado':'APROBADA_REVISION_ESTATICA' if all(checks.values()) else 'FALLO_REVISION_ESTATICA',
 'tablas':len(tables),
 'columnas_dbml':sum(map(len,tables.values())),
 'referencias_dbml':len(refs),
 'columnas_nuevas':sum(map(len,tables.values()))-208,
 'controles':checks,
 'limites':[
 'No se ha ejecutado PostgreSQL ni confirmado que el SQL compile.',
 'No se han probado roles reales, RLS, concurrencia ni restauracion en Render.',
 'Requiere BD vacia de evidencia; para bases pobladas hace falta migracion de datos.',
 'Los fallos y SELECT sensibles deben registrarse en el backend o en plataforma de logs.'
 ]
}
# Evidencia historica conservada; esta ejecucion escribe solo a stdout.
print(json.dumps(result,indent=2,ensure_ascii=False))
if not all(checks.values()): raise SystemExit(2)
