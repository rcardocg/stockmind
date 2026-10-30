"""Local checks for the phase 4 conversation SQL; never reads .env or calls Supabase.

Usage: python3 database/tests/run_referral_tests.py SQL_PHASE4 SQL_PHASE3
Requires temporary PostgreSQL in /tmp, port 55443, user stockmind.
"""
import json
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55443', '-U', 'stockmind', '-v', 'ON_ERROR_STOP=1']
DB = 'referral_test_' + uuid.uuid4().hex


def sql(query, database=DB, fail=False):
    result = subprocess.run(BASE + ['-d', database, '-Atc', query], text=True, capture_output=True, cwd=ROOT)
    assert (result.returncode != 0) if fail else (result.returncode == 0), result.stderr
    return result.stdout.strip().splitlines()[-1] if result.stdout.strip() else ''


def q(value):
    return "'" + str(value).replace("'", "''") + "'"


def auth(user):
    return f'set request.jwt.claim.sub={q(user)};set role authenticated;'


def call(user, name, *args, fail=False):
    params = ','.join('null' if arg is None else q(json.dumps(arg) if isinstance(arg, (dict, list)) else arg) for arg in args)
    return sql(auth(user) + f'select public.{name}({params})', fail=fail)


def install(path):
    result = subprocess.run(BASE + ['-d', DB, '-f', str(Path(path).resolve())], text=True, capture_output=True, cwd=ROOT)
    assert result.returncode == 0, result.stderr


sql('create database ' + DB + " with encoding 'UTF8' template template0", 'postgres')
try:
    install('database/tests/organization_fixture.sql')
    sql("""
    alter table pacientes add column sucursal_id uuid references sucursales;
    alter table pacientes add column medico_usuario_id uuid references auth.users;
    alter table sucursales add column tipo_sede text not null default 'clinica';
    alter table sucursales add column plantillas_consulta jsonb not null default '{}';
    alter table usuarios_sucursales add column especialidades uuid[] not null default '{}';
    alter table consultas add column plantilla_id uuid;
    alter table consultas add column plantilla_version integer;
    alter table consultas add column plantilla_snapshot jsonb;
    create function public.sm_admin(e uuid) returns boolean language sql stable security definer set search_path='' as $$
      select exists(select 1 from public.usuarios_empresa m join public.empresa x on x.id=m.empresa_id
       join auth.users u on u.id=m.usuario_id where m.empresa_id=e and m.usuario_id=auth.uid()
       and m.rol='administrador' and m.is_active and x.is_active and u.email_confirmed_at is not null)
       and not coalesce((auth.jwt()->'app_metadata'->>'must_change_password')::boolean,false)
    $$;
    create function public.sm_rol_sede(e uuid,s uuid,roles text[],u uuid default auth.uid()) returns boolean
    language sql stable security definer set search_path='' as $$
      select not coalesce((auth.jwt()->'app_metadata'->>'must_change_password')::boolean,false)
       and exists(select 1 from auth.users actor where actor.id=auth.uid() and actor.email_confirmed_at is not null)
       and exists(select 1 from public.usuarios_sucursales a join public.usuarios_empresa m
        on m.empresa_id=a.empresa_id and m.usuario_id=a.usuario_id
        join public.sucursales b on b.id=a.sucursal_id and b.empresa_id=a.empresa_id
        join public.empresa x on x.id=m.empresa_id join auth.users persona on persona.id=a.usuario_id
        where a.empresa_id=e and a.sucursal_id=s and a.usuario_id=u and a.rol=any(roles)
         and a.is_active and m.is_active and b.is_active and x.is_active and persona.email_confirmed_at is not null)
    $$;
    create function public.sm_paciente(e uuid,s uuid,p uuid) returns boolean language sql stable security definer set search_path='' as $$
     select exists(select 1 from public.pacientes x where x.id=p and x.empresa_id=e and x.sucursal_id=s and (
       public.sm_admin(e) or public.sm_rol_sede(e,s,array['secretaria','administrador_sucursal']) or
       (x.medico_usuario_id=auth.uid() and public.sm_rol_sede(e,s,array['medico']))))
    $$;
    grant usage on schema public to authenticated;
    grant select,insert,update on consultas,citas to authenticated;
    alter table consultas enable row level security;
    alter table citas enable row level security;
    create policy fixture_consultas on consultas to authenticated using(medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico']))
      with check(medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico']));
    create policy fixture_citas on citas to authenticated using(
      public.sm_rol_sede(empresa_id,sucursal_id,array['secretaria','administrador_sucursal']) or
      (medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico'])))
      with check(public.sm_rol_sede(empresa_id,sucursal_id,array['secretaria','administrador_sucursal']) or
      (medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico'])));
    """)
    install(sys.argv[2])  # Actual phase 3 RPC and snapshot validation, unchanged by phase 4.
    tables = sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    install(sys.argv[1])
    install(sys.argv[1])
    assert tables == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    origin, receiver, outsider, admin, secretary = [str(uuid.uuid4()) for _ in range(5)]
    for user in [origin, receiver, outsider, admin, secretary]:
        sql(f"insert into auth.users values({q(user)},{q(user+'@local.test')},now())")
    hospital = sql("insert into empresa(nombre,tipo) values('Hospital','hospital') returning id")
    foreign = sql("insert into empresa(nombre,tipo) values('Ajena','hospital') returning id")
    for company, user, role in [(hospital, origin, 'miembro'), (hospital, receiver, 'miembro'),
                                (hospital, admin, 'administrador'), (hospital, secretary, 'miembro'),
                                (foreign, outsider, 'miembro'), (foreign, receiver, 'miembro')]:
        sql(f'insert into usuarios_empresa values({q(company)},{q(user)},{q(role)},true)')
    def branch(company, name):
        return sql(f'insert into sucursales(empresa_id,codigo,nombre) values({q(company)},{q(name)},{q(name)}) returning id')
    central, north, another, foreign_branch = branch(hospital, 'CENTRAL'), branch(hospital, 'NORTE'), branch(hospital, 'OTRA'), branch(foreign, 'AJENA')
    gyn = sql("insert into especialidades(nombre) values('Ginecología') returning id")
    peds = sql("insert into especialidades(nombre) values('Pediatría') returning id")
    for company, location, user, role, esp in [(hospital, central, origin, 'medico', gyn),
        (hospital, north, receiver, 'medico', peds), (hospital, another, receiver, 'medico', peds),
        (hospital, north, secretary, 'secretaria', peds), (foreign, foreign_branch, outsider, 'medico', peds),
        (foreign, foreign_branch, receiver, 'medico', peds)]:
        sql(f"insert into usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,especialidades) values("
            f"{q(company)},{q(location)},{q(user)},{q(role)},array[{q(esp)}::uuid])")
    def patient(company, location, user):
        return sql(f"insert into pacientes(empresa_id,sucursal_id,medico_usuario_id,nombre) "
                   f"values({q(company)},{q(location)},{q(user)},'Private patient') returning id")
    px = patient(hospital, central, origin)
    receiver_px = patient(hospital, north, receiver)
    another_px = patient(hospital, another, receiver)
    foreign_px = patient(foreign, foreign_branch, receiver)
    date = sql("select (current_date+10)::text")
    def booking(actor, company, location, user, patient_id, time, state='pendiente', fail=False):
        return sql(auth(actor) + f"insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita,estado,motivo) "
                   f"values({q(company)},{q(location)},{q(user)},{q(patient_id)},{q(peds)},{q(date)},{q(time)},{q(state)},'Private reason') returning id", fail=fail)
    catalog = json.loads(call(origin, 'directorio_referencias', hospital, central))
    assert {x['id'] for x in catalog['clinicas']} == {north, another}
    assert {x['id'] for x in catalog['especialidades']} == {peds}  # Can refer outside the origin's specialty.
    assert {x['id'] for x in catalog['medicos']} == {receiver}
    for actor in [outsider, admin, secretary]:
        call(actor, 'directorio_referencias', hospital, central, fail=True)
    call(origin, 'directorio_referencias', foreign, foreign_branch, fail=True)
    empty = json.loads(call(origin, 'ocupacion_receptor', hospital, central, north, peds, receiver, date))
    assert empty['ocupaciones'] == [] and empty['disponibilidad'] == 'sin_confirmar'
    assert not empty['duracion_registrada'] and not empty['jornada_registrada']
    active = booking(receiver, hospital, north, receiver, receiver_px, '09:00')
    booking(receiver, hospital, another, receiver, another_px, '10:00')
    cancelled = booking(receiver, hospital, north, receiver, receiver_px, '11:00', 'cancelada')
    booking(receiver, hospital, north, receiver, receiver_px, '12:00', 'atendida')
    booking(receiver, foreign, foreign_branch, receiver, foreign_px, '13:00')
    occupied = json.loads(call(origin, 'ocupacion_receptor', hospital, central, north, peds, receiver, date))
    assert [c['hora_cita'] for c in occupied['ocupaciones']] == ['09:00:00', '10:00:00']
    assert all(set(c) == {'hora_cita', 'estado'} for c in occupied['ocupaciones'])
    call(origin, 'ocupacion_receptor', hospital, central, north, gyn, receiver, date, fail=True)
    call(origin, 'ocupacion_receptor', foreign, central, foreign_branch, peds, receiver, date, fail=True)
    booking(receiver, hospital, another, receiver, another_px, '09:00', fail=True)
    booking(secretary, hospital, north, receiver, receiver_px, '09:00', fail=True)
    other_booking = booking(secretary, hospital, north, receiver, receiver_px, '11:00')
    sql(auth(receiver) + f"update citas set hora_cita='10:00' where id={q(active)}", fail=True)
    sql(auth(receiver) + f"update citas set estado='pendiente' where id={q(cancelled)}", fail=True)
    sql(auth(receiver) + f"update citas set estado='triaje' where id={q(active)}")
    r = {'sucursal_id': north, 'especialidad_id': peds, 'medico_usuario_id': receiver,
         'fecha_propuesta': date, 'hora_propuesta': '09:00', 'motivo': 'Coordinar valoración',
         'disponibilidad': 'confirmada', 'reserva_cita': True, 'medico_email': 'forged'}
    payload = {'empresa_id': hospital, 'sucursal_id': central, 'medico_usuario_id': origin,
               'paciente_id': px, 'especialidad_id': gyn, 'resultado': 'derivacion',
               'derivado_a_especialidad_id': peds, 'referencia_destino': r}
    call(origin, 'registrar_consulta', payload, None, fail=True)
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': None}, None, fail=True)
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'sucursal_id': foreign_branch}}, None, fail=True)
    call(origin, 'registrar_consulta', {**payload, 'paciente_id': receiver_px}, None, fail=True)
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': None, 'motivo': ''}}, None, fail=True)
    before = sql('select count(*) from citas')
    consultation = json.loads(call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': '14:00'}}, None))
    saved = consultation['referencia_destino']
    assert saved['disponibilidad'] == 'sin_confirmar' and not saved['reserva_cita']
    assert saved['medico_email'] == receiver+'@local.test' and saved['sucursal_nombre'] == 'NORTE'
    assert saved['especialidad_nombre'] == 'Pediatría' and saved['agenda_consultada_en']
    assert sql('select count(*) from citas') == before
    assert sql(f'select medico_usuario_id from pacientes where id={q(px)}') == origin
    sql(auth(origin) + f"update consultas set referencia_destino='{{}}' where id={q(consultation['id'])}", fail=True)
    sql(auth(origin) + f"update consultas set observaciones='Review' where id={q(consultation['id'])}")
    day_only = json.loads(call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': None}}, None))
    assert day_only['referencia_destino']['hora_propuesta'] is None
    # Two simultaneous reservations in different clinics of the same hospital.
    query = ('begin;' + auth(receiver) +
             f"insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita) values("
             f"{q(hospital)},{q(north)},{q(receiver)},{q(receiver_px)},{q(peds)},{q(date)},'15:00') returning id;select pg_sleep(0.5);commit;")
    writer = subprocess.Popen(BASE + ['-d', DB, '-Atc', query], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, cwd=ROOT)
    assert writer.stdout.readline().strip()
    booking(receiver, hospital, another, receiver, another_px, '15:00', fail=True)
    _, error = writer.communicate(timeout=10)
    assert writer.returncode == 0, error
    query2 = query.replace("'15:00'", "'16:00'")
    writer = subprocess.Popen(BASE + ['-d', DB, '-Atc', query2], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, cwd=ROOT)
    assert writer.stdout.readline().strip()
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': '16:00'}}, None, fail=True)
    _, error = writer.communicate(timeout=10)
    assert writer.returncode == 0, error
    # A new appointment after consultation-time lookup blocks the proposed start.
    booking(receiver, hospital, north, receiver, receiver_px, '14:00')
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': '14:00'}}, None, fail=True)
    sql(f'update usuarios_sucursales set is_active=false where usuario_id={q(receiver)} and empresa_id={q(hospital)}')
    call(origin, 'ocupacion_receptor', hospital, central, north, peds, receiver, date, fail=True)
    call(origin, 'registrar_consulta', {**payload, 'referencia_destino': {**r, 'hora_propuesta': None}}, None, fail=True)
    assert json.loads(call(origin, 'directorio_referencias', hospital, central))['medicos'] == []
    assert json.loads(sql(f'select referencia_destino from consultas where id={q(consultation["id"])}')) == saved
    install(sys.argv[1])
    assert sql("select has_function_privilege('anon','public.directorio_referencias(uuid,uuid)','execute')") == 'f'
    assert sql("select has_function_privilege('authenticated','public.sm_receptor_referencia(uuid,uuid,uuid,uuid,uuid)','execute')") == 'f'
    print('PASS: same-hospital receiver directory; occupation without patient data; unavailable vs empty agenda; '
          'persisted unconfirmed references; no assignment/cita creation; immutable history; '
          'server booking conflicts, reactivation, rescheduling and concurrent cross-clinic rejection; reinstall preserves data')
finally:
    sql('drop database ' + DB + ' with (force)', 'postgres')
