"""Check the conversation SQL on disposable PostgreSQL; never reads .env.

Usage: python3 database/tests/run_form_template_tests.py SQL_PHASE3 [SQL_HOSPITAL]
Requires a local socket in /tmp, port 55443, user stockmind.
The fixture reproduces the supplied membership helpers and existing JSONB columns.
"""
import json
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55443', '-U', 'stockmind',
        '-v', 'ON_ERROR_STOP=1']
DB = 'form_test_' + uuid.uuid4().hex
SCRIPT = Path(sys.argv[1]).resolve()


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


def install(path):
    result = subprocess.run(BASE + ['-d', DB, '-f', str(path)],
                            text=True, capture_output=True, cwd=ROOT)
    assert result.returncode == 0, result.stderr


sql('create database ' + DB + " with encoding 'UTF8' template template0", 'postgres')
try:
    install('database/tests/organization_fixture.sql')
    sql("""
    alter table sucursales add column tipo_sede text default 'clinica';
    alter table sucursales add column plantillas_consulta jsonb not null default '{}';
    alter table usuarios_sucursales add column especialidades uuid[] default '{}';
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
    -- Patient assignments/RLS are outside this change: fixture authorizes the patient's company.
    create function public.sm_paciente(e uuid,s uuid,p uuid) returns boolean language sql stable security definer set search_path='' as $$
     select exists(select 1 from public.pacientes where id=p and empresa_id=e)
    $$;
    grant usage on schema public to authenticated;
    grant select,insert,update on sucursales,consultas,citas to authenticated;
    alter table consultas enable row level security;
    create policy test_consultas on consultas to authenticated
      using(medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico']))
      with check(medico_usuario_id=auth.uid() and public.sm_rol_sede(empresa_id,sucursal_id,array['medico']));
    """)
    tables = sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    install(SCRIPT)
    install(SCRIPT)
    assert tables == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    admin, doctor, outsider, secretary = [str(uuid.uuid4()) for _ in range(4)]
    for user in [admin, doctor, outsider, secretary]:
        sql(f"insert into auth.users values({q(user)},{q(user+'@local.test')},now())")
    company = sql("insert into empresa(nombre,tipo) values('Hospital','hospital') returning id")
    foreign = sql("insert into empresa(nombre,tipo) values('Ajena','hospital') returning id")
    for user, role in [(admin, 'administrador'), (doctor, 'miembro'), (secretary, 'miembro')]:
        sql(f'insert into usuarios_empresa values({q(company)},{q(user)},{q(role)},true)')
    sql(f"insert into usuarios_empresa values({q(foreign)},{q(outsider)},'administrador',true)")
    branch = sql(f"insert into sucursales(empresa_id,codigo,nombre) values({q(company)},'CENTRAL','Central') returning id")
    other = sql(f"insert into sucursales(empresa_id,codigo,nombre) values({q(foreign)},'OTRA','Otra') returning id")
    specialty = sql("insert into especialidades(nombre) values('Pediatría') returning id")
    for user, role in [(doctor, 'medico'), (secretary, 'secretaria')]:
        sql(f"insert into usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,especialidades) "
            f"values({q(company)},{q(branch)},{q(user)},{q(role)},array[{q(specialty)}::uuid])")
    patient = sql(f"insert into pacientes(empresa_id,nombre) values({q(company)},'Paciente') returning id")
    base = '10000000-0000-4000-8000-000000000004'
    cat = json.loads(call(admin, 'catalogo_preparacion', company, branch))
    assert len(cat['plantillas']) == 6 and cat['formularios_editables']
    assert sum(t.get('provisional', False) for t in cat['plantillas']) == 3
    for user in [doctor, secretary, outsider]:
        call(user, 'catalogo_preparacion', company, branch, fail=True)
    call(admin, 'configurar_especialidad_sede', company, branch, specialty, base)
    t1 = json.loads(call(doctor, 'plantilla_clinica', company, branch, specialty))
    assert t1['id'] == base and t1['version'] == 1
    for user in [admin, secretary, outsider]:
        call(user, 'plantilla_clinica', company, branch, specialty, fail=True)
    payload = {'empresa_id': company, 'sucursal_id': branch, 'paciente_id': patient,
               'medico_usuario_id': doctor, 'especialidad_id': specialty,
               'plantilla_id': base, 'plantilla_version': 1, 'datos_adicionales': {'alimentacion': 'Original'}}
    historical = json.loads(call(doctor, 'registrar_consulta', payload, None))
    fields = {'fields': [{'key': 'consent', 'label': 'Confirmado', 'type': 'boolean', 'required': True},
                         {'key': 'score', 'label': 'Puntaje', 'type': 'number'},
                         {'key': 'date', 'label': 'Fecha', 'type': 'date'},
                         {'key': 'option', 'label': 'Opción', 'type': 'select', 'options': ['A', 'B']}]}
    for user in [doctor, secretary, outsider]:
        call(user, 'publicar_formulario', company, branch, specialty, base, base, fields, fail=True)
    call(admin, 'publicar_formulario', company, other, specialty, base, None, fields, fail=True)
    call(admin, 'publicar_formulario', company, branch, specialty, str(uuid.uuid4()), base, fields, fail=True)
    for invalid in [None, {}, {'fields': {}}, {'fields': fields['fields'] * 2},
                    {'fields': [{'key': 'x', 'label': 'X', 'type': 'select', 'options': ['A', 'A']}]},
                    {'fields': [{'key': 'x', 'label': 'X', 'type': 'html'}]},
                    {'fields': [{'key': 'x', 'label': 'X', 'type': 'text', 'required': 'true'}]}]:
        call(admin, 'publicar_formulario', company, branch, specialty, base, base, invalid, fail=True)
    t2 = json.loads(call(admin, 'publicar_formulario', company, branch, specialty, base, base, fields))
    assert t2['version'] == 2 and t2['id'] != base and t2['publicado_por'] == admin
    call(admin, 'publicar_formulario', company, branch, specialty, base, base, fields, fail=True)
    call(doctor, 'registrar_consulta', payload, None, fail=True)
    current = {**payload, 'plantilla_id': t2['id'], 'plantilla_version': 2}
    call(doctor, 'registrar_consulta', current, None, fail=True)
    for wrong in [{'consent': 'false'}, {'consent': False, 'score': 'NaN'},
                  {'consent': False, 'date': '2026-02-30'}, {'consent': False, 'option': 'C'}]:
        call(doctor, 'registrar_consulta', {**current, 'datos_adicionales': wrong}, None, fail=True)
    new = json.loads(call(doctor, 'registrar_consulta', {**current, 'datos_adicionales': {'consent': False}}, None))
    assert new['plantilla_snapshot'] == fields
    # An incompatible appointment rolls the insert back.
    before = sql('select count(*) from consultas')
    call(doctor, 'registrar_consulta', {**current, 'datos_adicionales': {'consent': True}}, str(uuid.uuid4()), fail=True)
    assert sql('select count(*) from consultas') == before
    t3 = json.loads(call(admin, 'publicar_formulario', company, branch, specialty, t2['id'], t2['id'], {'fields': []}))
    assert t3['version'] == 3
    assert json.loads(call(doctor, 'plantilla_clinica', company, branch, specialty))['id'] == t3['id']
    # Editing historical data validates its old snapshot, not the current one.
    sql(auth(doctor) + f"update consultas set datos_adicionales='{{\"alimentacion\":\"Revisada\"}}' where id={q(historical['id'])}")
    old = json.loads(sql(f"select row_to_json(c) from consultas c where id={q(historical['id'])}"))
    assert old['plantilla_id'] == base and old['plantilla_snapshot'] == t1['definicion']
    sql(auth(doctor) + f"update consultas set plantilla_snapshot='{{}}' where id={q(historical['id'])}", fail=True)
    sql(auth(doctor) + f"update consultas set datos_adicionales='{{}}' where id={q(new['id'])}", fail=True)
    sql(auth(admin) + f"update sucursales set formularios_versiones='{{}}' where id={q(branch)}", fail=True)
    sql(auth(admin) + f"update sucursales set plantillas_consulta='{{}}' where id={q(branch)}", fail=True)
    call(outsider, 'configurar_especialidad_sede', foreign, other, specialty, t2['id'], fail=True)
    assert len(json.loads(call(outsider, 'catalogo_preparacion', foreign, other))['plantillas']) == 6
    versions = json.loads(call(admin, 'catalogo_preparacion', company, branch))['plantillas']
    assert {t2['id'], t3['id']} <= {t['id'] for t in versions}
    install(SCRIPT)  # Reinstalling preserves published versions and consultation history.
    assert len(json.loads(call(admin, 'catalogo_preparacion', company, branch))['plantillas']) == len(versions)
    assert sql("select has_function_privilege('anon','public.publicar_formulario(uuid,uuid,uuid,uuid,uuid,jsonb)','execute')") == 'f'
    assert sql("select has_function_privilege('authenticated','public.sm_resolver_formulario(uuid,jsonb)','execute')") == 'f'
    # A publishing transaction holds the clinic lock while an old form is submitted.
    publish_query = ("begin;" + auth(admin) + "select publicar_formulario(" +
                     ','.join(q(v) for v in [company, branch, specialty, t3['id'], t3['id'], json.dumps(fields)]) +
                     ");select pg_sleep(0.5);commit;")
    publisher = subprocess.Popen(BASE + ['-d', DB, '-Atc', publish_query],
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, cwd=ROOT)
    published = json.loads(publisher.stdout.readline())
    assert published['version'] == 4
    call(doctor, 'registrar_consulta', {**payload, 'plantilla_id': t3['id'], 'plantilla_version': 3}, None, fail=True)
    _, error = publisher.communicate(timeout=10)
    assert publisher.returncode == 0, error
    assert json.loads(call(doctor, 'plantilla_clinica', company, branch, specialty))['id'] == published['id']
    if len(sys.argv) > 2:
        extension = Path(sys.argv[2]).resolve()
        install(extension)
        install(extension)
        assert tables == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
        north = sql(f"insert into sucursales(empresa_id,codigo,nombre) values({q(company)},'NORTE','Norte') returning id")
        gyn = sql("insert into especialidades(nombre) values('Ginecología') returning id")
        gynecologist = str(uuid.uuid4())
        sql(f"insert into auth.users values({q(gynecologist)},'gyn@local.test',now())")
        sql(f"insert into usuarios_empresa values({q(company)},{q(gynecologist)},'miembro',true)")
        for user, location, esp in [(doctor, north, specialty), (gynecologist, branch, gyn)]:
            sql(f"insert into usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,especialidades) "
                f"values({q(company)},{q(location)},{q(user)},'medico',array[{q(esp)}::uuid])")
        pedia_catalog = json.loads(call(doctor, 'catalogo_formularios', company, branch))
        assert [x['id'] for x in pedia_catalog['especialidades']] == [specialty]
        assert all(t['id'] == base or t.get('especialidad_id') == specialty for t in pedia_catalog['plantillas'])
        assert 'formularios_versiones' not in pedia_catalog['sucursal']
        gyn_catalog = json.loads(call(gynecologist, 'catalogo_formularios', company, branch))
        assert [x['id'] for x in gyn_catalog['especialidades']] == [gyn]
        assert [x['codigo'] for x in gyn_catalog['plantillas']] == ['ginecologia']
        assert len(json.loads(call(admin, 'catalogo_formularios', company, branch))['especialidades']) == 2
        call(secretary, 'catalogo_formularios', company, branch, fail=True)
        call(outsider, 'catalogo_formularios', company, branch, fail=True)
        call(gynecologist, 'publicar_formulario', company, branch, specialty, base, published['id'], fields, fail=True)
        call(doctor, 'publicar_formulario', company, branch, gyn, base, None, fields, fail=True)
        call(doctor, 'configurar_especialidad_sede', company, branch, specialty,
             '10000000-0000-4000-8000-000000000002', fail=True)
        fifth = json.loads(call(doctor, 'publicar_formulario', company, north, specialty, base, None, {'fields': []}))
        assert fifth['version'] == 5  # Numbering spans clinics of the same hospital.
        call(gynecologist, 'renombrar_formulario', company, branch, fifth['id'], 'Ajeno', fifth['nombre'], fail=True)
        call(outsider, 'renombrar_formulario', foreign, other, fifth['id'], 'Ajeno', fifth['nombre'], fail=True)
        call(admin, 'renombrar_formulario', company, branch, base, 'Base modificada', 'Pediatría', fail=True)
        for name in ['', ' ' * 3, 'x' * 121]:
            call(doctor, 'renombrar_formulario', company, north, fifth['id'], name, fifth['nombre'], fail=True)
        renamed = json.loads(call(doctor, 'renombrar_formulario', company, north, fifth['id'], 'Pediatría hospital', fifth['nombre']))
        assert renamed['version'] == fifth['version'] and renamed['definicion'] == fifth['definicion']
        call(doctor, 'renombrar_formulario', company, north, fifth['id'], 'Sobrescribir', fifth['nombre'], fail=True)
        assert any(t['id'] == fifth['id'] and t['nombre'] == 'Pediatría hospital' for t in
                   json.loads(call(doctor, 'catalogo_formularios', company, branch))['plantillas'])
        call(doctor, 'activar_formulario', company, branch, specialty, fifth['id'], base, fail=True)
        call(doctor, 'activar_formulario', company, branch, specialty, fifth['id'], published['id'])
        renamed_again = json.loads(call(admin, 'renombrar_formulario', company, branch, fifth['id'], 'Hospital · Pediatría', renamed['nombre']))
        for location in [branch, north]:
            assert json.loads(call(doctor, 'plantilla_clinica', company, location, specialty))['nombre'] == renamed_again['nombre']
        catalog = json.loads(call(doctor, 'catalogo_formularios', company, branch))
        assert sum(t['id'] == fifth['id'] for t in catalog['plantillas']) == 1
        sixth = json.loads(call(doctor, 'publicar_formulario', company, branch, specialty, fifth['id'], fifth['id'], fields))
        assert sixth['version'] == 6 and sixth['nombre'] == renamed_again['nombre']
        assert json.loads(call(doctor, 'plantilla_clinica', company, north, specialty))['id'] == fifth['id']
        assert json.loads(sql(f"select plantilla_snapshot from consultas where id={q(historical['id'])}")) == historical['plantilla_snapshot']
        sql(f"update sucursales set is_active=false where id={q(north)}")
        assert any(t['id'] == fifth['id'] for t in json.loads(call(doctor, 'catalogo_formularios', company, branch))['plantillas'])
        sql(f"update usuarios_sucursales set especialidades='{{}}' where usuario_id={q(gynecologist)}")
        empty = json.loads(call(gynecologist, 'catalogo_formularios', company, branch))
        assert empty['especialidades'] == [] and empty['plantillas'] == []
        call(gynecologist, 'renombrar_formulario', company, branch, sixth['id'], 'Sin permisos', sixth['nombre'], fail=True)
        assert sql("select has_function_privilege('authenticated','public.sm_versiones_hospital(uuid)','execute')") == 'f'
        install(extension)
        assert json.loads(call(doctor, 'plantilla_clinica', company, branch, specialty))['id'] == sixth['id']
        print('PASS: hospital-wide versions; specialty-filtered doctor catalogs; shared numbering; '
              'authorized rename/activation; immutable global bases; concurrent-name conflicts; '
              'cross-hospital/specialty rejection; suspended clinic history preserved')
    sql(f"update usuarios_empresa set is_active=false where usuario_id={q(admin)}")
    call(admin, 'publicar_formulario', company, branch, specialty, published['id'], published['id'], fields, fail=True)
    print('PASS: six templates; repeatable SQL without new tables; admin-only publishing; '
          'company isolation; stale versions; typed/required answers; immutable historical snapshots; appointment rollback')
finally:
    sql('drop database ' + DB + ' with (force)', 'postgres')
