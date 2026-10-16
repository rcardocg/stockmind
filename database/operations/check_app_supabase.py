"""Read-only API metadata checks using the same .env as Flutter. Prints no keys/data."""
import base64
import json
from pathlib import Path
import urllib.error
import urllib.request
from urllib.parse import urlparse

root = Path(__file__).resolve().parents[2]
env = {}
for line in (root / '.env').read_text().splitlines():
    if line.strip() and not line.lstrip().startswith('#') and '=' in line:
        key, value = line.split('=', 1)
        env[key.strip()] = value.strip().strip('\"\'')
url = env['SUPABASE_URL'].rstrip('/')
key = env['SUPABASE_ANON_KEY']
assert urlparse(url).scheme == 'https', 'HTTPS requerido'
assert not key.startswith('sb_secret_'), 'No usar claves privilegiadas'
print('Proyecto configurado:', urlparse(url).hostname, '| esquema: public')
if key.count('.') == 2:
    part = key.split('.')[1]
    claims = json.loads(base64.urlsafe_b64decode(part + '=' * (-len(part) % 4)))
    assert claims.get('role') == 'anon', 'Solo clave anon/publica'
    print('Referencia URL/clave:', 'coincide' if claims.get('ref') == urlparse(url).hostname.split('.')[0] else 'no verificable o distinta')

headers = {'apikey': key, 'Accept-Profile': 'public'}
if key.count('.') == 2:
    headers['Authorization'] = 'Bearer ' + key

def get(path, accept='application/json'):
    request = urllib.request.Request(url + path, headers={**headers, 'Accept': accept})
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            status, body = response.status, response.read()
    except urllib.error.HTTPError as error:
        status, body = error.code, error.read()
    try:
        data = json.loads(body)
    except ValueError:
        data = {}
    # Never print rows, tokens, response bodies or account information.
    print(path.split('?')[0], 'HTTP', status,
          'code=' + str(data.get('code', '')) if isinstance(data, dict) else '')
    return status, data

get('/auth/v1/settings')
for table in ['empresa', 'sucursales', 'usuarios_empresa', 'usuarios_sucursales', 'invitaciones_personal']:
    get('/rest/v1/' + table + '?select=*&limit=0')
# GET is read-only in PostgREST. Invalid typed arguments additionally prevent
# executing any function body. No onboarding RPC is submitted by POST.
for name, query in [
    ('crear_empresa_con_qr', 'p_datos=invalid-json&p_tipos=invalid-array'),
    ('organizacion_operar', 'p_accion=diagnostico&p_datos=invalid-json'),
    ('configurar_qr', 'p_empresa_id=invalid-uuid&p_tipos=invalid-array'),
    ('consultar_qr', 'p_empresa_id=invalid-uuid&p_sucursal_id=invalid-uuid&p_tipo=producto&p_id=invalid-uuid&p_generar=false'),
]:
    get('/rest/v1/rpc/' + name + '?' + query)
status, spec = get('/rest/v1/', 'application/openapi+json')
if status == 200 and isinstance(spec, dict):
    for name in ['crear_empresa_con_qr', 'organizacion_operar', 'configurar_qr', 'consultar_qr']:
        endpoint = spec.get('paths', {}).get('/rpc/' + name)
        print('OpenAPI', name, 'visible' if endpoint else 'no visible al rol anon (no prueba ausencia)')
        if endpoint:
            params = endpoint.get('post', {}).get('parameters', [])
            for param in params:
                if param.get('in') == 'body':
                    print('Parametros:', ', '.join(sorted(param.get('schema', {}).get('properties', {}))))
