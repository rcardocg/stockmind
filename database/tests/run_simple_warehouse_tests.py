"""Test the conversation's SQL in a disposable LOCAL database; pass its saved path."""
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
SQL_FILE = Path(sys.argv[1]).resolve()
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55441', '-U', 'stockmind', '-v', 'ON_ERROR_STOP=1']
DB = 'warehouse_simple_' + uuid.uuid4().hex


def sql(query, db=DB, fail=False):
    result = subprocess.run(BASE + ['-d', db, '-Atc', query], text=True, capture_output=True, cwd=ROOT)
    assert (result.returncode != 0) if fail else result.returncode == 0, result.stderr
    return result.stdout.strip().splitlines()[-1] if result.stdout.strip() else ''


def file(path):
    result = subprocess.run(BASE + ['-d', DB, '-f', str(path)], text=True, capture_output=True, cwd=ROOT)
    assert result.returncode == 0, result.stderr


def quote(value):
    return "'" + str(value).replace("'", "''") + "'"


def uid():
    return str(uuid.uuid4())


sql('create database ' + DB, 'postgres')
try:
    file(ROOT / 'database/tests/organization_fixture.sql')
    sql('alter table audit_logs alter column created_at set default now()')
    file(ROOT / 'database/operations/01_base_organization.sql')
    # Match the existing movement constraints supplied by the user.
    sql("""alter table movimientos_inventario
      add check ((autorizado_por is null)=(autorizado_en is null)),
      add check ((ejecutado_por is null)=(ejecutado_en is null)),
      add check ((estado='ejecutado')=(ejecutado_por is not null)),
      add check (estado not in ('autorizado','ejecutado') or autorizado_por is not null),
      add check (origen_id<>destino_id),
      add check (estado in ('pendiente','autorizado','ejecutado','rechazado','cancelado')),
      add check (length(trim(motivo))>0)""")
    file(SQL_FILE)
    file(SQL_FILE)  # Safe to execute the setup again.
    user, stranger, empresa, branch = uid(), uid(), uid(), uid()
    sql(f"insert into auth.users values({quote(user)},'warehouse@local.test',now()),({quote(stranger)},'stranger@local.test',now())")
    sql(f"insert into empresa(id,nombre,tipo) values({quote(empresa)},'Almacén','otro')")
    sql(f"insert into sucursales(id,empresa_id,codigo,nombre) values({quote(branch)},{quote(empresa)},'A','Central')")
    sql(f"insert into usuarios_empresa values({quote(empresa)},{quote(user)},'administrador',true)")

    def call(action, data=None, operation=None, actor=user, fail=False, company=empresa, sede=branch):
        operation = operation or uid()
        payload = quote(json.dumps(data or {}))
        result = sql(f"set request.jwt.claim.sub={quote(actor)}; set role authenticated; select warehouse_simple({quote(company)},{quote(sede)},{quote(action)},{payload}::jsonb,{quote(operation)})", fail=fail)
        return None if fail else json.loads(result)

    sql('grant select,insert,update,delete on inventario,estanterias,lotes,movimientos_inventario to authenticated')
    call('consultar', actor=stranger, fail=True)
    location = call('ubicacion', {'codigo': 'A-1'})['id']
    destination = call('ubicacion', {'codigo': 'A-2'})['id']
    call('ubicacion', {'codigo': 'a-1'}, fail=True)
    product_data = {'sku': 'P-1', 'nombre': 'Guantes', 'tipo': 'consumible', 'unidad_base': 'unidad'}
    op = uid()
    product = call('producto', product_data, op)['id']
    assert call('producto', product_data, op)['id'] == product
    call('producto', {**product_data, 'nombre': 'Otra'}, op, fail=True)
    call('producto', product_data, fail=True)
    past = '2026-01-01T10:00:00Z'
    receipt = {'producto_id': product, 'destino_id': location, 'proveedor': 'Proveedor A', 'numero_lote': 'L-1', 'cantidad': 10, 'fecha': past, 'motivo': 'Compra', 'especificaciones': 'Talla M'}
    op = uid()
    income = call('ingreso', receipt, op)
    lot = income['lote_id']
    assert income['estado'] == 'ejecutado'
    assert call('ingreso', receipt, op) == income
    assert sql(f"select cantidad from lotes where id={quote(lot)}") == '10'
    call('salida', {'lote_id': lot, 'cantidad': 11, 'fecha': past, 'motivo': 'Consumo'}, fail=True)
    out = call('salida', {'lote_id': lot, 'cantidad': 2, 'fecha': past, 'motivo': 'Consumo'})
    assert out['estado'] == 'ejecutado'
    transfer = call('traslado', {'lote_id': lot, 'destino_id': destination, 'cantidad': 3, 'fecha': past, 'motivo': 'Reubicar'})
    assert transfer['estado'] == 'ejecutado'
    assert sql(f"select cantidad from lotes where id={quote(lot)}") == '5'
    assert sql(f"select cantidad from lotes where id={quote(transfer['lote_destino_id'])}") == '3'
    assert sql(f"select proveedor||'/'||especificaciones from lotes where id={quote(transfer['lote_destino_id'])}") == 'Proveedor A/Talla M'
    future = call('ingreso', {**receipt, 'numero_lote': 'L-2', 'fecha': '2099-01-01T10:00:00Z'})
    assert future['estado'] == 'pendiente'
    assert sql(f"select cantidad from lotes where id={quote(future['lote_id'])}") == '0'
    call('ejecutar', {'id': future['id']}, fail=True)
    sql(f"update movimientos_inventario set fecha_operacion=now()-interval '1 minute' where id={quote(future['id'])}")
    execution = uid()
    executed = call('ejecutar', {'id': future['id']}, execution)
    assert executed['estado'] == 'ejecutado'
    assert call('ejecutar', {'id': future['id']}, execution) == executed
    call('ejecutar', {'id': future['id']}, fail=True)
    assert sql(f"select cantidad from lotes where id={quote(future['lote_id'])}") == '10'
    assert sql("select cantidad is null from lotes where numero_lote='LEGACY'") == 't'
    # Product metadata cannot reinterpret measured stock.
    call('producto', {**product_data, 'id': product, 'unidad_base': 'caja'}, fail=True)
    med = call('producto', {**product_data, 'sku': 'M-1', 'tipo': 'medicamento'})['id']
    call('ingreso', {**receipt, 'producto_id': med}, fail=True)
    call('ingreso', {**receipt, 'producto_id': med, 'vencimiento': '2025-01-01'}, fail=True)
    call('ingreso', {**receipt, 'producto_id': med, 'vencimiento': '2099-01-01'})
    call('ingreso', {**receipt, 'cantidad': 'NaN'}, fail=True)
    call('ingreso', {**receipt, 'fecha': 'infinity'}, fail=True)
    snapshot = call('consultar')
    assert len(snapshot['productos']) == 2 and len(snapshot['movimientos']) == 5
    assert sql(f"set request.jwt.claim.sub={quote(stranger)};set role authenticated;select count(*) from inventario") == '0'
    sql(f"set request.jwt.claim.sub={quote(user)};set role authenticated;update lotes set cantidad=99")
    assert sql(f"select cantidad from lotes where id={quote(lot)}") == '5'
    sql(f"set request.jwt.claim.sub={quote(user)};set role authenticated;delete from movimientos_inventario")
    assert sql('select count(*) from movimientos_inventario') == '5'
    # Even if an older module grants audit writes, warehouse receipts stay protected.
    sql('grant insert,update,delete on audit_logs to authenticated; grant usage on all sequences in schema public to authenticated')
    sql(f"set request.jwt.claim.sub={quote(user)};set role authenticated;insert into audit_logs(created_at,accion,entidad,warehouse_operacion_id) values(now(),'FAKE','warehouse',{quote(uid())})", fail=True)
    sql(f"set request.jwt.claim.sub={quote(user)};set role authenticated;delete from audit_logs where warehouse_operacion_id is not null", fail=True)
    assert sql("select has_function_privilege('anon','public.warehouse_simple(uuid,uuid,text,jsonb,uuid)','execute')") == 'f'
    cancel = call('ingreso', {**receipt, 'numero_lote': 'CANCEL', 'fecha': '2099-01-01T10:00:00Z'})
    assert call('cancelar', {'id': cancel['id']})['estado'] == 'cancelado'
    call('ejecutar', {'id': cancel['id']}, fail=True)
    assert sql(f"select cantidad from lotes where id={quote(cancel['lote_id'])}") == '0'
    # A company member with a reader/clinical role cannot operate inventory.
    staff = uid()
    sql(f"insert into auth.users values({quote(staff)},'staff@local.test',now())")
    sql(f"insert into usuarios_empresa values({quote(empresa)},{quote(staff)},'miembro',true)")
    sql(f"insert into usuarios_sucursales values({quote(empresa)},{quote(branch)},{quote(staff)},'lector',true)")
    call('consultar', actor=staff, fail=True)
    sql(f"update usuarios_sucursales set rol='inventario' where usuario_id={quote(staff)}")
    call('consultar', actor=staff)
    sql(f"update usuarios_empresa set is_active=false where usuario_id={quote(staff)}")
    call('consultar', actor=staff, fail=True)
    other_company, other_branch, other_shelf = uid(), uid(), uid()
    sql(f"insert into empresa(id,nombre,tipo) values({quote(other_company)},'Ajena','otro')")
    sql(f"insert into sucursales(id,empresa_id,codigo,nombre) values({quote(other_branch)},{quote(other_company)},'F','Ajena')")
    sql(f"insert into estanterias(id,empresa_id,sucursal_id,codigo) values({quote(other_shelf)},{quote(other_company)},{quote(other_branch)},'F-1')")
    call('ingreso', {**receipt, 'destino_id': other_shelf}, fail=True)
    call('traslado', {'lote_id': lot, 'destino_id': other_shelf, 'cantidad': 1, 'fecha': past, 'motivo': 'Cruce'}, fail=True)
    call('consultar', company=other_company, sede=other_branch, fail=True)
    # Two simultaneous withdrawals cannot overspend the same balance.
    def competing(_):
        try:
            call('salida', {'lote_id': lot, 'cantidad': 4, 'fecha': past, 'motivo': 'Concurrente'})
            return True
        except AssertionError as error:
            assert 'cantidad insuficiente' in str(error)
            return False
    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sum(pool.map(competing, range(2))) == 1
    assert sql(f"select cantidad from lotes where id={quote(lot)}") == '1'
    same_id = uid()
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda _: call('salida', {'lote_id': lot, 'cantidad': 1, 'fecha': past, 'motivo': 'Reintento concurrente'}, same_id), range(2)))
    assert results[0] == results[1]
    assert sql(f"select cantidad from lotes where id={quote(lot)}") == '0'
    # An audit error must roll back balances and the movement together.
    rollback_lot = transfer['lote_destino_id']
    before = sql(f"select cantidad from lotes where id={quote(rollback_lot)}")
    sql("create function fail_audit_test() returns trigger language plpgsql as $$ begin raise exception 'test audit failure'; end $$; create trigger fail_audit_test before insert on audit_logs for each row execute function fail_audit_test()")
    failed_id = uid()
    call('salida', {'lote_id': rollback_lot, 'cantidad': 1, 'fecha': past, 'motivo': 'Consumo'}, failed_id, fail=True)
    assert sql(f"select cantidad from lotes where id={quote(rollback_lot)}") == before
    assert sql(f"select count(*) from movimientos_inventario where id={quote(failed_id)}") == '0'
    print('PASS: esquema existente, reejecución, cantidades, ingreso/salida/traslado parcial, fechas, lotes históricos, permisos, reintentos y rollback de auditoría')
finally:
    sql('drop database ' + DB + ' with (force)', 'postgres')
