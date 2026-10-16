-- Ejecutar completo DESPUÉS de 01_base_organization.sql. Consulta sin modificar stock.
begin;
create function public.consultar_qr(p_empresa_id uuid,p_sucursal_id uuid,p_tipo text,p_id uuid,p_generar boolean default false)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare registro jsonb; productos jsonb; ubicaciones jsonb; lotes jsonb; tipos text[];
begin
 if p_sucursal_id is null or not public.stockmind_acceso(p_empresa_id,p_sucursal_id)
 then raise exception 'Sucursal no autorizada para consultar QR'; end if;
 select coalesce(qr_tipos,'{}'::text[]) into strict tipos from public.empresa where id=p_empresa_id;
 if p_generar and not(p_tipo=any(tipos)) then raise exception 'Tipo QR no habilitado'; end if;
 case p_tipo
 when 'producto' then select to_jsonb(p) into registro from public.inventario p
  where p.id=p_id and p.empresa_id=p_empresa_id and p.is_active;
 when 'lote' then select to_jsonb(l) into registro from public.lotes l join public.inventario p
  on p.id=l.id_producto and p.empresa_id=p_empresa_id and p.is_active
  where l.id=p_id and l.empresa_id=p_empresa_id and (l.id_estanteria is null or exists(
   select 1 from public.estanterias u where u.id=l.id_estanteria and u.empresa_id=p_empresa_id
   and u.sucursal_id=p_sucursal_id));
 when 'estanteria' then select to_jsonb(u) into registro from public.estanterias u
  where u.id=p_id and u.empresa_id=p_empresa_id and u.sucursal_id=p_sucursal_id and u.is_active;
 else raise exception 'Tipo QR inválido';
 end case;
 if registro is null then raise exception 'QR no disponible en esta organización o sucursal'; end if;
 select coalesce(jsonb_agg(to_jsonb(l)),'[]') into lotes from public.lotes l
 join public.inventario p on p.id=l.id_producto and p.empresa_id=p_empresa_id and p.is_active
 where l.empresa_id=p_empresa_id and (l.id_estanteria is null or exists(select 1 from public.estanterias u
  where u.id=l.id_estanteria and u.empresa_id=p_empresa_id and u.sucursal_id=p_sucursal_id))
 and case p_tipo when 'producto' then l.id_producto=p_id when 'lote' then l.id=p_id else l.id_estanteria=p_id end;
 select coalesce(jsonb_agg(to_jsonb(p)),'[]') into productos from public.inventario p
 where p.empresa_id=p_empresa_id and p.is_active and (p_tipo='producto' and p.id=p_id
 or p.id in(select (x->>'id_producto')::uuid from jsonb_array_elements(lotes) x));
 select coalesce(jsonb_agg(to_jsonb(u)),'[]') into ubicaciones from public.estanterias u
 where u.empresa_id=p_empresa_id and u.sucursal_id=p_sucursal_id and (p_tipo='estanteria' and u.id=p_id
 or u.id in(select (x->>'id_estanteria')::uuid from jsonb_array_elements(lotes) x));
 return jsonb_build_object('registro',registro,'productos',productos,'estanterias',ubicaciones,
  'lotes',lotes,'qr_tipos',tipos,'existencias','[]'::jsonb,'solo_consulta',true);
end $$;
revoke all on function public.consultar_qr(uuid,uuid,text,uuid,boolean) from public,anon;
grant execute on function public.consultar_qr(uuid,uuid,text,uuid,boolean) to authenticated;
notify pgrst,'reload schema';
commit;
