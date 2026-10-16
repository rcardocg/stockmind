"""Prueba perfiles sobre las tablas existentes, sin conectar con Supabase.

Uso: python3 database/tests/run_profile_tests.py SQL_PERSONAL SQL_PERFILES
Servidor temporal: /tmp:55441, usuario stockmind.
"""
import json
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55441', '-U', 'stockmind', '-v', 'ON_ERROR_STOP=1']
DB = 'profile_test_' + uuid.uuid4().hex


def sql(query, database=DB, fail=False):
    result = subprocess.run(BASE + ['-d', database, '-Atc', query],
                            text=True, capture_output=True, cwd=ROOT)
    assert (result.returncode != 0) if fail else (result.returncode == 0), result.stderr
    return result.stdout.strip().splitlines()[-1] if result.stdout.strip() else ''


def q(value):
    return "'" + str(value).replace("'", "''") + "'"


def auth(user):
    return f'set request.jwt.claim.sub={q(user)};set role authenticated;'


def call(user, name, *args, fail=False):
    params = ','.join('null' if arg is None else q(
        json.dumps(arg) if isinstance(arg, (dict, list)) else arg
    ) for arg in args)
    return sql(auth(user) + f'select public.{name}({params})', fail=fail)


sql('create database ' + DB, 'postgres')
try:
    for path in ['database/tests/organization_fixture.sql',
                 'database/operations/01_base_organization.sql',
                 'database/operations/02_base_qr_query.sql', *sys.argv[1:]]:
        result = subprocess.run(BASE + ['-d', DB, '-f', str(Path(path).resolve())],
                                text=True, capture_output=True, cwd=ROOT)
        assert result.returncode == 0, result.stderr
        if path.endswith('organization_fixture.sql'):
            sql('alter table audit_logs alter column created_at set default current_timestamp')
            sql('alter table pacientes enable row level security;'
                'create policy legacy_open on pacientes to authenticated using(true) with check(true)')
    # Reapplying the profile SQL must preserve policies and not create tables.
    before = sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    result = subprocess.run(BASE + ['-d', DB, '-f', str(Path(sys.argv[2]).resolve())],
                            text=True, capture_output=True, cwd=ROOT)
    assert result.returncode == 0, result.stderr
    assert before == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    admin, doctor, other, secretary, inventory, fresh = [str(uuid.uuid4()) for _ in range(6)]
    for user in [admin, doctor, other, secretary, inventory, fresh]:
        sql(f'insert into auth.users values({q(user)},{q(user + "@local.test")},now())')
    e = sql("insert into empresa(nombre,tipo) values('Hospital','hospital') returning id")
    foreign = sql("insert into empresa(nombre,tipo) values('Ajena','hospital') returning id")
    sql(f"insert into usuarios_empresa values({q(e)},{q(admin)},'administrador',true)")
    def branch(code):
        return json.loads(call(admin, 'preparar_sede', e, None,
                               {'codigo': code, 'nombre': code, 'tipo_sede': 'clinica'}))['id']
    central, north = branch('CENTRAL'), branch('NORTE')
    specialty = sql("insert into especialidades(nombre) values('General') returning id")
    for location in [central, north]:
        call(admin, 'configurar_especialidad_sede', e, location, specialty,
             '10000000-0000-4000-8000-000000000001')
    for user, role, locations in [(doctor, 'medico', [central, north]),
                                  (other, 'medico', [central]),
                                  (secretary, 'secretaria', [central]),
                                  (inventory, 'inventario', [central])]:
        call(admin, 'asignar_personal_directo', e, user, 'miembro', [
            {'sucursal_id': location, 'rol': role,
             'especialidades': [specialty] if role == 'medico' else []}
            for location in locations])
    profile = json.loads(call(doctor, 'perfil_usuario'))
    assert len(profile['sucursales']) == 2 and profile['clinica_disponible']
    assert {x['rol'] for x in profile['asignaciones']} == {'medico'}
    assert json.loads(call(fresh, 'perfil_usuario'))['membresias'] == []
    patients = []
    for user, location in [(doctor, central), (doctor, north), (other, central)]:
        patients.append(json.loads(call(user, 'registrar_paciente', {
            'empresa_id': e, 'sucursal_id': location, 'medico_usuario_id': user,
            'paciente': {'nombre': 'Paciente', 'numero_expediente': str(uuid.uuid4())},
        }))['id'])
    assert sql(auth(doctor) + 'select count(*) from pacientes') == '2'
    assert sql(auth(other) + 'select count(*) from pacientes') == '1'
    assert sql(auth(inventory) + 'select count(*) from pacientes') == '0'
    assert sql(auth(admin) + 'select count(*) from pacientes') == '3'  # Administrative role in both clinics.
    call(doctor, 'registrar_paciente', {'empresa_id': foreign, 'sucursal_id': central,
         'medico_usuario_id': doctor, 'paciente': {}}, fail=True)
    call(doctor, 'registrar_paciente', {'empresa_id': e, 'sucursal_id': central,
         'medico_usuario_id': other, 'paciente': {}}, fail=True)
    appointment = sql(auth(secretary) +
        f"insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita) "
        f"values({q(e)},{q(central)},{q(doctor)},{q(patients[0])},{q(specialty)},current_date,'10:00') returning id")
    assert sql(auth(secretary) + 'select count(*) from citas') == '1'
    assert sql(auth(other) + 'select count(*) from citas') == '0'
    payload = {'empresa_id': e, 'sucursal_id': central, 'medico_usuario_id': doctor,
               'paciente_id': patients[0], 'especialidad_id': specialty, 'tipo_consulta': 'cita',
               'fecha_consulta': '2026-10-16T10:00:00Z', 'datos_adicionales': {}}
    consultation = json.loads(call(doctor, 'registrar_consulta', payload, appointment))
    assert sql(auth(secretary) + f'select estado from citas where id={q(appointment)}') == 'atendida'
    assert consultation['plantilla_snapshot'] == {'fields': []}
    call(other, 'registrar_consulta', {**payload, 'medico_usuario_id': other}, None, fail=True)
    call(doctor, 'registrar_consulta', {**payload, 'sucursal_id': north}, None, fail=True)
    sql(auth(doctor) + f"update pacientes set sucursal_id={q(north)} where id={q(patients[0])}", fail=True)
    sql(auth(doctor) + f"update consultas set plantilla_snapshot='{{}}' where id={q(consultation['id'])}", fail=True)
    sql(auth(doctor) + f"update pacientes set nombre='Actualizado' where id={q(patients[0])}")
    assert sql(auth(secretary) + 'select count(*) from consultas') == '0'
    assert sql(auth(other) + 'select count(*) from consultas') == '0'
    assert len(json.loads(call(secretary, 'agenda_clinica', e, central))['pacientes']) == 2
    call(doctor, 'agenda_clinica', e, central, fail=True)
    sql(auth(doctor) + "update usuarios_empresa set rol='administrador'", fail=True)
    sql(f"update usuarios_empresa set is_active=false where usuario_id={q(doctor)}")
    assert json.loads(call(doctor, 'perfil_usuario'))['empresas'] == []
    assert sql(auth(doctor) + 'select count(*) from pacientes') == '0'
    assert sql(auth(fresh) + "set request.jwt.claims='{" + '"app_metadata":{"must_change_password":true}' + "}';select perfil_usuario()", fail=True) == ''
    print('PASS: perfiles, sucursales, pacientes por médico, consultas, secretaría, '
          'membresías suspendidas, contraseña temporal e identidad clínica inmutable')
finally:
    sql('drop database ' + DB + ' with (force)', 'postgres')
