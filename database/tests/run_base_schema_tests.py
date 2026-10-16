"""Current-schema organization/QR tests; local disposable DB, non-superuser installer."""
import json
from pathlib import Path
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql','-X','-q','-h','/tmp','-p','55440','-v','ON_ERROR_STOP=1']
database = 'stockmind_base_' + uuid.uuid4().hex
installer = database + '_owner'


def sql(query, db=database, role='stockmind', fail=False):
    r = subprocess.run(BASE+['-U',role,'-d',db,'-Atc',query],text=True,capture_output=True,cwd=ROOT)
    assert (r.returncode != 0) if fail else (r.returncode == 0), r.stderr
    return r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ''


def q(value):
    return "'" + str(value).replace("'", "''") + "'"


def auth(user):
    return f"set request.jwt.claim.sub={q(user)};set role authenticated;"


def operate(user, action, data, fail=False):
    return sql(auth(user)+f"select organizacion_operar({q(action)},{q(json.dumps(data))}::jsonb)",fail=fail)


sql(f'create role {installer} login nosuperuser nobypassrls', 'postgres')
sql(f'create database {database} owner {installer}', 'postgres')
try:
    for path in ['database/tests/organization_fixture.sql']:
        result = subprocess.run(BASE+['-U',installer,'-d',database,'-f',path],text=True,capture_output=True,cwd=ROOT)
        assert result.returncode == 0, result.stderr
    # Match the actual schema's audit timestamp default (older fixture lacks it).
    sql('alter table public.audit_logs alter column created_at set default current_timestamp',role=installer)
    for path in ['database/operations/01_base_organization.sql','database/operations/02_base_qr_query.sql']:
        result = subprocess.run(BASE+['-U',installer,'-d',database,'-f',path],text=True,capture_output=True,cwd=ROOT)
        assert result.returncode == 0, result.stderr
    # API clients have no direct grants on the fixture's tenant tables.
    # RPCs must still expose only authorized data and reject all cross-tenant IDs.
    assert sql('select count(*) from empresa where qr_tipos is null')=='2'
    a,b,unconfirmed = [str(uuid.uuid4()) for _ in range(3)]
    for user in [a,b,unconfirmed]:
        sql(f"insert into auth.users values({q(user)},{q(user+'@local.test')},{'null' if user==unconfirmed else 'now()'})")
    payload={'nombre':'Nueva empresa','tipo':'otro','sucursal':'Central','codigo_sucursal':'C'}
    def create(user, data, fail=False):
        return sql(auth(user)+f"select crear_empresa_con_qr({q(json.dumps(data))}::jsonb,array['producto','lote','estanteria'])",fail=fail)
    create(unconfirmed,payload,True)
    create(a,{**payload,'sucursal':''},True)
    assert sql('select count(*) from empresa')=='2'
    created=json.loads(create(a,payload));e,s=created['empresa']['id'],created['sucursal']['id']
    create(a,payload,True)
    other=json.loads(create(b,{**payload,'nombre':'Otra empresa'}));e2,s2=other['empresa']['id'],other['sucursal']['id']
    snapshot=json.loads(operate(a,'consultar',{}))
    assert snapshot['solo_consulta'] and len(snapshot['empresas'])==1
    assert snapshot['membresias'][0]['usuario_id']==a
    assert snapshot['asignaciones'][0]['rol']=='administrador_sucursal'
    operate(a,'seleccionar_sucursal',{'empresa_id':e2,'sucursal_id':s2},True)
    operate(a,'crear_sucursal',{'empresa_id':e2,'codigo':'X','nombre':'Otra'},True)
    branch=json.loads(operate(a,'crear_sucursal',{'empresa_id':e,'codigo':'N','nombre':'Norte'}))['id']
    operate(a,'crear_sucursal',{'empresa_id':e,'codigo':'N','nombre':'Duplicada'},True)
    product,shelf,lot,foreign_shelf=[str(uuid.uuid4()) for _ in range(4)]
    sql(f"insert into inventario(id,sku,nombre,empresa_id) values({q(product)},'P-1','Producto real',{q(e)})")
    sql(f"insert into estanterias(id,codigo,empresa_id,sucursal_id) values({q(shelf)},'E-1',{q(e)},{q(s)}),({q(foreign_shelf)},'E-2',{q(e)},{q(branch)})")
    sql(f"insert into lotes(id,id_producto,id_estanteria,numero_lote,fecha_ingreso,fecha_vencimiento,empresa_id) values({q(lot)},{q(product)},{q(shelf)},'L-1',now(),now()+interval '30 days',{q(e)})")
    before=sql('select count(*) from audit_logs')
    def qr(user,kind,rid,company=e,location=s,generate=False,fail=False):
        return sql(auth(user)+f"select consultar_qr({q(company)},{q(location)},{q(kind)},{q(rid)},{str(generate).lower()})",fail=fail)
    for kind,rid in [('producto',product),('lote',lot),('estanteria',shelf)]:
        record=json.loads(qr(a,kind,rid,generate=True))
        assert record['solo_consulta'] and record['existencias']==[] and record['lotes'][0]['id']==lot
        assert record['registro']['id']==rid
        assert qr(a,kind,rid)==qr(a,kind,rid)
    assert sql('select count(*) from audit_logs')==before
    qr(b,'producto',product,fail=True)
    qr(a,'estanteria',foreign_shelf,fail=True)
    qr(a,'producto',str(uuid.uuid4()),fail=True)
    sql(auth(a)+f"select configurar_qr({q(e)},array['producto'])")
    qr(a,'lote',lot,generate=True,fail=True)
    assert json.loads(qr(a,'lote',lot))['registro']['id']==lot
    sql(auth(b)+f"select configurar_qr({q(e)},array['producto'])",fail=True)
    assert sql('select count(*) from pacientes where empresa_id is null')=='1'
    assert sql("select to_regclass('public.existencias') is null")=='t'
    assert sql("select to_regclass('public.invitaciones_personal') is null")=='t'
    assert sql("select has_function_privilege('anon','public.crear_empresa_con_qr(jsonb,text[])','EXECUTE')")=='f'
    assert sql('select actor_usuario_id::text from audit_logs order by id_audit desc limit 1')==a
    sql(f"update usuarios_empresa set is_active=false where empresa_id={q(e)} and usuario_id={q(a)}")
    qr(a,'producto',product,fail=True)
    print('PASS: instalación sin superusuario ni roles nuevos de ejecución; alta atómica, permisos, duplicados, consulta QR, preferencias, auditoría y datos históricos preservados')
finally:
    sql('drop database '+database+' with (force)','postgres')
    sql('drop role '+installer,'postgres')
