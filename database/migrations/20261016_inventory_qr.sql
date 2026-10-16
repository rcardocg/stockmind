-- Additive QR preferences and authorized lookups. Apply after organization_care.
-- Existing IDs remain the QR association; no duplicate registry or stock engine.
begin;
alter table public.empresa add column qr_tipos text[] not null default array['lote','estanteria']::text[]
 check(cardinality(qr_tipos) between 1 and 3 and qr_tipos <@ array['producto','lote','estanteria']::text[]);

create function public.configurar_qr(p_empresa_id uuid,p_tipos text[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare anterior text[]; tipos text[];
begin
 if not public.sm_admin(p_empresa_id) then raise exception 'Administración de empresa requerida'; end if;
 if p_tipos is null or array_position(p_tipos,null) is not null or cardinality(p_tipos)=0
 or not(p_tipos <@ array['producto','lote','estanteria']::text[]) then raise exception 'Seleccione tipos QR válidos'; end if;
 select array_agg(distinct t order by t) into tipos from unnest(p_tipos) t;
 select qr_tipos into strict anterior from public.empresa where id=p_empresa_id for update;
 if anterior is distinct from tipos then
  update public.empresa set qr_tipos=tipos where id=p_empresa_id;
  insert into public.audit_logs(created_at,accion,entidad,entidad_id,valor_anterior,valor_nuevo,descripcion,actor_auth_id,actor_usuario_id,empresa_id)
  values(now(),'CONFIGURAR_QR','empresa',p_empresa_id,jsonb_build_object('qr_tipos',anterior),jsonb_build_object('qr_tipos',tipos),'Preferencia QR de inventario',auth.uid(),auth.uid(),p_empresa_id);
 end if;
 return jsonb_build_object('qr_tipos',tipos);
end $$;

-- Delegate onboarding to the existing transaction, including QR preference atomically.
create function public.crear_empresa_con_qr(p_datos jsonb,p_tipos text[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare resultado jsonb;
begin
 resultado:=public.organizacion_operar('crear_empresa',p_datos);
 resultado:=jsonb_set(resultado,'{empresa,qr_tipos}',public.configurar_qr((resultado->'empresa'->>'id')::uuid,p_tipos)->'qr_tipos');
 return resultado;
end $$;

create function public.consultar_qr(p_empresa_id uuid,p_sucursal_id uuid,p_tipo text,p_id uuid,p_generar boolean default false) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare registro jsonb; posiciones jsonb; productos jsonb; estanterias jsonb; tipos text[];
begin
 if not public.sm_sede(p_empresa_id,p_sucursal_id,array['inventario']) then raise exception 'Membresía de inventario activa requerida'; end if;
 select qr_tipos into strict tipos from public.empresa where id=p_empresa_id and is_active;
 -- Old labels remain readable after changing preferences; new generation follows configuration.
 if p_generar and not(p_tipo=any(tipos)) then raise exception 'Tipo QR no habilitado en esta organización'; end if;
 case p_tipo
 when 'producto' then select to_jsonb(p) into registro from public.inventario p where id=p_id and empresa_id=p_empresa_id and is_active;
 when 'lote' then select to_jsonb(l) into registro from public.lotes l join public.inventario p on p.id=l.id_producto where l.id=p_id and l.empresa_id=p_empresa_id and p.empresa_id=p_empresa_id and p.is_active;
 when 'estanteria' then select to_jsonb(s) into registro from public.estanterias s where id=p_id and empresa_id=p_empresa_id and is_active;
 else raise exception 'Tipo QR desconocido';
 end case;
 if registro is null then raise exception 'QR no disponible en esta organización o sin permiso'; end if;
 select coalesce(jsonb_agg(to_jsonb(s) order by s.id),'[]'::jsonb) into posiciones
 from public.stock_inventario s where s.producto_id in(select p.id from public.inventario p where p.empresa_id=p_empresa_id) and s.cantidad>0 and
 case p_tipo when 'producto' then s.producto_id=p_id when 'lote' then s.lote_id=p_id else s.ubicacion_id=p_id end;
 select coalesce(jsonb_agg(to_jsonb(p) order by p.id),'[]'::jsonb) into productos
 from public.inventario p where p.empresa_id=p_empresa_id and
 (p.id=case p_tipo when 'producto' then p_id when 'lote' then (registro->>'id_producto')::uuid end
 or p.id in(select (x->>'producto_id')::uuid from jsonb_array_elements(posiciones) x));
 select coalesce(jsonb_agg(to_jsonb(s) order by s.id),'[]'::jsonb) into estanterias
 from public.estanterias s where s.empresa_id=p_empresa_id and
 (p_tipo='estanteria' and s.id=p_id or s.id in(select (x->>'ubicacion_id')::uuid from jsonb_array_elements(posiciones) x));
 return jsonb_build_object('registro',registro,'existencias',posiciones,'productos',productos,'estanterias',estanterias,'qr_tipos',tipos);
end $$;
revoke all on function public.configurar_qr(uuid,text[]),public.crear_empresa_con_qr(jsonb,text[]),public.consultar_qr(uuid,uuid,text,uuid,boolean) from public,anon;
grant execute on function public.configurar_qr(uuid,text[]),public.crear_empresa_con_qr(jsonb,text[]),public.consultar_qr(uuid,uuid,text,uuid,boolean) to authenticated;
commit;
