-- Requires the existing organization schema and 20261011_inventory_flow.sql.
-- No historical row is assigned, deleted or given an inferred doctor.
begin;
-- Fail closed if cloud contains unreviewed privileged RPCs over these tables.
-- Their definitions must be inspected rather than assuming new RLS constrains them.
do $$ declare unsafe text; begin
 select string_agg(p.oid::regprocedure::text,', ') into unsafe
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.prosecdef and p.prorettype<>'trigger'::regtype
 and (has_function_privilege('authenticated',p.oid,'execute') or has_function_privilege('anon',p.oid,'execute'))
 and p.proname not in ('inventario_autorizado','inventario_operar','inventario_ubicacion','inventario_evento','inventario_mover')
 and p.prosrc ~* $rx$\m(empresa|sucursales|usuarios_empresa|usuarios_sucursales|pacientes|consultas|citas|inventario|lotes|estanterias|audit_logs)\M$rx$;
 if unsafe is not null then raise exception 'Revise primero RPCs privilegiadas existentes: %',unsafe; end if;
 if exists(select 1 from pg_trigger t join pg_proc p on p.oid=t.tgfoid where t.tgrelid='auth.users'::regclass and not t.tgisinternal and p.prosrc ~* $rx$\m(usuarios_empresa|usuarios_sucursales)\M$rx$) then raise exception 'Revise el trigger Auth que asigna membresías automáticamente'; end if;
end $$;
create schema if not exists stockmind_private;
revoke all on schema stockmind_private from public,anon,authenticated;

alter table public.pacientes add column creado_por uuid references auth.users(id);
alter table public.consultas add column creado_por uuid references auth.users(id);
alter table public.citas add column creado_por uuid references auth.users(id);
-- Explicit composite keys make tenant identity structural for future rows.
do $$ declare t text; spec record; begin
 foreach t in array array['sucursales','pacientes'] loop
  if not exists(select 1 from pg_index i where i.indrelid=('public.'||t)::regclass and i.indisunique and i.indnkeyatts=2 and (select array_agg(a.attname::text order by k.pos) from unnest(i.indkey) with ordinality k(num,pos) join pg_attribute a on a.attrelid=i.indrelid and a.attnum=k.num where k.pos<=2)=array['empresa_id','id']) then
   execute format('create unique index %I on public.%I(empresa_id,id)','sm_'||t||'_empresa_key',t);
  end if;
 end loop;
 for spec in select * from (values
  ('usuarios_sucursales','sucursal_id','sucursales','id','sm_usuario_sede_empresa'),
  ('usuarios_sucursales','usuario_id','usuarios_empresa','usuario_id','sm_usuario_membresia_empresa'),
  ('consultas','paciente_id','pacientes','id','sm_consulta_paciente_empresa'),
  ('citas','paciente_id','pacientes','id','sm_cita_paciente_empresa'),
  ('contactos_emergencia','paciente_id','pacientes','id','sm_contacto_paciente_empresa')
 ) v(tabla,columna,referencia,destino,nombre) loop
  if not exists(select 1 from pg_constraint c where c.contype='f' and c.conrelid=('public.'||spec.tabla)::regclass and c.confrelid=('public.'||spec.referencia)::regclass
   and c.conkey=array[(select attnum from pg_attribute where attrelid=c.conrelid and attname='empresa_id'),(select attnum from pg_attribute where attrelid=c.conrelid and attname=spec.columna)]::smallint[]
   and c.confkey=array[(select attnum from pg_attribute where attrelid=c.confrelid and attname='empresa_id'),(select attnum from pg_attribute where attrelid=c.confrelid and attname=spec.destino)]::smallint[]) then
   execute format('alter table public.%I add constraint %I foreign key(empresa_id,%I) references public.%I(empresa_id,%I) not valid',spec.tabla,spec.nombre,spec.columna,spec.referencia,spec.destino);
  end if;
 end loop;
end $$;
-- An expediente number is unique within its company, not across institutions.
-- Keep a separate uniqueness guard for still-unassigned historical rows.
create unique index sm_expediente_empresa_key on public.pacientes(empresa_id,numero_expediente);
create unique index sm_expediente_historico_key on public.pacientes(numero_expediente) where empresa_id is null;
do $$ declare r record; col smallint; begin
 select attnum into col from pg_attribute where attrelid='public.pacientes'::regclass and attname='numero_expediente';
 for r in select conname from pg_constraint where conrelid='public.pacientes'::regclass and contype='u' and conkey=array[col] loop
  execute format('alter table public.pacientes drop constraint %I',r.conname);
 end loop;
 for r in select i.indexrelid::regclass nombre from pg_index i where i.indrelid='public.pacientes'::regclass and i.indisunique and i.indnkeyatts=1 and i.indkey[0]=col and i.indpred is null loop
  execute format('drop index %s',r.nombre);
 end loop;
end $$;
create table public.sucursal_especialidades (
 empresa_id uuid not null references public.empresa(id), sucursal_id uuid not null references public.sucursales(id),
 especialidad_id uuid not null references public.especialidades(id), is_active boolean not null default true,
 primary key(empresa_id,sucursal_id,especialidad_id)
);
create table public.medico_especialidades (
 empresa_id uuid not null, sucursal_id uuid not null, medico_usuario_id uuid not null references auth.users(id),
 especialidad_id uuid not null, is_active boolean not null default true,
 primary key(empresa_id,sucursal_id,medico_usuario_id,especialidad_id),
 foreign key(empresa_id,sucursal_id,especialidad_id) references public.sucursal_especialidades
);
create table public.paciente_medicos (
 empresa_id uuid not null references public.empresa(id), paciente_id uuid not null references public.pacientes(id),
 sucursal_id uuid not null references public.sucursales(id), medico_usuario_id uuid not null references auth.users(id),
 is_active boolean not null default true, asignado_por uuid not null references auth.users(id), asignado_en timestamptz not null default now(),
 primary key(empresa_id,paciente_id,sucursal_id,medico_usuario_id)
);
create table public.invitaciones_personal (
 id uuid primary key default gen_random_uuid(), empresa_id uuid not null references public.empresa(id),
 email text not null check(email=lower(btrim(email)) and position('@' in email)>1),
 rol_empresa text not null check(rol_empresa in ('administrador','miembro')),
 asignaciones jsonb not null check(jsonb_typeof(asignaciones)='array' and jsonb_array_length(asignaciones)>0),
 creado_por uuid not null references auth.users(id), creado_en timestamptz not null default now(),
 vence_en timestamptz not null default now()+interval '7 days', aceptado_por uuid references auth.users(id), aceptado_en timestamptz,
 revocado boolean not null default false
);
create index invitaciones_email_idx on public.invitaciones_personal(email) where aceptado_en is null and not revocado;
create index paciente_medicos_actor_idx on public.paciente_medicos(medico_usuario_id,empresa_id,sucursal_id) where is_active;
create index consultas_context_idx on public.consultas(empresa_id,sucursal_id,paciente_id);
create index citas_context_idx on public.citas(empresa_id,sucursal_id,medico_usuario_id);

create function public.sm_miembro(e uuid,u uuid default auth.uid()) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.usuarios_empresa m join public.empresa x on x.id=m.empresa_id where m.empresa_id=e and m.usuario_id=u and m.is_active and x.is_active)
$$;
create function public.sm_admin(e uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.sm_miembro(e) and exists(select 1 from public.usuarios_empresa where empresa_id=e and usuario_id=auth.uid() and rol='administrador' and is_active)
$$;
create function public.sm_sede(e uuid,s uuid,roles text[],u uuid default auth.uid()) returns boolean language sql stable security definer set search_path='' as $$
 select public.sm_miembro(e,u) and exists(select 1 from public.usuarios_sucursales m join public.sucursales x on x.id=m.sucursal_id and x.empresa_id=m.empresa_id where m.empresa_id=e and m.sucursal_id=s and m.usuario_id=u and m.is_active and x.is_active and m.rol=any(roles))
$$;
create function public.sm_salud(e uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.empresa where id=e and is_active and tipo in ('hospital','clinica','sanatorio','laboratorio'))
$$;
create function public.sm_clinico(e uuid,p uuid,s uuid) returns boolean language sql stable security definer set search_path='' as $$
 select public.sm_salud(e) and public.sm_sede(e,s,array['medico']) and exists(select 1 from public.paciente_medicos where empresa_id=e and paciente_id=p and sucursal_id=s and medico_usuario_id=auth.uid() and is_active)
$$;
create function public.sm_secretaria(e uuid,s uuid default null) returns boolean language sql stable security definer set search_path='' as $$
 select public.sm_salud(e) and exists(select 1 from public.usuarios_sucursales m where m.empresa_id=e and (s is null or m.sucursal_id=s) and public.sm_sede(e,m.sucursal_id,array['secretaria']))
$$;
create function public.sm_email() returns text language sql stable security definer set search_path='' as $$
 select lower(email) from auth.users where id=auth.uid() and email_confirmed_at is not null
$$;

-- Server audit stores immutable snapshots and the authenticated actor, including administrative SQL.
create function stockmind_private.auditar() returns trigger language plpgsql security definer set search_path='' as $$
declare n jsonb:=case when TG_OP<>'DELETE' then to_jsonb(new) else to_jsonb(old) end;
begin
 insert into public.audit_logs(created_at,accion,entidad,entidad_id,empresa_id,actor_usuario_id,valor_anterior,valor_nuevo,descripcion)
 values(now(),TG_OP,TG_TABLE_NAME,(n->>'id')::uuid,coalesce((n->>'empresa_id')::uuid,case when TG_TABLE_NAME='empresa' then (n->>'id')::uuid end),auth.uid(),case when TG_OP<>'INSERT' then to_jsonb(old) end,case when TG_OP<>'DELETE' then to_jsonb(new) end,'Operación de servidor');
 return coalesce(new,old);
end $$;
create function stockmind_private.audit_inmutable() returns trigger language plpgsql set search_path='' as $$
begin raise exception 'Auditoría inmutable'; end $$;
create trigger sm_audit_inmutable before update or delete on public.audit_logs for each row execute function stockmind_private.audit_inmutable();

-- A trigger also protects relationships when a privileged RPC bypasses RLS.
create function stockmind_private.validar_relaciones() returns trigger language plpgsql security definer set search_path='' as $$
declare j jsonb:=to_jsonb(new); e uuid:=(j->>'empresa_id')::uuid; s uuid:=(j->>'sucursal_id')::uuid; p uuid:=(j->>'paciente_id')::uuid; d uuid:=(j->>'medico_usuario_id')::uuid;
begin
 if TG_OP='UPDATE' and to_jsonb(old)->>'empresa_id' is not null and (to_jsonb(old)->>'empresa_id') is distinct from j->>'empresa_id' then raise exception 'No se puede trasladar un registro entre empresas'; end if;
 if e is null then raise exception 'Asigne la empresa antes de operar'; end if;
 if s is not null and not exists(select 1 from public.sucursales where id=s and empresa_id=e and is_active) then raise exception 'Sucursal ajena o inactiva'; end if;
 if p is not null and not exists(select 1 from public.pacientes where id=p and empresa_id=e and is_active) then raise exception 'Paciente ajeno o inactivo'; end if;
 if TG_TABLE_NAME='usuarios_sucursales' and not public.sm_miembro(e,(j->>'usuario_id')::uuid) then raise exception 'Membresía de empresa inactiva'; end if;
 if TG_TABLE_NAME='sucursal_especialidades' and not public.sm_salud(e) then raise exception 'Empresa sin módulo clínico'; end if;
 if d is not null and coalesce((j->>'is_active')::boolean,true) and not public.sm_sede(e,s,array['medico'],d) then raise exception 'Médico sin membresía activa en sede'; end if;
 if TG_TABLE_NAME in ('consultas','citas') then
  if s is null or d is null or not exists(select 1 from public.paciente_medicos where empresa_id=e and paciente_id=p and sucursal_id=s and medico_usuario_id=d and is_active) then raise exception 'Atención sin asignación autorizada'; end if;
  if not exists(select 1 from public.medico_especialidades m join public.sucursal_especialidades x using(empresa_id,sucursal_id,especialidad_id) where m.empresa_id=e and m.sucursal_id=s and m.medico_usuario_id=d and m.especialidad_id=(j->>'especialidad_id')::uuid and m.is_active and x.is_active) then raise exception 'Especialidad no habilitada para médico y sede'; end if;
  if TG_OP='INSERT' then new.creado_por:=auth.uid(); end if;
  if TG_OP='UPDATE' and (new.creado_por is distinct from old.creado_por or new.medico_usuario_id is distinct from old.medico_usuario_id or new.paciente_id is distinct from old.paciente_id or new.sucursal_id is distinct from old.sucursal_id) then raise exception 'Identidad de atención inmutable'; end if;
  if TG_TABLE_NAME='citas' and public.sm_secretaria(e,s) and not public.sm_sede(e,s,array['medico']) then
   if new.estado not in ('pendiente','cancelada') or (TG_OP='INSERT' and new.consulta_id is not null) or (TG_OP='UPDATE' and new.consulta_id is distinct from old.consulta_id) then raise exception 'Secretaría solo administra agenda pendiente o cancelada'; end if;
  end if;
  if TG_TABLE_NAME='citas' and (j->>'consulta_id') is not null and not exists(select 1 from public.consultas c where c.id=(j->>'consulta_id')::uuid and c.empresa_id=e and c.sucursal_id=s and c.paciente_id=p and c.medico_usuario_id=d and c.especialidad_id=new.especialidad_id) then raise exception 'Consulta incoherente con cita'; end if;
 end if;
 if TG_TABLE_NAME='pacientes' then
  perform pg_advisory_xact_lock(hashtextextended(e::text||coalesce(nullif(btrim(new.dpi),''),new.numero_expediente),0));
  if nullif(btrim(new.dpi),'') is not null and exists(select 1 from public.pacientes x where x.empresa_id=e and x.dpi=btrim(new.dpi) and x.id<>new.id) then raise exception 'DPI ya registrado en esta empresa'; end if;
  if TG_OP='INSERT' then new.creado_por:=auth.uid(); elsif new.creado_por is distinct from old.creado_por then raise exception 'Creador inmutable'; end if;
 end if;
 return new;
end $$;
do $$ declare t text; begin
 foreach t in array array['sucursales','usuarios_empresa','usuarios_sucursales','sucursal_especialidades','medico_especialidades','paciente_medicos','invitaciones_personal','pacientes','contactos_emergencia','citas','consultas'] loop
 execute format('create trigger sm_relaciones before insert or update on public.%I for each row execute function stockmind_private.validar_relaciones()',t);
 end loop;
 foreach t in array array['empresa','sucursales','usuarios_empresa','usuarios_sucursales','sucursal_especialidades','medico_especialidades','paciente_medicos','invitaciones_personal','pacientes','contactos_emergencia','citas','consultas'] loop
 execute format('create trigger sm_audit after insert or update or delete on public.%I for each row execute function stockmind_private.auditar()',t);
 end loop;
end $$;

create function stockmind_private.validar_invitacion(e uuid,a jsonb) returns void language plpgsql set search_path='' as $$
declare x jsonb; esp text;
begin
 if jsonb_typeof(a)<>'array' or jsonb_array_length(a)=0 then raise exception 'Seleccione sedes'; end if;
 for x in select value from jsonb_array_elements(a) loop
  if not exists(select 1 from public.sucursales where id=(x->>'sucursal_id')::uuid and empresa_id=e and is_active) or coalesce(x->>'rol','') not in ('administrador_sucursal','medico','secretaria','inventario','lector') then raise exception 'Asignación inválida'; end if;
  if x->>'rol' in ('medico','secretaria') and not public.sm_salud(e) then raise exception 'Empresa sin módulo clínico'; end if;
  for esp in select jsonb_array_elements_text(coalesce(x->'especialidades','[]')) loop
   if x->>'rol'<>'medico' or not exists(select 1 from public.sucursal_especialidades where empresa_id=e and sucursal_id=(x->>'sucursal_id')::uuid and especialidad_id=esp::uuid and is_active) then raise exception 'Especialidad no habilitada'; end if;
  end loop;
  if x->>'rol'='medico' and jsonb_array_length(coalesce(x->'especialidades','[]'))=0 then raise exception 'Médico requiere especialidad'; end if;
 end loop;
end $$;

create function public.organizacion_operar(p_accion text,p_datos jsonb default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
declare e uuid:=(p_datos->>'empresa_id')::uuid; s uuid; p uuid; d uuid; inv public.invitaciones_personal; x jsonb; esp text; empresa public.empresa; sede public.sucursales; paciente public.pacientes;
begin
 if auth.uid() is null or public.sm_email() is null then raise exception 'Inicie sesión con correo confirmado'; end if;
 if p_accion='crear_empresa' then
  perform pg_advisory_xact_lock(hashtextextended(lower(btrim(p_datos->>'nombre')),0));
  if exists(select 1 from public.empresa where lower(btrim(nombre))=lower(btrim(p_datos->>'nombre'))) then raise exception 'La empresa ya existe; solicite una invitación o asignación administrativa'; end if;
  insert into public.empresa(nombre,tipo) values(btrim(p_datos->>'nombre'),p_datos->>'tipo') returning * into empresa;
  insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio) values(empresa.id,btrim(p_datos->>'codigo_sucursal'),btrim(p_datos->>'sucursal'),p_datos->>'direccion',p_datos->>'departamento',p_datos->>'municipio') returning * into sede;
  insert into public.usuarios_empresa values(empresa.id,auth.uid(),'administrador',true);
  insert into public.usuarios_sucursales values(empresa.id,sede.id,auth.uid(),'administrador_sucursal',true);
  return jsonb_build_object('empresa',to_jsonb(empresa),'sucursal',to_jsonb(sede));
 elsif p_accion='aceptar_invitacion' then
  select * into strict inv from public.invitaciones_personal where id=(p_datos->>'id')::uuid for update;
  if inv.email<>public.sm_email() or inv.aceptado_en is not null or inv.revocado or inv.vence_en<=clock_timestamp() or not public.sm_miembro(inv.empresa_id,inv.creado_por) or not exists(select 1 from public.usuarios_empresa where empresa_id=inv.empresa_id and usuario_id=inv.creado_por and rol='administrador' and is_active) then raise exception 'Invitación inválida, vencida o utilizada'; end if;
  perform stockmind_private.validar_invitacion(inv.empresa_id,inv.asignaciones);
  insert into public.usuarios_empresa values(inv.empresa_id,auth.uid(),inv.rol_empresa,true) on conflict(empresa_id,usuario_id) do update set rol=excluded.rol,is_active=true;
  for x in select value from jsonb_array_elements(inv.asignaciones) loop
   insert into public.usuarios_sucursales values(inv.empresa_id,(x->>'sucursal_id')::uuid,auth.uid(),x->>'rol',true) on conflict(empresa_id,sucursal_id,usuario_id) do update set rol=excluded.rol,is_active=true;
   for esp in select jsonb_array_elements_text(coalesce(x->'especialidades','[]')) loop
    insert into public.medico_especialidades values(inv.empresa_id,(x->>'sucursal_id')::uuid,auth.uid(),esp::uuid,true) on conflict(empresa_id,sucursal_id,medico_usuario_id,especialidad_id) do update set is_active=true;
   end loop;
  end loop;
  update public.invitaciones_personal set aceptado_por=auth.uid(),aceptado_en=now() where id=inv.id;
  return jsonb_build_object('empresa_id',inv.empresa_id);
 elsif p_accion='registrar_paciente' then
  s:=(p_datos->>'sucursal_id')::uuid; d:=(p_datos->>'medico_usuario_id')::uuid;
  if not (public.sm_secretaria(e,s) or public.sm_admin(e) or (d=auth.uid() and public.sm_sede(e,s,array['medico']))) or not public.sm_salud(e) or not public.sm_sede(e,s,array['medico'],d) then raise exception 'Registro no autorizado'; end if;
  paciente:=jsonb_populate_record(null::public.pacientes,p_datos->'paciente');
  insert into public.pacientes(numero_expediente,nombre,email,telefono,fecha_nacimiento,direccion,tipo_sangre,estado_civil,profesion,nit,dpi,seguro_compania,seguro_poliza,empresa_id,creado_por)
  values(paciente.numero_expediente,paciente.nombre,paciente.email,paciente.telefono,paciente.fecha_nacimiento,paciente.direccion,paciente.tipo_sangre,paciente.estado_civil,paciente.profesion,paciente.nit,paciente.dpi,paciente.seguro_compania,paciente.seguro_poliza,e,auth.uid()) returning * into paciente;
  insert into public.paciente_medicos values(e,paciente.id,s,d,true,auth.uid(),now());
  return to_jsonb(paciente);
 elsif p_accion='guardar_contacto' then
  p:=(p_datos->>'paciente_id')::uuid;
  if not (public.sm_admin(e) or public.sm_secretaria(e) or exists(select 1 from public.paciente_medicos a where a.empresa_id=e and a.paciente_id=p and public.sm_clinico(e,p,a.sucursal_id))) then raise exception 'Contacto no autorizado'; end if;
  insert into public.contactos_emergencia(paciente_id,nombre,telefono,tipo_sangre,empresa_id) values(p,p_datos->>'nombre',p_datos->>'telefono',p_datos->>'tipo_sangre',e)
  on conflict(paciente_id) do update set nombre=excluded.nombre,telefono=excluded.telefono,tipo_sangre=excluded.tipo_sangre,fecha_actualizacion=now();
  return '{}'::jsonb;
 end if;
 if not public.sm_admin(e) then raise exception 'Se requiere administrador activo de empresa'; end if;
 if p_accion='crear_sucursal' then
  insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio) values(e,p_datos->>'codigo',p_datos->>'nombre',p_datos->>'direccion',p_datos->>'departamento',p_datos->>'municipio') returning id into s;
  insert into public.usuarios_sucursales values(e,s,auth.uid(),'administrador_sucursal',true);
  return jsonb_build_object('id',s);
 elsif p_accion='habilitar_especialidad' then
  insert into public.sucursal_especialidades values(e,(p_datos->>'sucursal_id')::uuid,(p_datos->>'especialidad_id')::uuid,coalesce((p_datos->>'is_active')::boolean,true)) on conflict(empresa_id,sucursal_id,especialidad_id) do update set is_active=excluded.is_active;
 elsif p_accion='invitar' then
  perform stockmind_private.validar_invitacion(e,p_datos->'asignaciones');
  insert into public.invitaciones_personal(empresa_id,email,rol_empresa,asignaciones,creado_por) values(e,lower(btrim(p_datos->>'email')),coalesce(p_datos->>'rol_empresa','miembro'),p_datos->'asignaciones',auth.uid()) returning * into inv;
  return to_jsonb(inv);
 elsif p_accion='revocar_invitacion' then
  update public.invitaciones_personal set revocado=true where id=(p_datos->>'id')::uuid and empresa_id=e and aceptado_en is null;
 elsif p_accion='asignar_paciente' then
  insert into public.paciente_medicos values(e,(p_datos->>'paciente_id')::uuid,(p_datos->>'sucursal_id')::uuid,(p_datos->>'medico_usuario_id')::uuid,coalesce((p_datos->>'is_active')::boolean,true),auth.uid(),now()) on conflict(empresa_id,paciente_id,sucursal_id,medico_usuario_id) do update set is_active=excluded.is_active,asignado_por=auth.uid(),asignado_en=now();
 elsif p_accion='estado_membresia' then
  if (p_datos->>'usuario_id')::uuid=auth.uid() then raise exception 'No modifique su propia membresía'; end if;
  update public.usuarios_empresa set is_active=(p_datos->>'is_active')::boolean where empresa_id=e and usuario_id=(p_datos->>'usuario_id')::uuid;
 else raise exception 'Operación desconocida'; end if;
 return '{}'::jsonb;
end $$;

-- Atomically records a consultation and completes the matching appointment.
create function public.registrar_consulta(p_datos jsonb,p_cita_id uuid default null) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c public.consultas;
begin
 c:=jsonb_populate_record(null::public.consultas,p_datos);
 c.id:=gen_random_uuid(); c.fecha_creacion:=now(); c.fecha_actualizacion:=now(); c.creado_por:=auth.uid();
 insert into public.consultas select (c).* returning * into c;
 if p_cita_id is not null then
  update public.citas set consulta_id=c.id,estado='atendida' where id=p_cita_id and empresa_id=c.empresa_id and sucursal_id=c.sucursal_id and paciente_id=c.paciente_id and medico_usuario_id=c.medico_usuario_id and especialidad_id=c.especialidad_id and estado not in ('atendida','cancelada');
  if not found then raise exception 'Cita ajena, atendida o incompatible'; end if;
 end if;
 return to_jsonb(c);
end $$;

-- Administrative directories contain no consultations or clinical snapshots.
create function public.directorio_pacientes(p_empresa_id uuid) returns table(id uuid,nombre text,numero_expediente text) language plpgsql stable security definer set search_path='' as $$
begin
 if not (public.sm_admin(p_empresa_id) or public.sm_secretaria(p_empresa_id)) then raise exception 'Directorio no autorizado'; end if;
 return query select p.id,p.nombre::text,p.numero_expediente::text from public.pacientes p where p.empresa_id=p_empresa_id and p.is_active order by p.nombre;
end $$;
create function public.directorio_medicos(p_empresa_id uuid,p_sucursal_id uuid) returns table(id uuid,email text) language plpgsql stable security definer set search_path='' as $$
begin
 if not (public.sm_admin(p_empresa_id) or public.sm_secretaria(p_empresa_id,p_sucursal_id) or public.sm_sede(p_empresa_id,p_sucursal_id,array['medico'])) then raise exception 'Directorio no autorizado'; end if;
 return query select m.usuario_id,u.email::text from public.usuarios_sucursales m join auth.users u on u.id=m.usuario_id where m.empresa_id=p_empresa_id and m.sucursal_id=p_sucursal_id and public.sm_sede(m.empresa_id,m.sucursal_id,array['medico'],m.usuario_id);
end $$;
revoke all on function public.directorio_pacientes(uuid),public.directorio_medicos(uuid,uuid) from public,anon;
grant execute on function public.directorio_pacientes(uuid),public.directorio_medicos(uuid,uuid) to authenticated;

-- Replace permissive policies; keep legacy data untouched.
do $$ declare t text; pol record; begin
 foreach t in array array['empresa','sucursales','usuarios_empresa','usuarios_sucursales','sucursal_especialidades','medico_especialidades','paciente_medicos','invitaciones_personal','pacientes','contactos_emergencia','citas','consultas','especialidades','audit_logs'] loop
 execute format('alter table public.%I enable row level security',t);
 for pol in select policyname from pg_policies where schemaname='public' and tablename=t loop execute format('drop policy %I on public.%I',pol.policyname,t); end loop;
 execute format('revoke all on public.%I from anon,authenticated',t);
 execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
create policy sm_read on public.empresa for select to authenticated using(public.sm_miembro(id));
create policy sm_read on public.sucursales for select to authenticated using(public.sm_admin(empresa_id) or public.sm_sede(empresa_id,id,array['administrador_sucursal','medico','secretaria','inventario','lector']));
create policy sm_read on public.usuarios_empresa for select to authenticated using(public.sm_miembro(empresa_id) and (usuario_id=auth.uid() or public.sm_admin(empresa_id)));
create policy sm_read on public.usuarios_sucursales for select to authenticated using(public.sm_miembro(empresa_id) and (usuario_id=auth.uid() or public.sm_admin(empresa_id) or public.sm_secretaria(empresa_id,sucursal_id)));
create policy sm_read on public.sucursal_especialidades for select to authenticated using(public.sm_admin(empresa_id) or public.sm_sede(empresa_id,sucursal_id,array['medico','secretaria']));
create policy sm_read on public.medico_especialidades for select to authenticated using(public.sm_admin(empresa_id) or public.sm_sede(empresa_id,sucursal_id,array['medico','secretaria']));
create policy sm_read on public.paciente_medicos for select to authenticated using(public.sm_admin(empresa_id) or public.sm_secretaria(empresa_id,sucursal_id) or public.sm_clinico(empresa_id,paciente_id,sucursal_id));
create policy sm_read on public.invitaciones_personal for select to authenticated using(public.sm_admin(empresa_id) or (email=public.sm_email() and aceptado_en is null and not revocado and vence_en>now()));
create policy sm_read on public.especialidades for select to authenticated using(auth.uid() is not null);
create policy sm_read on public.pacientes for select to authenticated using(public.sm_secretaria(empresa_id) or exists(select 1 from public.paciente_medicos a where a.empresa_id=pacientes.empresa_id and a.paciente_id=pacientes.id and public.sm_clinico(a.empresa_id,a.paciente_id,a.sucursal_id)));
create policy sm_update on public.pacientes for update to authenticated using(public.sm_secretaria(empresa_id)) with check(public.sm_secretaria(empresa_id));
grant update on public.pacientes to authenticated;
create policy sm_read on public.contactos_emergencia for select to authenticated using(exists(select 1 from public.pacientes p where p.id=paciente_id and p.empresa_id=contactos_emergencia.empresa_id));
create policy sm_insert on public.contactos_emergencia for insert to authenticated with check(exists(select 1 from public.pacientes p where p.id=paciente_id and p.empresa_id=contactos_emergencia.empresa_id));
create policy sm_update on public.contactos_emergencia for update to authenticated using(exists(select 1 from public.pacientes p where p.id=paciente_id and p.empresa_id=contactos_emergencia.empresa_id)) with check(exists(select 1 from public.pacientes p where p.id=paciente_id and p.empresa_id=contactos_emergencia.empresa_id));
grant insert,update on public.contactos_emergencia to authenticated;
create policy sm_read on public.consultas for select to authenticated using(public.sm_clinico(empresa_id,paciente_id,sucursal_id));
create policy sm_insert on public.consultas for insert to authenticated with check(medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id));
create policy sm_update on public.consultas for update to authenticated using(medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id)) with check(medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id));
grant insert,update on public.consultas to authenticated;
create policy sm_read on public.citas for select to authenticated using(public.sm_secretaria(empresa_id,sucursal_id) or (medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id)));
create policy sm_insert on public.citas for insert to authenticated with check(public.sm_secretaria(empresa_id,sucursal_id) or (medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id)));
create policy sm_update on public.citas for update to authenticated using(public.sm_secretaria(empresa_id,sucursal_id) or (medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id))) with check(public.sm_secretaria(empresa_id,sucursal_id) or (medico_usuario_id=auth.uid() and public.sm_clinico(empresa_id,paciente_id,sucursal_id)));
grant insert,update on public.citas to authenticated;
-- Audit snapshots may contain clinical data: administrators get no blanket read.
create policy sm_read on public.audit_logs for select to authenticated using(actor_usuario_id=auth.uid() and public.sm_miembro(empresa_id) and (entidad not in ('pacientes','contactos_emergencia') or exists(select 1 from public.pacientes p where p.empresa_id=audit_logs.empresa_id and p.id=case when entidad='pacientes' then entidad_id else (coalesce(valor_nuevo,valor_anterior)->>'paciente_id')::uuid end)) and (entidad<>'consultas' or public.sm_clinico(empresa_id,(coalesce(valor_nuevo,valor_anterior)->>'paciente_id')::uuid,(coalesce(valor_nuevo,valor_anterior)->>'sucursal_id')::uuid)));

revoke all on function public.organizacion_operar(text,jsonb),public.registrar_consulta(jsonb,uuid) from public,anon;
grant execute on function public.organizacion_operar(text,jsonb),public.registrar_consulta(jsonb,uuid) to authenticated;
revoke all on all functions in schema stockmind_private from public,anon,authenticated;
-- Constrain the existing inventory engine with an executor that obeys RLS.
-- It keeps the existing algorithms and transaction/retry behavior.
do $$ begin
 if not exists(select 1 from pg_roles where rolname='stockmind_inventory_executor') then
  create role stockmind_inventory_executor nologin nosuperuser nobypassrls;
 end if;
end $$;
grant usage on schema public,auth to stockmind_inventory_executor;
grant execute on function auth.uid(),auth.jwt() to stockmind_inventory_executor;
grant execute on function public.sm_sede(uuid,uuid,text[],uuid),public.sm_miembro(uuid,uuid) to stockmind_inventory_executor;
create function public.sm_inventario(e uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.usuarios_sucursales m where m.empresa_id=e and public.sm_sede(e,m.sucursal_id,array['inventario']))
$$;
create or replace function public.inventario_autorizado() returns boolean language sql stable security definer set search_path='' as $$
 select public.sm_inventario(nullif(current_setting('stockmind.empresa',true),'')::uuid)
$$;
create function stockmind_private.inventario_contexto() returns trigger language plpgsql security definer set search_path='' as $$
declare j jsonb:=to_jsonb(new); ctx uuid:=nullif(current_setting('stockmind.empresa',true),'')::uuid;
 e uuid; ref record; v text; re uuid;
begin
 if TG_OP='INSERT' and j->>'empresa_id' is null then j:=jsonb_set(j,'{empresa_id}',to_jsonb(ctx)); end if;
 e:=(j->>'empresa_id')::uuid;
 if e is null or (ctx is not null and e<>ctx) then raise exception 'Empresa inválida en inventario'; end if;
 if TG_OP='UPDATE' and old.empresa_id is not null and old.empresa_id<>e then raise exception 'Inventario no transferible entre empresas'; end if;
 if TG_TABLE_NAME='estanterias' and j->>'sucursal_id' is null and ctx is not null then j:=jsonb_set(j,'{sucursal_id}',to_jsonb(nullif(current_setting('stockmind.sucursal',true),'')::uuid)); end if;
 -- Every public UUID foreign key to a tenant table must have the same company.
 for ref in select a.attname campo,cl.relname tabla,ar.attname destino,format_type(ar.atttypid,ar.atttypmod) tipo
 from pg_constraint c join pg_class cl on cl.oid=c.confrelid join pg_namespace ns on ns.oid=cl.relnamespace
 join pg_attribute a on a.attrelid=c.conrelid and a.attnum=c.conkey[1]
 join pg_attribute ar on ar.attrelid=c.confrelid and ar.attnum=c.confkey[1]
 where c.conrelid=TG_RELID and c.contype='f' and cardinality(c.conkey)=1 and ns.nspname='public'
 and exists(select 1 from pg_attribute ea where ea.attrelid=cl.oid and ea.attname='empresa_id') loop
  v:=nullif(j->>ref.campo,'');
  if v is not null then
   execute format('select empresa_id from public.%I where %I=$1::%s',ref.tabla,ref.destino,ref.tipo) into re using v;
   if re is distinct from e then raise exception 'Referencia de inventario entre empresas'; end if;
  end if;
 end loop;
 new:=jsonb_populate_record(new,j);
 return new;
end $$;
do $$ declare t text; pol record; begin
 foreach t in array array['inventario','estanterias','lotes','lecturas_peso','movimientos_inventario','inventario_operaciones','pedidos_inventario','recepciones','recepcion_lineas','existencias','traslados','traslado_lineas'] loop
 if to_regclass('public.'||t) is null then continue; end if;
 execute format('alter table public.%I add column if not exists empresa_id uuid references public.empresa(id)',t);
 execute format('alter table public.%I enable row level security',t);
 for pol in select policyname from pg_policies where schemaname='public' and tablename=t loop execute format('drop policy %I on public.%I',pol.policyname,t); end loop;
 execute format('create policy sm_inventory_read on public.%I for select to authenticated using(public.sm_inventario(empresa_id))',t);
 execute format($policy$create policy sm_executor on public.%I to stockmind_inventory_executor using(empresa_id=nullif(current_setting('stockmind.empresa',true),'')::uuid and public.inventario_autorizado()) with check(empresa_id=nullif(current_setting('stockmind.empresa',true),'')::uuid and public.inventario_autorizado())$policy$,t);
 execute format('revoke all on public.%I from anon,authenticated',t);
 execute format('grant select on public.%I to authenticated',t);
 execute format('grant select,insert,update,delete on public.%I to stockmind_inventory_executor',t);
 execute format('create trigger sm_inventory_context before insert or update on public.%I for each row execute function stockmind_private.inventario_contexto()',t);
 end loop;
end $$;
-- Existing server audit now includes company and the canonical actor column.
create or replace function public.inventario_auditar() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.audit_logs(created_at,accion,entidad,entidad_id,valor_anterior,valor_nuevo,descripcion,actor_auth_id,actor_usuario_id,empresa_id,operacion_id)
 values(now(),TG_OP,TG_TABLE_NAME,coalesce(new.id,old.id),case when TG_OP<>'INSERT' then to_jsonb(old) end,case when TG_OP<>'DELETE' then to_jsonb(new) end,current_setting('stockmind.motivo',true),auth.uid(),auth.uid(),coalesce(new.empresa_id,old.empresa_id),nullif(current_setting('stockmind.operacion',true),'')::uuid);
 return coalesce(new,old);
end $$;
alter function public.inventario_operar(uuid,text,jsonb) rename to inventario_operar_interno;
revoke all on function public.inventario_operar_interno(uuid,text,jsonb) from public,anon,authenticated;
-- The existing engine reuses record names as SQL aliases. Resolve SQL aliases
-- consistently rather than depending on the server's plpgsql.variable_conflict.
do $$ declare body text; begin
 select prosrc into body from pg_proc where oid='public.inventario_operar_interno(uuid,text,jsonb)'::regprocedure;
 execute format('create or replace function public.inventario_operar_interno(p_id uuid,p_accion text,p_datos jsonb) returns jsonb language plpgsql security definer set search_path=pg_catalog,public as %L',E'#variable_conflict use_column\n'||body);
end $$;
-- All readers/writers in the existing engine execute as a role without BYPASSRLS.
alter function public.inventario_operar_interno(uuid,text,jsonb) owner to stockmind_inventory_executor;
alter function public.inventario_ubicacion(uuid,uuid,numeric) owner to stockmind_inventory_executor;
alter function public.inventario_evento(text,uuid,uuid,uuid,numeric,numeric,uuid) owner to stockmind_inventory_executor;
alter function public.inventario_mover(uuid,numeric,uuid,text,text,uuid,numeric) owner to stockmind_inventory_executor;
grant execute on function public.inventario_operar_interno(uuid,text,jsonb),public.inventario_ubicacion(uuid,uuid,numeric),public.inventario_evento(text,uuid,uuid,uuid,numeric,numeric,uuid),public.inventario_mover(uuid,numeric,uuid,text,text,uuid,numeric) to stockmind_inventory_executor;
create function public.inventario_operar(p_id uuid,p_accion text,p_datos jsonb,p_empresa_id uuid,p_sucursal_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not public.sm_sede(p_empresa_id,p_sucursal_id,array['inventario']) then raise exception 'Membresía de inventario activa requerida'; end if;
 perform set_config('stockmind.empresa',p_empresa_id::text,true);
 perform set_config('stockmind.sucursal',p_sucursal_id::text,true);
 return public.inventario_operar_interno(p_id,p_accion,p_datos);
end $$;
revoke all on function public.inventario_operar(uuid,text,jsonb,uuid,uuid) from public,anon;
grant execute on function public.inventario_operar(uuid,text,jsonb,uuid,uuid) to authenticated;
revoke all on all functions in schema stockmind_private from public,anon,authenticated;
grant select on public.stock_inventario,public.reposicion_inventario to stockmind_inventory_executor;
-- The existing event writer needs append-only audit privileges, constrained by RLS.
create function stockmind_private.audit_contexto() returns trigger language plpgsql set search_path='' as $$
begin
 if current_user='stockmind_inventory_executor' then
  new.empresa_id:=nullif(current_setting('stockmind.empresa',true),'')::uuid;
  new.actor_usuario_id:=auth.uid();
 end if;
 return new;
end $$;
create trigger sm_audit_context before insert on public.audit_logs for each row execute function stockmind_private.audit_contexto();
grant select,insert on public.audit_logs to stockmind_inventory_executor;
grant usage on sequence public.audit_logs_id_audit_seq to stockmind_inventory_executor;
create policy sm_executor_audit on public.audit_logs to stockmind_inventory_executor using(empresa_id=nullif(current_setting('stockmind.empresa',true),'')::uuid and actor_usuario_id=auth.uid()) with check(empresa_id=nullif(current_setting('stockmind.empresa',true),'')::uuid and actor_usuario_id=auth.uid() and public.inventario_autorizado());
revoke all on all functions in schema stockmind_private from public,anon,authenticated;
create policy sm_inventory_audit_read on public.audit_logs for select to authenticated using(public.sm_inventario(empresa_id) and entidad in ('inventario','estanterias','lotes','lecturas_peso','movimientos_inventario','inventario_operaciones','pedidos_inventario','recepciones','recepcion_lineas','existencias','traslados','traslado_lineas'));
-- Branch-scoped physical locations, also for the executor inside privileged RPCs.
create function public.sm_ubicacion_inventario(e uuid,u uuid) returns boolean language sql stable security definer set search_path='' as $$
 select u is null or exists(select 1 from public.estanterias s where s.id=u and s.empresa_id=e and public.sm_sede(e,s.sucursal_id,array['inventario']))
$$;
create policy sm_inventory_branch on public.estanterias as restrictive to authenticated,stockmind_inventory_executor using(public.sm_sede(empresa_id,sucursal_id,array['inventario'])) with check(public.sm_sede(empresa_id,sucursal_id,array['inventario']));
create policy sm_inventory_branch on public.existencias as restrictive to authenticated,stockmind_inventory_executor using(public.sm_ubicacion_inventario(empresa_id,ubicacion_id)) with check(public.sm_ubicacion_inventario(empresa_id,ubicacion_id));
commit;
