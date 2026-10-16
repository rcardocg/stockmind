"""Prueba local del SQL pegado en la conversación; nunca conecta con Supabase.

Uso: python3 database/tests/run_staff_registration_tests.py /tmp/stockmind-personal.sql
Requiere PostgreSQL local en /tmp:55441, usuario stockmind.
"""
import json
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55441', '-U', 'stockmind',
        '-v', 'ON_ERROR_STOP=1']
DB = 'staff_test_' + uuid.uuid4().hex
script = Path(sys.argv[1]).resolve()


def sql(query, database=DB, fail=False):
    result = subprocess.run(BASE + ['-d', database, '-Atc', query],
                            text=True, capture_output=True, cwd=ROOT)
    assert (result.returncode != 0) if fail else (result.returncode == 0), result.stderr
    return result.stdout.strip().splitlines()[-1] if result.stdout.strip() else ''


def quote(value):
    return "'" + str(value).replace("'", "''") + "'"


def call(actor, function, *args, fail=False):
    params = ','.join('null' if arg is None else quote(
        json.dumps(arg) if isinstance(arg, (dict, list)) else arg
    ) for arg in args)
    return sql(f"set request.jwt.claim.sub={quote(actor)};set role authenticated;"
               f"select public.{function}({params})", fail=fail)


sql('create database ' + DB, database='postgres')
try:
    fixture = subprocess.run(BASE + ['-d', DB, '-f', 'database/tests/organization_fixture.sql'],
                             text=True, capture_output=True, cwd=ROOT)
    assert fixture.returncode == 0, fixture.stderr
    sql('alter table audit_logs alter column created_at set default current_timestamp')
    # Verify against the actual schema's non-composite sucursales primary key.
    sql('alter table sucursales drop constraint sucursales_empresa_id_id_key cascade')
    sql('alter table usuarios_sucursales add foreign key(sucursal_id) references sucursales(id)')
    before_tables = sql("select string_agg(tablename,',' order by tablename) "
                        "from pg_tables where schemaname='public'")
    for _ in range(2):
        installed = subprocess.run(BASE + ['-d', DB, '-f', str(script)],
                                   text=True, capture_output=True, cwd=ROOT)
        assert installed.returncode == 0, installed.stderr
    assert sql("select string_agg(tablename,',' order by tablename) "
               "from pg_tables where schemaname='public'") == before_tables
    admin, doctor, stranger, reader = [str(uuid.uuid4()) for _ in range(4)]
    for user in [admin, doctor, stranger, reader]:
        sql(f"insert into auth.users values({quote(user)},{quote(user + '@local.test')},now())")
    company = sql("insert into empresa(nombre,tipo) values('Hospital test','hospital') returning id")
    foreign = sql("insert into empresa(nombre,tipo) values('Ajena','hospital') returning id")
    sql(f"insert into usuarios_empresa values({quote(company)},{quote(admin)},'administrador',true)")
    data = {'codigo': 'CENTRAL', 'nombre': 'Central', 'tipo_sede': 'clinica'}
    call(stranger, 'preparar_sede', company, None, data, fail=True)
    branch = json.loads(call(admin, 'preparar_sede', company, None, data))['id']
    call(admin, 'preparar_sede', company, None, data, fail=True)
    catalog = json.loads(call(admin, 'catalogo_preparacion', company, branch))
    assert len(catalog['plantillas']) == 3 and catalog['sucursal']['preparada']
    call(stranger, 'catalogo_preparacion', company, branch, fail=True)
    call(admin, 'catalogo_preparacion', foreign, branch, fail=True)
    specialty = sql("insert into especialidades(nombre) values('General') returning id")
    template = catalog['plantillas'][0]['id']
    call(admin, 'configurar_especialidad_sede', company, branch, specialty, template)
    call(admin, 'configurar_especialidad_sede', company, branch, specialty,
         str(uuid.uuid4()), fail=True)
    assignments = [{'sucursal_id': branch, 'rol': 'medico', 'especialidades': [specialty]}]
    call(stranger, 'asignar_personal_directo', company, doctor, 'miembro', assignments, fail=True)
    call(admin, 'asignar_personal_directo', foreign, doctor, 'miembro', assignments, fail=True)
    invalid = [{**assignments[0], 'especialidades': [str(uuid.uuid4())]}]
    call(admin, 'asignar_personal_directo', company, doctor, 'miembro', invalid, fail=True)
    assert sql(f"select count(*) from usuarios_empresa where usuario_id={quote(doctor)}") == '0'
    call(admin, 'asignar_personal_directo', company, doctor, 'miembro', assignments)
    assert sql(f"select especialidades[1] from usuarios_sucursales "
               f"where usuario_id={quote(doctor)}") == specialty
    call(doctor, 'asignar_personal_directo', company, reader, 'administrador', assignments, fail=True)
    sql(f"update usuarios_empresa set is_active=false where usuario_id={quote(admin)}")
    call(admin, 'catalogo_preparacion', company, branch, fail=True)
    assert sql("select has_function_privilege('anon','public.preparar_sede(uuid,uuid,jsonb)','execute')") == 'f'
    assert sql('select count(*) from pacientes where empresa_id is null') == '1'
    print('PASS: SQL repetible sin tablas nuevas; alta, configuración, personal, '
          'rechazo de cruces de empresa y rollback de asignaciones inválidas')
finally:
    sql('drop database ' + DB + ' with (force)', database='postgres')
