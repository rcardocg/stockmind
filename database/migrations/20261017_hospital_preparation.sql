begin;

alter table public.sucursales
 add column if not exists tipo_sede text not null default 'clinica'
  check(tipo_sede in ('clinica','bodega','mixta')),
 add column if not exists preparada boolean not null default false;

create table public.consulta_plantillas (
 id uuid primary key default gen_random_uuid(),
 codigo text not null,
 nombre text not null,
 version integer not null check(version > 0),
 definicion jsonb not null check(jsonb_typeof(definicion)='object'),
 is_active boolean not null default true,
 creado_en timestamptz not null default now(),
 unique(codigo,version)
);

insert into public.consulta_plantillas(id,codigo,nombre,version,definicion) values
 ('10000000-0000-4000-8000-000000000001','general','Consulta general',1,
  '{"fields":[]}'::jsonb),
 ('10000000-0000-4000-8000-000000000002','ginecologia','Ginecología y obstetricia',1,
  '{"fields":[{"key":"g","label":"G (Gestas)","type":"number"},{"key":"p","label":"P (Partos)","type":"number"},{"key":"a","label":"A (Abortos)","type":"number"},{"key":"c","label":"C (Cesáreas)","type":"number"},{"key":"fpp","label":"Fecha probable de parto","type":"date"},{"key":"ur","label":"UR","type":"text"},{"key":"altura_uterina","label":"Altura uterina (cm)","type":"number"},{"key":"frecuencia_fetal","label":"Frecuencia fetal","type":"number"}]}'::jsonb),
 ('10000000-0000-4000-8000-000000000003','emergencia','Emergencia',1,
  '{"fields":[{"key":"prioridad","label":"Prioridad de triaje","type":"select","required":true,"options":["Rojo","Naranja","Amarillo","Verde","Azul"]},{"key":"notas_triaje","label":"Notas de triaje","type":"multiline"}]}'::jsonb)
on conflict(codigo,version) do nothing;

alter table public.sucursal_especialidades
 add column if not exists plantilla_id uuid references public.consulta_plantillas(id);

alter table public.consultas
 add column if not exists plantilla_id uuid references public.consulta_plantillas(id),
 add column if not exists plantilla_version integer,
 add column if not exists plantilla_snapshot jsonb,
 add constraint consultas_plantilla_consistente check(
  (plantilla_id is null and plantilla_version is null and plantilla_snapshot is null)
  or (plantilla_id is not null and plantilla_version > 0 and jsonb_typeof(plantilla_snapshot)='object')
 );

create or replace function public.sm_miembro(e uuid,u uuid default auth.uid()) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.usuarios_empresa m join public.empresa x on x.id=m.empresa_id where m.empresa_id=e and m.usuario_id=u and m.is_active and x.is_active)
 and (u is distinct from auth.uid() or not coalesce((auth.jwt()->'app_metadata'->>'must_change_password')::boolean,false))
$$;

create function public.preparar_sede(p_empresa_id uuid,p_sucursal_id uuid,p_datos jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare s public.sucursales;
begin
 if not public.sm_admin(p_empresa_id) then raise exception 'Se requiere administrador activo de empresa'; end if;
 if coalesce(btrim(p_datos->>'codigo'),'')='' or coalesce(btrim(p_datos->>'nombre'),'')='' then raise exception 'Código y nombre son obligatorios'; end if;
 if coalesce(p_datos->>'tipo_sede','') not in ('clinica','bodega','mixta') then raise exception 'Tipo de sede inválido'; end if;
 if p_sucursal_id is null then
  insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio,tipo_sede,preparada)
  values(p_empresa_id,btrim(p_datos->>'codigo'),btrim(p_datos->>'nombre'),nullif(btrim(p_datos->>'direccion'),''),nullif(btrim(p_datos->>'departamento'),''),nullif(btrim(p_datos->>'municipio'),''),p_datos->>'tipo_sede',true)
  returning * into s;
  insert into public.usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,is_active)
  values(p_empresa_id,s.id,auth.uid(),'administrador_sucursal',true);
 else
  update public.sucursales set codigo=btrim(p_datos->>'codigo'),nombre=btrim(p_datos->>'nombre'),
   direccion=nullif(btrim(p_datos->>'direccion'),''),departamento=nullif(btrim(p_datos->>'departamento'),''),
   municipio=nullif(btrim(p_datos->>'municipio'),''),tipo_sede=p_datos->>'tipo_sede',preparada=true
  where id=p_sucursal_id and empresa_id=p_empresa_id and is_active returning * into s;
  if s.id is null then raise exception 'Sucursal ajena o inactiva'; end if;
 end if;
 return to_jsonb(s);
end $$;

create function public.configurar_especialidad_sede(p_empresa_id uuid,p_sucursal_id uuid,p_especialidad_id uuid,p_plantilla_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.sucursal_especialidades;
begin
 if not public.sm_admin(p_empresa_id) then raise exception 'Se requiere administrador activo de empresa'; end if;
 if not exists(select 1 from public.consulta_plantillas where id=p_plantilla_id and is_active) then raise exception 'Plantilla no disponible'; end if;
 insert into public.sucursal_especialidades(empresa_id,sucursal_id,especialidad_id,is_active,plantilla_id)
 values(p_empresa_id,p_sucursal_id,p_especialidad_id,true,p_plantilla_id)
 on conflict(empresa_id,sucursal_id,especialidad_id) do update set is_active=true,plantilla_id=excluded.plantilla_id
 returning * into r;
 return to_jsonb(r);
end $$;

create function public.asignar_personal_directo(p_empresa_id uuid,p_usuario_id uuid,p_rol_empresa text,p_asignaciones jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb; esp text;
begin
 if not public.sm_admin(p_empresa_id) then raise exception 'Se requiere administrador activo de empresa'; end if;
 if p_rol_empresa not in ('administrador','miembro') then raise exception 'Rol de empresa inválido'; end if;
 if not exists(select 1 from auth.users where id=p_usuario_id and email_confirmed_at is not null) then raise exception 'Usuario no confirmado'; end if;
 perform stockmind_private.validar_invitacion(p_empresa_id,p_asignaciones);
 insert into public.usuarios_empresa(empresa_id,usuario_id,rol,is_active)
 values(p_empresa_id,p_usuario_id,p_rol_empresa,true)
 on conflict(empresa_id,usuario_id) do update set rol=excluded.rol,is_active=true;
 for x in select value from jsonb_array_elements(p_asignaciones) loop
  insert into public.usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,is_active)
  values(p_empresa_id,(x->>'sucursal_id')::uuid,p_usuario_id,x->>'rol',true)
  on conflict(empresa_id,sucursal_id,usuario_id) do update set rol=excluded.rol,is_active=true;
  for esp in select jsonb_array_elements_text(coalesce(x->'especialidades','[]')) loop
   insert into public.medico_especialidades(empresa_id,sucursal_id,medico_usuario_id,especialidad_id,is_active)
   values(p_empresa_id,(x->>'sucursal_id')::uuid,p_usuario_id,esp::uuid,true)
   on conflict(empresa_id,sucursal_id,medico_usuario_id,especialidad_id) do update set is_active=true;
  end loop;
 end loop;
 return jsonb_build_object('empresa_id',p_empresa_id,'usuario_id',p_usuario_id);
end $$;

create function stockmind_private.consulta_plantilla() returns trigger language plpgsql security definer set search_path='' as $$
declare p public.consulta_plantillas; campo jsonb;
begin
 if TG_OP='UPDATE' then
  if new.plantilla_id is distinct from old.plantilla_id or new.plantilla_version is distinct from old.plantilla_version or new.plantilla_snapshot is distinct from old.plantilla_snapshot then
   raise exception 'La plantilla histórica de la consulta es inmutable';
  end if;
  return new;
 end if;
 select t.* into p from public.sucursal_especialidades se join public.consulta_plantillas t on t.id=se.plantilla_id
 where se.empresa_id=new.empresa_id and se.sucursal_id=new.sucursal_id and se.especialidad_id=new.especialidad_id and se.is_active and t.is_active;
 if p.id is not null then
  if new.plantilla_version is not null and new.plantilla_version<>p.version then raise exception 'La plantilla cambió; recargue el formulario'; end if;
  for campo in select value from jsonb_array_elements(coalesce(p.definicion->'fields','[]')) loop
   if coalesce((campo->>'required')::boolean,false) and
      (not (coalesce(new.datos_adicionales,'{}') ? (campo->>'key')) or nullif(btrim(new.datos_adicionales->>(campo->>'key')),'') is null)
   then raise exception 'Complete el campo requerido: %',campo->>'label'; end if;
  end loop;
  new.plantilla_id:=p.id; new.plantilla_version:=p.version; new.plantilla_snapshot:=p.definicion;
 else
  new.plantilla_id:=null; new.plantilla_version:=null; new.plantilla_snapshot:=null;
 end if;
 return new;
end $$;
create trigger sm_consulta_plantilla before insert or update on public.consultas for each row execute function stockmind_private.consulta_plantilla();

alter table public.consulta_plantillas enable row level security;
revoke all on public.consulta_plantillas from anon,authenticated;
grant select on public.consulta_plantillas to authenticated;
create policy sm_read on public.consulta_plantillas for select to authenticated using(auth.uid() is not null);
revoke all on function public.preparar_sede(uuid,uuid,jsonb),public.configurar_especialidad_sede(uuid,uuid,uuid,uuid),public.asignar_personal_directo(uuid,uuid,text,jsonb) from public,anon;
grant execute on function public.preparar_sede(uuid,uuid,jsonb),public.configurar_especialidad_sede(uuid,uuid,uuid,uuid),public.asignar_personal_directo(uuid,uuid,text,jsonb) to authenticated;
revoke all on function stockmind_private.consulta_plantilla() from public,anon,authenticated;

commit;
