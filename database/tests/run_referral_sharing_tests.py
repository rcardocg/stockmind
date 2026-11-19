"""Phase 5 conversation SQL tests against a disposable LOCAL database only.

Usage: python3 database/tests/run_referral_sharing_tests.py SQL_PHASE5
Socket /tmp:55445, user stockmind. Uses the supplied functions, triggers and
restrictive policies; only the specialty catalog/resolver is a local fixture.
Never reads .env, never calls Supabase, and creates no production tables.
"""
import json
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p', '55445', '-U', 'stockmind', '-v', 'ON_ERROR_STOP=1']
DB = 'transfer_' + uuid.uuid4().hex

def sql(query, database=DB, fail=False):
    r = subprocess.run(BASE + ['-d', database, '-Atc', query], text=True, capture_output=True, cwd=ROOT)
    assert (r.returncode != 0) if fail else (r.returncode == 0), r.stderr
    return r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ''

def q(v):
    return "'" + str(v).replace("'", "''") + "'"

def auth(user):
    return f'set request.jwt.claim.sub={q(user)};set role authenticated;'

def call(user, function, *args, fail=False):
    params = ','.join('null' if v is None else q(json.dumps(v) if isinstance(v, (dict, list, bool)) else v) for v in args)
    return sql(auth(user) + f'select public.{function}({params})', fail=fail)

def install(path, fail=False):
    r = subprocess.run(BASE + ['-d', DB, '-f', str(Path(path).resolve())], text=True, capture_output=True, cwd=ROOT)
    assert (r.returncode != 0) if fail else (r.returncode == 0), r.stderr

sql('create database ' + DB + " with encoding 'UTF8' template template0", 'postgres')
try:
    install('database/tests/organization_fixture.sql')
    sql("""
    alter table pacientes add column sucursal_id uuid references sucursales;
    alter table pacientes add column medico_usuario_id uuid references auth.users;
    alter table usuarios_sucursales add column especialidades uuid[] not null default '{}';
    alter table sucursales add column plantillas_consulta jsonb not null default '{}';
    alter table sucursales add column formularios_versiones jsonb not null default '{}';
    alter table consultas add column plantilla_id uuid;
    alter table consultas add column plantilla_version integer;
    alter table consultas add column plantilla_snapshot jsonb;
    alter table consultas add column referencia_destino jsonb;
    create function public.sm_admin(e uuid) returns boolean language sql stable security definer set search_path='' as $$
      select exists(select 1 from public.usuarios_empresa m join public.empresa x on x.id=m.empresa_id
       where m.empresa_id=e and m.usuario_id=auth.uid() and m.rol='administrador' and m.is_active and x.is_active)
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
        public.sm_admin(e) or public.sm_rol_sede(e,s,array['secretaria','administrador_sucursal'])
        or (x.medico_usuario_id=auth.uid() and public.sm_rol_sede(e,s,array['medico']))))
    $$;
    create function public.sm_identidad_clinica() returns trigger language plpgsql set search_path='' as $$
    declare campo text; begin
      foreach campo in array array['id','empresa_id','sucursal_id','medico_usuario_id','paciente_id'] loop
        if to_jsonb(new)->campo is distinct from to_jsonb(old)->campo then
          raise exception 'No se puede cambiar la asignación del registro clínico'; end if;
      end loop;
      if tg_table_name='consultas' then
        if new.plantilla_id is distinct from old.plantilla_id or new.plantilla_version is distinct from old.plantilla_version or new.plantilla_snapshot is distinct from old.plantilla_snapshot then
          raise exception 'La plantilla histórica no puede modificarse'; end if;
      end if;
      return new;
    end $$;
    create trigger sm_identidad_clinica before update on pacientes for each row execute function sm_identidad_clinica();
    create trigger sm_identidad_clinica before update on consultas for each row execute function sm_identidad_clinica();
    create trigger sm_identidad_clinica before update on citas for each row execute function sm_identidad_clinica();
    -- Resolver fixture: publication and template catalog behavior is outside phase 5.
    create function public.sm_resolver_formulario(i uuid,v jsonb) returns jsonb language sql as $$ select v->i::text $$;
    create function public.sm_validar_formulario_consulta() returns trigger
    language plpgsql security definer set search_path='' as $$
    declare s public.sucursales; t jsonb; campo jsonb; v jsonb; texto text;
    begin
      if tg_op='UPDATE' then
        if new.plantilla_id is distinct from old.plantilla_id or new.plantilla_version is distinct from old.plantilla_version
          or new.plantilla_snapshot is distinct from old.plantilla_snapshot or new.especialidad_id is distinct from old.especialidad_id then
          raise exception 'La plantilla y especialidad históricas no pueden modificarse'; end if;
      else
        if new.medico_usuario_id is distinct from auth.uid() or not public.sm_rol_sede(new.empresa_id,new.sucursal_id,array['medico'])
          or not exists(select 1 from public.usuarios_sucursales where empresa_id=new.empresa_id and sucursal_id=new.sucursal_id and usuario_id=auth.uid() and is_active and new.especialidad_id=any(especialidades)) then
          raise exception 'Especialidad no autorizada'; end if;
        select * into s from public.sucursales where id=new.sucursal_id and empresa_id=new.empresa_id and is_active for share;
        if s.id is null then raise exception 'Clínica no disponible'; end if;
        t:=public.sm_resolver_formulario((s.plantillas_consulta->>new.especialidad_id::text)::uuid,s.formularios_versiones);
        if new.plantilla_id is distinct from (t->>'id')::uuid or new.plantilla_version is distinct from (t->>'version')::integer then
          raise exception 'La plantilla cambió; recargue el formulario antes de guardar'; end if;
        new.plantilla_snapshot:=t->'definicion';
      end if;
      if new.plantilla_snapshot is null then return new; end if;
      if new.datos_adicionales is not null and jsonb_typeof(new.datos_adicionales)<>'object' then raise exception 'Respuestas inválidas'; end if;
      for campo in select value from jsonb_array_elements(coalesce(new.plantilla_snapshot->'fields','[]')) loop
        v:=new.datos_adicionales->(campo->>'key'); texto:=v#>>'{}';
        if tg_op='UPDATE' and v is not distinct from old.datos_adicionales->(campo->>'key') then continue; end if;
        if texto is null or btrim(texto)='' then
          if coalesce((campo->>'required')::boolean,false) then raise exception 'Complete el campo requerido: %',campo->>'label'; end if; continue;
        end if;
        if (campo->>'type'='boolean' and jsonb_typeof(v)<>'boolean')
          or (campo->>'type' in ('text','multiline','date','select') and jsonb_typeof(v)<>'string')
          or (campo->>'type'='select' and not(campo->'options' @> jsonb_build_array(texto)))
          or (campo->>'type'='number' and (jsonb_typeof(v) not in ('number','string') or texto !~ '^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$')) then
          raise exception 'Respuesta inválida: %',campo->>'label'; end if;
        if campo->>'type'='date' then
          if texto !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then raise exception 'Fecha inválida: %',campo->>'label'; end if; perform texto::date;
        end if;
      end loop;
      return new;
    end $$;
    create trigger sm_validar_formulario_consulta before insert or update on consultas for each row execute function sm_validar_formulario_consulta();
    create function public.sm_receptor_referencia(e uuid,origen uuid,destino uuid,esp uuid,med uuid) returns boolean
    language sql stable security definer set search_path='' as $$
      select public.sm_rol_sede(e,origen,array['medico']) and public.sm_rol_sede(e,destino,array['medico'],med)
       and exists(select 1 from public.usuarios_sucursales where empresa_id=e and sucursal_id=destino and usuario_id=med and esp=any(especialidades))
    $$;
    create function public.ocupacion_receptor(p_empresa_id uuid,p_sucursal_origen_id uuid,p_sucursal_destino_id uuid,p_especialidad_id uuid,p_medico_id uuid,p_fecha date)
    returns jsonb language plpgsql stable security definer set search_path='' as $$ begin
      if p_fecha is null or not public.sm_receptor_referencia(p_empresa_id,p_sucursal_origen_id,p_sucursal_destino_id,p_especialidad_id,p_medico_id) then
        raise exception 'Receptor o fecha no autorizados'; end if;
      return jsonb_build_object('fecha',p_fecha,'disponibilidad','sin_confirmar','jornada_registrada',false,'duracion_registrada',false,'alcance','hospital','consultada_en',clock_timestamp(),
        'ocupaciones',(select coalesce(jsonb_agg(jsonb_build_object('hora_cita',hora_cita,'estado',coalesce(estado,'pendiente')) order by hora_cita),'[]') from public.citas
          where empresa_id=p_empresa_id and medico_usuario_id=p_medico_id and fecha_cita=p_fecha and coalesce(estado,'pendiente') not in ('cancelada','atendida')));
    end $$;
    create function public.sm_evitar_inicio_cita_duplicado() returns trigger
    language plpgsql security definer set search_path='' as $$ begin
      if coalesce(new.estado,'pendiente') in ('cancelada','atendida') then return new; end if;
      if tg_op='UPDATE' and new.empresa_id is not distinct from old.empresa_id and new.medico_usuario_id is not distinct from old.medico_usuario_id
       and new.sucursal_id is not distinct from old.sucursal_id and new.especialidad_id is not distinct from old.especialidad_id
       and new.fecha_cita is not distinct from old.fecha_cita and new.hora_cita is not distinct from old.hora_cita
       and coalesce(old.estado,'pendiente') not in ('cancelada','atendida') then return new; end if;
      if new.empresa_id is null or new.medico_usuario_id is null or new.fecha_cita is null or new.hora_cita is null
       or not(public.sm_rol_sede(new.empresa_id,new.sucursal_id,array['secretaria','administrador_sucursal']) or (new.medico_usuario_id=auth.uid() and public.sm_rol_sede(new.empresa_id,new.sucursal_id,array['medico'])))
       or not public.sm_rol_sede(new.empresa_id,new.sucursal_id,array['medico'],new.medico_usuario_id)
       or not exists(select 1 from public.usuarios_sucursales a where a.empresa_id=new.empresa_id and a.sucursal_id=new.sucursal_id and a.usuario_id=new.medico_usuario_id and a.is_active and new.especialidad_id=any(a.especialidades)) then
        raise exception 'Médico, especialidad, fecha o clínica no autorizados'; end if;
      perform pg_advisory_xact_lock(hashtextextended('stockmind_agenda:'||new.empresa_id::text||':'||new.medico_usuario_id::text||':'||new.fecha_cita::text,0));
      if exists(select 1 from public.citas c where c.empresa_id=new.empresa_id and c.medico_usuario_id=new.medico_usuario_id and c.fecha_cita=new.fecha_cita and c.hora_cita=new.hora_cita and c.id is distinct from new.id and coalesce(c.estado,'pendiente') not in ('cancelada','atendida')) then
        raise exception 'El médico ya tiene una cita con esa hora de inicio'; end if;
      return new;
    end $$;
    create trigger sm_evitar_inicio_cita_duplicado before insert or update of empresa_id,sucursal_id,medico_usuario_id,especialidad_id,fecha_cita,hora_cita,estado on citas
      for each row execute function sm_evitar_inicio_cita_duplicado();
    create function public.sm_validar_referencia_consulta() returns trigger language plpgsql security definer set search_path='' as $$
    declare r jsonb; destino uuid; esp uuid; med uuid; fecha date; hora time; motivo text; agenda jsonb; clinica_nombre text; especialidad_nombre text; medico_email text;
    begin
      if tg_op='UPDATE' then
        if new.referencia_destino is distinct from old.referencia_destino then raise exception 'La referencia histórica no puede modificarse; registre una nueva atención'; end if;
        return new;
      end if;
      r:=new.referencia_destino;
      if r is null then
        if new.resultado='derivacion' then raise exception 'Seleccione receptor y consulte su ocupación antes de referir'; end if;
        return new;
      end if;
      if new.resultado is distinct from 'derivacion' or jsonb_typeof(r) is distinct from 'object'
       or new.medico_usuario_id is distinct from auth.uid() or not public.sm_rol_sede(new.empresa_id,new.sucursal_id,array['medico'])
       or not public.sm_paciente(new.empresa_id,new.sucursal_id,new.paciente_id)
       or not exists(select 1 from public.pacientes p where p.id=new.paciente_id and p.empresa_id=new.empresa_id and p.sucursal_id=new.sucursal_id and p.medico_usuario_id=auth.uid() and p.is_active) then
        raise exception 'Consulta o paciente no autorizados para referencia'; end if;
      destino:=(r->>'sucursal_id')::uuid; esp:=(r->>'especialidad_id')::uuid; med:=(r->>'medico_usuario_id')::uuid;
      fecha:=(r->>'fecha_propuesta')::date; hora:=nullif(btrim(r->>'hora_propuesta'),'')::time; motivo:=btrim(r->>'motivo');
      if motivo is null or length(motivo) not between 1 and 1000 or new.derivado_a_especialidad_id is distinct from esp then raise exception 'Motivo o especialidad de referencia inválidos'; end if;
      if not public.sm_receptor_referencia(new.empresa_id,new.sucursal_id,destino,esp,med) or fecha is null then raise exception 'Receptor o fecha no autorizados'; end if;
      perform pg_advisory_xact_lock(hashtextextended('stockmind_agenda:'||new.empresa_id::text||':'||med::text||':'||fecha::text,0));
      agenda:=public.ocupacion_receptor(new.empresa_id,new.sucursal_id,destino,esp,med,fecha);
      if hora is not null and exists(select 1 from jsonb_array_elements(agenda->'ocupaciones') c where(c->>'hora_cita')::time=hora) then raise exception 'La hora de inicio propuesta ya está ocupada; consulte de nuevo la agenda'; end if;
      select nombre into clinica_nombre from public.sucursales where id=destino and empresa_id=new.empresa_id;
      select nombre into especialidad_nombre from public.especialidades where id=esp;
      select email into medico_email from auth.users where id=med;
      new.referencia_destino:=jsonb_build_object('sucursal_id',destino,'sucursal_nombre',clinica_nombre,'especialidad_id',esp,'especialidad_nombre',especialidad_nombre,'medico_usuario_id',med,'medico_email',medico_email,
        'fecha_propuesta',fecha,'hora_propuesta',hora,'motivo',motivo,'disponibilidad','sin_confirmar','agenda_consultada_en',agenda->'consultada_en','reserva_cita',false);
      return new;
    end $$;
    create trigger sm_validar_referencia_consulta before insert or update on consultas for each row execute function sm_validar_referencia_consulta();
    create function public.registrar_consulta(p_datos jsonb,p_cita_id uuid default null) returns jsonb language plpgsql set search_path='' as $$
    declare c public.consultas; begin
      c:=jsonb_populate_record(null::public.consultas,p_datos);
      if c.medico_usuario_id is distinct from auth.uid() or not public.sm_rol_sede(c.empresa_id,c.sucursal_id,array['medico']) or not public.sm_paciente(c.empresa_id,c.sucursal_id,c.paciente_id) then
        raise exception 'Paciente o clínica no autorizados'; end if;
      c.id:=gen_random_uuid(); c.fecha_creacion:=now(); c.fecha_actualizacion:=now();
      insert into public.consultas select(c).* returning * into c;
      if p_cita_id is not null then
        update public.citas set consulta_id=c.id,estado='atendida' where id=p_cita_id and empresa_id=c.empresa_id and sucursal_id=c.sucursal_id
          and medico_usuario_id=auth.uid() and paciente_id=c.paciente_id and especialidad_id=c.especialidad_id and estado not in ('atendida','cancelada');
        if not found then raise exception 'Cita incompatible o no autorizada'; end if;
      end if;
      return to_jsonb(c);
    end $$;
    grant usage on schema public to authenticated;
    grant select,insert,update,delete on pacientes,consultas,citas to authenticated;
    grant select on usuarios_sucursales to authenticated;
    -- Match the supplied schema: audit_logs has RLS OFF, and no paciente_medicos table.
    """)
    patient_policy = 'sm_paciente(empresa_id,sucursal_id,id)'
    consultation_policy = """medico_usuario_id=auth.uid() and sm_rol_sede(empresa_id,sucursal_id,array['medico']) and sm_paciente(empresa_id,sucursal_id,paciente_id)
       and exists(select 1 from usuarios_sucursales u where u.empresa_id=consultas.empresa_id and u.sucursal_id=consultas.sucursal_id and u.usuario_id=auth.uid() and consultas.especialidad_id=any(u.especialidades))"""
    appointment_policy = """sm_paciente(empresa_id,sucursal_id,paciente_id) and (sm_rol_sede(empresa_id,sucursal_id,array['secretaria']) or (medico_usuario_id=auth.uid() and sm_rol_sede(empresa_id,sucursal_id,array['medico'])))
       and exists(select 1 from pacientes p where p.id=citas.paciente_id and p.empresa_id=citas.empresa_id and p.sucursal_id=citas.sucursal_id and p.medico_usuario_id=citas.medico_usuario_id)
       and exists(select 1 from usuarios_sucursales u where u.empresa_id=citas.empresa_id and u.sucursal_id=citas.sucursal_id and u.usuario_id=citas.medico_usuario_id and u.rol='medico' and u.is_active and citas.especialidad_id=any(u.especialidades))"""
    for table, policy in [('pacientes', patient_policy), ('consultas', consultation_policy), ('citas', appointment_policy)]:
        sql(f'alter table {table} enable row level security')
        for name, mode in [('sm_perfil_acceso', 'permissive'), ('sm_perfil_limite', 'restrictive')]:
            sql(f'create policy {name} on {table} as {mode} to authenticated using({policy}) with check({policy})')
    tables = sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    install(sys.argv[1])
    install(sys.argv[1])
    assert sql("select relrowsecurity from pg_class where oid='audit_logs'::regclass") == 'f'
    assert tables == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    origin, receiver, other, admin, secretary, outsider = [str(uuid.uuid4()) for _ in range(6)]
    for user in [origin, receiver, other, admin, secretary, outsider]:
        sql(f'insert into auth.users values({q(user)},{q(user+"@local.test")},now())')
    company = sql("insert into empresa(nombre,tipo) values('Hospital','hospital') returning id")
    foreign = sql("insert into empresa(nombre,tipo) values('Ajeno','hospital') returning id")
    def branch(e, code):
        return sql(f'insert into sucursales(empresa_id,codigo,nombre) values({q(e)},{q(code)},{q(code)}) returning id')
    source, target, another, external = branch(company,'Origen'), branch(company,'Destino'), branch(company,'Otra'), branch(foreign,'Ajena')
    gyn = sql("insert into especialidades(nombre) values('Ginecología') returning id")
    peds = sql("insert into especialidades(nombre) values('Pediatría') returning id")
    for user, e, s, role, specialty in [(origin,company,source,'medico',gyn),(receiver,company,target,'medico',peds),
      (receiver,company,another,'medico',peds),(other,company,another,'medico',peds),
      (admin,company,source,'administrador_sucursal',gyn),(secretary,company,target,'secretaria',peds),(outsider,foreign,external,'medico',peds)]:
        sql(f'insert into usuarios_empresa values({q(e)},{q(user)},{q("administrador" if user==admin else "miembro")},true) on conflict do nothing')
        sql(f'insert into usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,especialidades) values({q(e)},{q(s)},{q(user)},{q(role)},array[{q(specialty)}::uuid])')
    templates = {}
    for location, specialty, version in [(source,gyn,1),(target,peds,3),(another,peds,3),(external,peds,1)]:
        template = str(uuid.uuid4())
        definition = {'id':template,'version':version,'definicion':{'fields':[{'key':'notes','label':f'Notas v{version}','type':'text','required':True}]}}
        templates[location] = (template, version)
        sql(f'update sucursales set plantillas_consulta={q(json.dumps({specialty:template}))},formularios_versiones={q(json.dumps({template:definition}))} where id={q(location)}')
    def patient(e=company, s=source, user=origin):
        return sql(f'insert into pacientes(empresa_id,sucursal_id,medico_usuario_id,numero_expediente,nombre) values({q(e)},{q(s)},{q(user)},{q(uuid.uuid4())},\'Paciente\') returning id')
    def referral(location=target, doctor=receiver, time='09:00', day=None):
        return {'sucursal_id':location,'medico_usuario_id':doctor,'especialidad_id':peds,'fecha_propuesta':day or date,'hora_propuesta':time,'motivo':'Hallazgos para valoración'}
    def encounter(user, px, location=source, specialty=gyn, ref=None, appointment=None, fail=False):
        template, version = templates[location]
        payload = {'empresa_id':company,'sucursal_id':location,'medico_usuario_id':user,'paciente_id':px,'especialidad_id':specialty,
          'tipo_consulta':'cita','fecha_consulta':'2026-10-30T10:00:00Z','queja_principal':'Motivo','diagnostico':'Hallazgos originales','tratamiento':'Indicaciones originales',
          'plantilla_id':template,'plantilla_version':version,'datos_adicionales':{'notes':f'Respuesta v{version}'},'resultado':'derivacion' if ref else 'alta',
          'referencia_destino':ref,'derivado_a_especialidad_id':peds if ref else None}
        result = call(user,'registrar_consulta',payload,appointment,fail=fail)
        return None if fail else json.loads(result)
    def booking(user, px, location, specialty, time, day=None, fail=False):
        return sql(auth(user)+f'insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita) '
          f'values({q(company)},{q(location)},{q(user)},{q(px)},{q(specialty)},{q(day or date)},{q(time)}) returning id',fail=fail)
    date = sql('select(current_date+10)::text')
    px = patient(); receiver_px = patient(s=target,user=receiver); isolated_px = patient()
    encounter(origin,isolated_px)
    old_appointment = booking(origin,px,source,gyn,'08:00')
    c = encounter(origin,px,ref=referral(),appointment=old_appointment)
    cid = c['id']
    competing = encounter(origin,px,ref=referral(another,other))['id']
    before = sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(cid)}")
    assert sql(f'select medico_usuario_id from pacientes where id={q(px)}') == origin
    assert sql(f'select consulta_id from citas where id={q(old_appointment)}') == cid
    assert json.loads(call(receiver,'referencias_medico',company,target))[0]['estado']=='pendiente'
    for user, e, s in [(receiver,company,target),(other,company,another),(secretary,company,target),(admin,company,source),(outsider,foreign,external)]:
        call(user,'expediente_referido',e,s,px,fail=True)
    for user in [origin,other,secretary,admin,outsider]:
        call(user,'responder_referencia',company,target,cid,True,fail=True)
    call(receiver,'responder_referencia',foreign,target,cid,True,fail=True)
    call(receiver,'responder_referencia',company,another,cid,True,fail=True)
    # Forged metadata and direct assignment changes are not an API for accepting.
    sql(auth(origin)+f"update consultas set traspaso_atencion='{{\"estado\":\"aceptada\"}}' where id={q(cid)}",fail=True)
    sql(auth(origin)+f'update pacientes set medico_usuario_id={q(receiver)},sucursal_id={q(target)} where id={q(px)}',fail=True)
    ordinary_appointment = booking(receiver,receiver_px,target,peds,'09:00')
    call(receiver,'responder_referencia',company,target,cid,True,fail=True)
    assert sql(f'select medico_usuario_id from pacientes where id={q(px)}') == origin
    assert sql(f"select traspaso_atencion->>'estado' from consultas where id={q(cid)}")=='pendiente'
    result = json.loads(call(receiver,'responder_referencia',company,target,cid,True,date,'10:00'))
    new_appointment = result['cita_id']
    assert result['estado']=='aceptada' and result['respondida_por']==receiver
    assert sql(f'select medico_usuario_id from pacientes where id={q(px)}')==receiver
    assert sql(f'select sucursal_id from pacientes where id={q(px)}')==target
    assert sql(f'select consulta_id is null from citas where id={q(new_appointment)}')=='t'
    assert sql(f"select traspaso_atencion->>'estado' from consultas where id={q(competing)}")=='cancelada'
    assert sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(cid)}")==before
    call(receiver,'responder_referencia',company,target,cid,True)  # Idempotent retry, original proposed start is now occupied.
    call(receiver,'responder_referencia',company,target,cid,False,fail=True)
    call(origin,'cancelar_traspaso',company,source,cid,fail=True)
    assert sql(f'select count(*) from citas where id={q(new_appointment)}')=='1'
    record = json.loads(call(receiver,'expediente_referido',company,target,px))
    assert record['cita_traspaso']['id']==new_appointment and record['puede_atender']
    assert record['contexto_previo']['motivo']=='Hallazgos para valoración'
    assert record['contexto_previo']['hallazgos']=='Hallazgos originales'
    assert {r['consulta']['id'] for r in record['consultas']} == {cid,competing}
    assert not json.loads(call(origin,'expediente_referido',company,source,px))['puede_atender']
    call(other,'expediente_referido',company,another,px,fail=True)
    context = json.loads(call(receiver,'contexto_cita_traspaso',company,target,new_appointment))
    assert context['hallazgos']=='Hallazgos originales' and context['indicaciones']=='Indicaciones originales'
    assert call(receiver,'contexto_cita_traspaso',company,target,ordinary_appointment)=='' or call(receiver,'contexto_cita_traspaso',company,target,ordinary_appointment)=='null'
    call(origin,'contexto_cita_traspaso',company,source,new_appointment,fail=True)
    new = encounter(receiver,px,location=target,specialty=peds,appointment=new_appointment)
    new_id = new['id']
    assert sql(f"select traspaso_atencion->>'consulta_previa_id' from consultas where id={q(new_id)}")==cid
    assert sql(f"select traspaso_atencion->>'consulta_receptora_id' from consultas where id={q(cid)}")==new_id
    assert sql(f'select consulta_id from citas where id={q(new_appointment)}')==new_id
    assert sql(f"select plantilla_version from consultas where id={q(cid)}")=='1'
    assert sql(f"select plantilla_version from consultas where id={q(new_id)}")=='3'
    assert sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(cid)}")==before
    sql(auth(receiver)+f'update citas set consulta_id=null where id={q(new_appointment)}',fail=True)
    sql(auth(receiver)+f"update citas set estado='pendiente' where id={q(new_appointment)}",fail=True)
    sql(auth(origin)+f"update consultas set diagnostico='FORGED' where id={q(cid)}")
    assert sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(cid)}")==before
    # Reject and cancel are persisted, terminal, and leave responsibility/citas intact.
    for operation in ['rechazar','cancelar']:
        p = patient(); r = encounter(origin,p,ref=referral(time='11:00'))['id']
        if operation=='rechazar': call(receiver,'responder_referencia',company,target,r,False)
        else: call(origin,'cancelar_traspaso',company,source,r)
        assert sql(f'select medico_usuario_id from pacientes where id={q(p)}')==origin
        assert sql(f'select count(*) from citas where paciente_id={q(p)}')=='0'
        call(receiver,'responder_referencia',company,target,r,True,fail=True)
        call(receiver,'expediente_referido',company,target,p,fail=True)
    # Existing active source appointments are not silently cancelled or orphaned.
    blocked = patient(); booking(origin,blocked,source,gyn,'12:00')
    blocked_id = encounter(origin,blocked,ref=referral(time='12:00'))['id']
    call(receiver,'responder_referencia',company,target,blocked_id,True,fail=True)
    assert sql(f'select medico_usuario_id from pacientes where id={q(blocked)}')==origin
    # Failure after state preparation must roll back state, assignment AND the appointment.
    failed = patient(); failed_id = encounter(origin,failed,ref=referral(time='17:00'))['id']
    sql("alter table citas add constraint fixture_reject_slot check(hora_cita<>'17:00'::time)")
    call(receiver,'responder_referencia',company,target,failed_id,True,fail=True)
    assert sql(f"select traspaso_atencion->>'estado' from consultas where id={q(failed_id)}")=='pendiente'
    assert sql(f'select medico_usuario_id from pacientes where id={q(failed)}')==origin
    assert sql(f'select count(*) from citas where paciente_id={q(failed)}')=='0'
    sql('alter table citas drop constraint fixture_reject_slot')
    # Existing references from phase 4 may lack a proposed time and the new metadata.
    legacy = patient()
    sql('alter table consultas disable trigger zz_sm_tr_alta')
    legacy_id = encounter(origin,legacy,ref=referral(time=None))['id']
    sql('alter table consultas enable trigger zz_sm_tr_alta')
    legacy_before=sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(legacy_id)}")
    call(receiver,'responder_referencia',company,target,legacy_id,True,fail=True)
    call(receiver,'responder_referencia',company,target,legacy_id,True,date,'16:00')
    assert sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(legacy_id)}")==legacy_before
    # Two concurrent accepts for the same patient serialize; one cancels the other.
    simultaneous = patient()
    first = encounter(origin,simultaneous,ref=referral(time='13:00'))['id']
    second = encounter(origin,simultaneous,ref=referral(another,other,'13:00'))['id']
    query = 'begin;'+auth(receiver)+f'select responder_referencia({q(company)},{q(target)},{q(first)},true);select pg_sleep(0.4);commit;'
    writer = subprocess.Popen(BASE+['-d',DB,'-Atc',query],cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    assert writer.stdout.readline().strip()
    call(other,'responder_referencia',company,another,second,True,fail=True)
    _,error=writer.communicate(timeout=10); assert writer.returncode==0,error
    assert sql(f'select count(*) from citas where paciente_id={q(simultaneous)}')=='1'
    # A regular booking in another clinic uses the SAME advisory lock as acceptance.
    racing = patient(); racing_id = encounter(origin,racing,ref=referral(time='14:00'))['id']
    another_px = patient(s=another,user=receiver)
    query = 'begin;'+auth(receiver)+f'insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita) values({q(company)},{q(another)},{q(receiver)},{q(another_px)},{q(peds)},{q(date)},\'14:00\') returning id;select pg_sleep(0.4);commit;'
    writer=subprocess.Popen(BASE+['-d',DB,'-Atc',query],cwd=ROOT,text=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    assert writer.stdout.readline().strip()
    call(receiver,'responder_referencia',company,target,racing_id,True,fail=True)
    _,error=writer.communicate(timeout=10); assert writer.returncode==0,error
    assert sql(f'select medico_usuario_id from pacientes where id={q(racing)}')==origin
    # Template/permission failure rolls back the new clinical encounter and its linkage.
    retry_px = patient(); retry_id = encounter(origin,retry_px,ref=referral(time='15:00'))['id']
    accepted = json.loads(call(receiver,'responder_referencia',company,target,retry_id,True))
    count = sql(f'select count(*) from consultas where paciente_id={q(retry_px)}')
    payload={'empresa_id':company,'sucursal_id':target,'medico_usuario_id':receiver,'paciente_id':retry_px,'especialidad_id':peds,'plantilla_id':templates[target][0],'plantilla_version':1,'datos_adicionales':{'notes':'Invalid old version'}}
    call(receiver,'registrar_consulta',payload,accepted['cita_id'],fail=True)
    assert sql(f'select count(*) from consultas where paciente_id={q(retry_px)}')==count
    assert sql(f"select estado from citas where id={q(accepted['cita_id'])}")=='pendiente'
    # Revoking the destination specialty or membership prevents subsequent reads.
    sql(f'update usuarios_sucursales set especialidades=\'{{}}\' where usuario_id={q(receiver)} and sucursal_id={q(target)}')
    call(receiver,'expediente_referido',company,target,px,fail=True)
    sql(f'update usuarios_sucursales set especialidades=array[{q(peds)}::uuid],is_active=false where usuario_id={q(receiver)} and sucursal_id={q(target)}')
    call(receiver,'expediente_referido',company,target,px,fail=True)
    call(origin,'expediente_referido',company,source,px)
    sql(f'update usuarios_sucursales set especialidades=\'{{}}\' where usuario_id={q(origin)} and sucursal_id={q(source)}')
    call(origin,'expediente_referido',company,source,px,fail=True)
    assert sql('select count(*) from audit_logs')=='0'
    assert sql("select has_function_privilege('anon','public.responder_referencia(uuid,uuid,uuid,boolean,date,time)','execute')")=='f'
    assert sql("select has_function_privilege('authenticated','public.sm_tr_datos(public.consultas)','execute')")=='f'
    install(sys.argv[1])
    assert tables == sql("select string_agg(tablename,',' order by tablename) from pg_tables where schemaname='public'")
    assert sql(f"select to_jsonb(c)-'traspaso_atencion' from consultas c where id={q(cid)}")==before
    print('PASS: actual restrictive RLS and supplied guards; audit RLS OFF; persistent pending/accepted/rejected/cancelled; '
      'availability recheck and alternate start; atomic responsibility+appointment; exact prior/new encounter linkage; '
      'original clinical data/snapshot preserved; permissions and revocation; concurrency with other accepts and normal cross-clinic bookings; '
      'rollback; idempotency; reinstall; no new tables and no audit_logs changes')
finally:
    sql('drop database '+DB+' with(force)','postgres')
