"""Run the migration and integration/concurrency tests in an isolated local database.
Requires the temporary PostgreSQL socket /tmp, port 55439. Never uses .env/cloud.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-h', '/tmp', '-p', '55439', '-U', 'stockmind', '-v', 'ON_ERROR_STOP=1']
DB = 'stockmind_test_' + uuid.uuid4().hex


def sql(query, database=DB, check=True):
    return subprocess.run(BASE + ['-d', database, '-Atc', query], text=True, capture_output=True, check=check)


def file(path):
    result = subprocess.run(BASE + ['-d', DB, '-f', str(ROOT / path)], text=True, capture_output=True)
    if result.returncode:
        raise AssertionError(result.stdout + result.stderr)


AUTH = "SET request.jwt.claim.sub='11111111-1111-4111-8111-111111111111'; SET request.jwt.claims='{\"app_metadata\":{\"role\":\"WAREHOUSE\"}}';"
PRODUCT = '00000000-0000-0000-0000-000000000030'
ORIGIN = '00000000-0000-0000-0000-000000000100'


def add_one():
    result = sql(AUTH + """select inventario_operar(gen_random_uuid(),'guardar_recepcion',
    jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Prueba aislada','lineas',
    jsonb_build_array(jsonb_build_object('producto_id','%s','cantidad',1,'unidad','unidad','factor',1,'costo_unitario',4,'ubicacion_id','%s'))))->>'id'""" % (PRODUCT, ORIGIN))
    receipt = result.stdout.strip().splitlines()[-1]
    sql(AUTH + f"select inventario_operar(gen_random_uuid(),'validar_recepcion','{{\"id\":\"{receipt}\"}}')")


def outgoing(key):
    return AUTH + f"""select inventario_operar('{key}','salida','{{"producto_id":"{PRODUCT}","origen_id":"{ORIGIN}","cantidad":1,"tipo":"consumo"}}')"""


try:
    sql(f'CREATE DATABASE {DB}', 'postgres')
    file('database/tests/schema_fixture.sql')
    file('database/migrations/20261011_inventory_flow.sql')
    result = subprocess.run(BASE + ['-d', DB, '-f', str(ROOT / 'database/tests/inventory_flow.sql'), '-f', str(ROOT / 'database/tests/extended_flow.sql')], text=True, capture_output=True)
    if result.returncode: raise AssertionError(result.stdout + result.stderr)
    add_one()
    before = int(sql('select count(*) from movimientos_inventario').stdout)
    # Both transactions race for the only unit; the database must serialize validation.
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda key: sql('BEGIN;' + outgoing(key) + '; SELECT pg_sleep(0.2); COMMIT;', check=False), [str(uuid.uuid4()), str(uuid.uuid4())]))
    assert sorted(r.returncode for r in results) == [0, 1], [r.stderr for r in results]
    assert int(sql('select count(*) from movimientos_inventario').stdout) == before + 1
    assert sql('select min(cantidad)>=0 from existencias').stdout.strip() == 't'
    add_one()
    before = int(sql('select count(*) from movimientos_inventario').stdout)
    key = str(uuid.uuid4())
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda _: sql('BEGIN;' + outgoing(key) + '; SELECT pg_sleep(0.2); COMMIT;', check=False), range(2)))
    assert all(r.returncode == 0 for r in results), [r.stderr for r in results]
    assert int(sql('select count(*) from movimientos_inventario').stdout) == before + 1
    mismatch = sql(outgoing(key).replace('"cantidad":1', '"cantidad":2'), check=False)
    assert mismatch.returncode != 0, 'Same key with changed payload must be rejected'
    client_read = sql(AUTH + 'SET ROLE authenticated; SELECT count(*) FROM stock_inventario')
    assert int(client_read.stdout.strip().splitlines()[-1]) > 0
    client_rpc = sql(AUTH + f"""SET ROLE authenticated; SELECT inventario_operar(gen_random_uuid(),'confirmar_pedido','{{"producto_id":"{PRODUCT}","proveedor":"Proveedor","cantidad":1}}')""")
    assert client_rpc.returncode == 0
    # Real client role cannot bypass RPC or mutate stock/history directly.
    denied = sql(AUTH + "SET ROLE authenticated; UPDATE existencias SET cantidad=1000", check=False)
    assert denied.returncode != 0
    denied = sql(AUTH + "SET ROLE authenticated; SELECT inventario_mover(gen_random_uuid(),1,null,null,'venta')", check=False)
    assert denied.returncode != 0
    denied = sql("SET request.jwt.claim.sub='11111111-1111-4111-8111-111111111111'; SET request.jwt.claims='{\"user_metadata\":{\"role\":\"ADMIN\"}}';" + outgoing(str(uuid.uuid4())).split(';')[-1], check=False)
    assert denied.returncode != 0, 'Editable user metadata must never grant inventory access'
    print('PASS: migration, legacy preservation, inventory scenarios, concurrent exits, concurrent retries, RPC access controls')
finally:
    sql(f'DROP DATABASE IF EXISTS {DB}', 'postgres', check=False)
