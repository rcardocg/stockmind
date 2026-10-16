-- Ejecutar completo como postgres. Solo base actual; no ejecutar la instalación grande.
-- Añade una columna y funciones. No crea tablas/roles ni modifica políticas o datos históricos.
begin;
-- Empresas existentes quedan sin preferencia hasta que su administrador la elija.
alter table public.empresa add column if not exists qr_tipos text[] check(qr_tipos is null or
 (cardinality(qr_tipos) between 1 and 3 and qr_tipos <@ array['producto','lote','estanteria']
  and array_position(qr_tipos,null) is null));

create function public.stockmind_acceso(p_empresa uuid,p_sucursal uuid default null,p_admin boolean default false)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from auth.users u join public.usuarios_empresa m on m.usuario_id=u.id
 join public.empresa e on e.id=m.empresa_id where u.id=auth.uid() and u.email_confirmed_at is not null
 and e.id=p_empresa and e.is_active and m.is_active and (not p_admin or m.rol='administrador')
 and (p_sucursal is null or exists(select 1 from public.sucursales s where s.id=p_sucursal
 and s.empresa_id=e.id and s.is_active and (m.rol='administrador' or exists(
 select 1 from public.usuarios_sucursales b where b.empresa_id=e.id and b.sucursal_id=s.id
 and b.usuario_id=u.id and b.is_active and b.rol='inventario')))))
$$;

create function public.organizacion_operar(p_accion text,p_datos jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $$
declare e uuid:=(p_datos->>'empresa_id')::uuid; s uuid:=(p_datos->>'sucursal_id')::uuid;
 empresa public.empresa; sede public.sucursales; tipos text[]; anterior jsonb;
begin
 if not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null)
 then raise exception 'Inicie sesión con correo confirmado'; end if;
 if p_accion='consultar' then
  return jsonb_build_object('solo_consulta',true,'invitaciones_habilitadas',false,
   'empresas',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.empresa x
    where public.stockmind_acceso(x.id)),
   'membresias',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.usuarios_empresa x
    where x.usuario_id=auth.uid()),
   'sucursales',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.sucursales x
    where public.stockmind_acceso(x.empresa_id,x.id)),
   'asignaciones',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.usuarios_sucursales x
    where x.usuario_id=auth.uid() and public.stockmind_acceso(x.empresa_id)));
 elsif p_accion='crear_empresa' then
  if nullif(btrim(p_datos->>'nombre'),'') is null then raise exception 'Nombre obligatorio'; end if;
  select array_agg(distinct t order by t) into tipos from jsonb_array_elements_text(p_datos->'qr_tipos') t;
  if tipos is null or cardinality(tipos)=0 or not(tipos <@ array['producto','lote','estanteria'])
  then raise exception 'Seleccione tipos QR válidos'; end if;
  perform pg_advisory_xact_lock(hashtextextended(lower(btrim(p_datos->>'nombre')),0));
  if exists(select 1 from public.empresa where lower(btrim(nombre))=lower(btrim(p_datos->>'nombre')))
  then raise exception 'La empresa ya existe. Actualice sus membresías; no vuelva a registrarla.'; end if;
  insert into public.empresa(nombre,tipo,qr_tipos) values(btrim(p_datos->>'nombre'),p_datos->>'tipo',tipos)
  returning * into empresa;
  insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio)
  values(empresa.id,btrim(p_datos->>'codigo_sucursal'),btrim(p_datos->>'sucursal'),
   p_datos->>'direccion',p_datos->>'departamento',p_datos->>'municipio') returning * into sede;
  insert into public.usuarios_empresa values(empresa.id,auth.uid(),'administrador',true);
  insert into public.usuarios_sucursales values(empresa.id,sede.id,auth.uid(),'administrador_sucursal',true);
  insert into public.audit_logs(accion,entidad,entidad_id,empresa_id,actor_usuario_id,valor_nuevo,descripcion)
  values('CREAR_EMPRESA','empresa',empresa.id,empresa.id,auth.uid(),jsonb_build_object(
   'empresa',to_jsonb(empresa),'sucursal',to_jsonb(sede),'usuario_id',auth.uid(),
   'rol_empresa','administrador','rol_sucursal','administrador_sucursal'),'Alta transaccional de empresa y membresías');
  return jsonb_build_object('empresa',to_jsonb(empresa),'sucursal',to_jsonb(sede));
 elsif p_accion='crear_sucursal' then
  if not public.stockmind_acceso(e,null,true) then raise exception 'Administración de empresa requerida'; end if;
  perform pg_advisory_xact_lock(hashtextextended(e::text||lower(btrim(p_datos->>'codigo')),0));
  if exists(select 1 from public.sucursales where empresa_id=e and lower(btrim(codigo))=lower(btrim(p_datos->>'codigo')))
  then raise exception 'El código de sucursal ya existe'; end if;
  insert into public.sucursales(empresa_id,codigo,nombre,direccion,departamento,municipio)
  values(e,btrim(p_datos->>'codigo'),btrim(p_datos->>'nombre'),p_datos->>'direccion',
   p_datos->>'departamento',p_datos->>'municipio') returning * into sede;
  insert into public.usuarios_sucursales values(e,sede.id,auth.uid(),'administrador_sucursal',true);
  insert into public.audit_logs(accion,entidad,entidad_id,empresa_id,actor_usuario_id,valor_nuevo)
  values('CREAR_SUCURSAL','sucursales',sede.id,e,auth.uid(),to_jsonb(sede));
  return to_jsonb(sede);
 elsif p_accion in ('seleccionar_sucursal','catalogo_qr') then
  if not public.stockmind_acceso(e,s) or s is null then raise exception 'Sucursal no autorizada para consulta de inventario'; end if;
  return jsonb_build_object('productos',(select coalesce(jsonb_agg(to_jsonb(x)),'[]')
   from public.inventario x where x.empresa_id=e),
   'estanterias',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.estanterias x
    where x.empresa_id=e and x.sucursal_id=s),
   'lotes',(select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.lotes x
    join public.inventario p on p.id=x.id_producto and p.empresa_id=e where x.empresa_id=e
    and (x.id_estanteria is null or exists(select 1 from public.estanterias u where u.id=x.id_estanteria
    and u.empresa_id=e and u.sucursal_id=s))),
   'qr_tipos',(select coalesce(qr_tipos,'{}'::text[]) from public.empresa where id=e));
 end if;
 raise exception 'Esta operación requiere una fase adicional: %',p_accion;
end $$;

-- Conserva la firma que ya utiliza Flutter. Todo el alta ocurre en una transacción.
create function public.crear_empresa_con_qr(p_datos jsonb,p_tipos text[]) returns jsonb
language sql security invoker set search_path='' as $$
 select public.organizacion_operar('crear_empresa',p_datos||jsonb_build_object('qr_tipos',p_tipos))
$$;

create function public.configurar_qr(p_empresa_id uuid,p_tipos text[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare anterior text[]; tipos text[];
begin
 if not public.stockmind_acceso(p_empresa_id,null,true) then raise exception 'Administración de empresa requerida'; end if;
 if p_tipos is null or array_position(p_tipos,null) is not null or cardinality(p_tipos)=0
 or not(p_tipos <@ array['producto','lote','estanteria']) then raise exception 'Seleccione tipos QR válidos'; end if;
 select array_agg(distinct t order by t) into tipos from unnest(p_tipos) t;
 select qr_tipos into strict anterior from public.empresa where id=p_empresa_id for update;
 if anterior is distinct from tipos then
  update public.empresa set qr_tipos=tipos where id=p_empresa_id;
  insert into public.audit_logs(accion,entidad,entidad_id,empresa_id,actor_usuario_id,valor_anterior,valor_nuevo)
  values('CONFIGURAR_QR','empresa',p_empresa_id,p_empresa_id,auth.uid(),
   jsonb_build_object('qr_tipos',anterior),jsonb_build_object('qr_tipos',tipos));
 end if;
 return jsonb_build_object('qr_tipos',tipos);
end $$;
revoke all on function public.stockmind_acceso(uuid,uuid,boolean),public.organizacion_operar(text,jsonb),
 public.crear_empresa_con_qr(jsonb,text[]),public.configurar_qr(uuid,text[]) from public,anon;
grant execute on function public.stockmind_acceso(uuid,uuid,boolean),public.organizacion_operar(text,jsonb),
 public.crear_empresa_con_qr(jsonb,text[]),public.configurar_qr(uuid,text[]) to authenticated;
notify pgrst,'reload schema';
commit;
