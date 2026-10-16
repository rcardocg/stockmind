-- ARCHIVADO: NO EJECUTAR. La fase actual usa 01_base_organization.sql y 02_base_qr_query.sql.
-- StockMind: instalación inicial de las tres migraciones existentes.
-- Generado desde database/migrations; no editar ni ejecutar por fragmentos.
-- SOLO para una base sin estas migraciones. Respaldar y probar en una copia.
-- Ejecutar el archivo COMPLETO una sola vez, como postgres, en SQL Editor.
-- No ejecutar los fixtures de database/tests en Supabase.
-- No crea usuarios ni asigna datos históricos; modifica permisos y RLS.
-- Si cualquier sentencia falla, PostgreSQL revierte TODO este archivo.
begin;
set local lock_timeout = '10s';
set local statement_timeout = '120s';
do $$
begin
 if exists(select 1 from information_schema.columns where table_schema='public' and
   (table_name='inventario' and column_name='tipo'
    or table_name='empresa' and column_name='qr_tipos'
    or table_name='pacientes' and column_name='creado_por'))
   or to_regclass('public.existencias') is not null
   or to_regclass('public.inventario_operaciones') is not null
   or to_regclass('public.invitaciones_personal') is not null
   or to_regprocedure('public.organizacion_operar(text,jsonb)') is not null
   or to_regprocedure('public.crear_empresa_con_qr(jsonb,text[])') is not null then
  raise exception 'Instalación previa o parcial detectada. No repetir: revisar catálogo y preparar corrección puntual.';
 end if;
end $$;

-- ORIGEN: database/migrations/20261011_inventory_flow.sql
-- StockMind: additive migration against db.md (2026-10-11).
-- Apply once, in a transaction; legacy rows are preserved, never assigned quantities.
alter table public.inventario
  add column tipo text not null default 'pendiente_revision'
    check (tipo in ('pendiente_revision','medicamento','insumo_vencimiento','consumible','equipo')),
  add column requiere_lote boolean not null default false,
  add column requiere_vencimiento boolean not null default false,
  add column seguimiento_individual boolean not null default false,
  add column unidad_base text not null default 'unidad',
  add column condiciones text[] not null default '{}',
  add column espacio_unitario numeric check (espacio_unitario > 0),
  add column dias_alerta integer not null default 30 check (dias_alerta >= 0),
  add column dias_reposicion integer not null default 0 check (dias_reposicion >= 0),
  add column stock_seguridad numeric not null default 0 check (stock_seguridad >= 0),
  add column stock_maximo numeric check (stock_maximo >= stock_seguridad),
  add column cobertura_dias integer not null default 30 check (cobertura_dias > 0),
  add column criticidad integer not null default 1 check (criticidad between 1 and 5),
  add constraint medicamento_requisitos check (tipo <> 'medicamento' or (requiere_lote and requiere_vencimiento)),
  add constraint insumo_requisitos check (tipo <> 'insumo_vencimiento' or requiere_vencimiento),
  add constraint consumible_requisitos check (tipo <> 'consumible' or not requiere_vencimiento),
  add constraint unidad_no_vacia check (length(trim(unidad_base)) > 0),
  add constraint equipo_requisitos check (tipo <> 'equipo' or (seguimiento_individual and not requiere_vencimiento));
alter table public.estanterias
  add column condiciones text[] not null default '{}',
  add column capacidad numeric check (capacidad > 0);
alter table public.lotes add column revision_pendiente boolean not null default true,
  add column bloqueado boolean not null default false;
-- These old columns remain for historical evidence; location is now on existencias.
comment on column public.lotes.id_estanteria is 'Ubicación histórica; usar existencias para ubicación actual.';
comment on column public.lotes.fecha_ingreso is 'Fecha histórica; cada recepción tiene su propia fecha.';
alter table public.audit_logs add column actor_auth_id uuid, add column operacion_id uuid;

create table public.inventario_operaciones (
 id uuid primary key, actor uuid not null, accion text not null, payload jsonb not null,
 resultado jsonb, creado_en timestamptz not null default now()
);
create table public.pedidos_inventario (
 id uuid primary key default gen_random_uuid(), producto_id uuid not null references public.inventario(id),
 proveedor text not null, cantidad numeric not null check(cantidad > 0),
 recibido numeric not null default 0 check(recibido between 0 and cantidad),
 estado text not null default 'confirmado' check(estado in ('confirmado','cerrado','cancelado')),
 llegada_estimada date, creado_por uuid not null
);
create table public.recepciones (
 id uuid primary key default gen_random_uuid(), proveedor text, fecha timestamptz,
 pedido_id uuid references public.pedidos_inventario(id), motivo text,
 estado text not null default 'borrador' check(estado in ('borrador','validada')),
 creado_por uuid not null, creado_en timestamptz not null default now()
);
create table public.recepcion_lineas (
 id uuid primary key default gen_random_uuid(), recepcion_id uuid not null references public.recepciones(id),
 producto_id uuid not null references public.inventario(id), cantidad numeric check(cantidad > 0),
 unidad text, factor numeric check(factor > 0), costo_unitario numeric check(costo_unitario >= 0),
 lote_id uuid references public.lotes(id), numero_lote text, vencimiento timestamptz,
 identificador text unique, serie text, responsable text, condicion text,
 mantenimiento date, calibracion date, revision date,
 ubicacion_id uuid references public.estanterias(id),
 costo_compartido numeric not null default 0 check(costo_compartido >= 0),
 base_costo text check(base_costo in ('peso','volumen','espacio')), peso_base numeric check(peso_base > 0)
);
create table public.existencias (
 id uuid primary key default gen_random_uuid(), linea_id uuid not null references public.recepcion_lineas(id),
 ubicacion_id uuid references public.estanterias(id),
 estado text not null check(estado in ('disponible','reservado','cuarentena','bloqueado','transito','asignado')),
 cantidad numeric not null check(cantidad >= 0), costo_unitario numeric not null check(costo_unitario >= 0)
);
create table public.traslados (
 id uuid primary key default gen_random_uuid(), producto_id uuid not null references public.inventario(id),
 origen_id uuid not null references public.estanterias(id), destino_id uuid not null references public.estanterias(id),
 cantidad numeric not null check(cantidad > 0), existencia_id uuid references public.existencias(id),
 estado text not null default 'borrador' check(estado in ('borrador','transito','parcial','recibido','cancelado','resuelto')),
 motivo text not null, motivo_fefo text, transporte text, embalaje text, refrigeracion text,
 costo numeric not null default 0 check(costo >= 0), base_costo text check(base_costo in ('peso','volumen','espacio')),
 creado_por uuid not null, creado_en timestamptz not null default now(), check(origen_id <> destino_id)
);
create table public.traslado_lineas (
 id uuid primary key default gen_random_uuid(), traslado_id uuid not null references public.traslados(id),
 origen_existencia_id uuid not null references public.existencias(id),
 transito_existencia_id uuid not null references public.existencias(id),
 enviado numeric not null check(enviado > 0), recibido numeric not null default 0 check(recibido >= 0),
 diferencia numeric not null default 0 check(diferencia >= 0), resolucion text,
 check(recibido + diferencia <= enviado)
);
-- Reuse the existing movement history, including old requests with unknown quantities.
alter table public.movimientos_inventario
 alter column lote_id drop not null, alter column origen_id drop not null, alter column destino_id drop not null,
 add column tipo text, add column cantidad numeric check(cantidad > 0),
 add column existencia_origen_id uuid references public.existencias(id),
 add column existencia_destino_id uuid references public.existencias(id),
 add column linea_id uuid references public.recepcion_lineas(id),
 add column traslado_id uuid references public.traslados(id),
 add column operacion_id uuid references public.inventario_operaciones(id),
 add column audit_id bigint references public.audit_logs(id_audit),
 add column movimiento_referencia_id uuid references public.movimientos_inventario(id),
 add column costo_unitario numeric, add column revision_pendiente boolean not null default true;
create unique index lotes_confirmados_unicos on public.lotes(id_producto,numero_lote) where not revision_pendiente;
create index existencias_linea_idx on public.existencias(linea_id);
create index movimientos_linea_fecha_idx on public.movimientos_inventario(linea_id, solicitado_en);
create index recepcion_producto_idx on public.recepcion_lineas(producto_id);

-- app_metadata is server-owned; never trust editable user_metadata.
create function public.inventario_autorizado() returns boolean language sql stable security definer
 set search_path = pg_catalog, public as $$
 select auth.uid() is not null and upper(coalesce(auth.jwt()->'app_metadata'->>'role','')) in ('ADMIN','WAREHOUSE')
$$;
create function public.inventario_auditar() returns trigger language plpgsql security definer
 set search_path = pg_catalog, public as $$
begin
 insert into public.audit_logs(created_at,accion,entidad,entidad_id,valor_anterior,valor_nuevo,descripcion,actor_auth_id,operacion_id)
 values(now(),TG_OP,TG_TABLE_NAME,coalesce(new.id,old.id),
 case when TG_OP <> 'INSERT' then to_jsonb(old) end,
 case when TG_OP <> 'DELETE' then to_jsonb(new) end,
 current_setting('stockmind.motivo',true), auth.uid(),nullif(current_setting('stockmind.operacion',true),'')::uuid);
 return coalesce(new,old);
end $$;
create function public.inventario_proteger_audit() returns trigger language plpgsql as $$
begin
 if TG_OP<>'INSERT' and old.operacion_id is not null then raise exception 'Auditoría de inventario inmutable'; end if;
 if TG_OP<>'DELETE' and new.operacion_id is not null and current_user in ('authenticated','anon') then raise exception 'Auditoría de inventario solo desde operaciones atómicas'; end if;
 return coalesce(new,old);
end $$;
create trigger proteger_audit_inventario before insert or update or delete on public.audit_logs for each row execute function public.inventario_proteger_audit();
alter table public.audit_logs enable row level security;
create policy inventory_audit_read on public.audit_logs for select to authenticated using (operacion_id is not null and public.inventario_autorizado());
grant select on public.audit_logs to authenticated;

create function public.inventario_inmutable() returns trigger language plpgsql as $$
begin raise exception 'Historial inmutable: registre una operación compensatoria'; end $$;
create trigger movimientos_inmutables before update or delete on public.movimientos_inventario
 for each row execute function public.inventario_inmutable();
create trigger operaciones_inmutables before delete on public.inventario_operaciones
 for each row execute function public.inventario_inmutable();

do $$ declare t text; begin
 foreach t in array array['recepciones','recepcion_lineas','existencias','traslados','traslado_lineas','pedidos_inventario','inventario','estanterias','lotes'] loop
 execute format('create trigger inventario_audit after insert or update or delete on public.%I for each row execute function public.inventario_auditar()',t);
 end loop;
end $$;

create view public.stock_inventario with (security_invoker=true) as
 select e.*, l.producto_id, l.lote_id, l.identificador, l.serie, l.responsable, l.condicion,
 l.mantenimiento, l.calibracion, l.revision, l.numero_lote, l.vencimiento, r.fecha as fecha_recepcion,
 r.id recepcion_id, r.proveedor, r.pedido_id,
 p.unidad_base, p.dias_alerta,
 case when e.estado='disponible' and r.estado='validada' and p.tipo <> 'pendiente_revision'
 and coalesce(p.is_active,false) and coalesce(s.is_active,false) and p.condiciones <@ s.condiciones
 and not coalesce(b.bloqueado,false) and not coalesce(b.revision_pendiente,false)
 and (l.vencimiento is null or l.vencimiento > clock_timestamp()) then e.cantidad else 0 end as disponible,
 (l.vencimiento <= clock_timestamp()) as vencido,
 (l.vencimiento > now() and l.vencimiento <= now() + make_interval(days=>p.dias_alerta)) as alerta_vencimiento
 from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id
 join public.recepciones r on r.id=l.recepcion_id join public.inventario p on p.id=l.producto_id
 left join public.estanterias s on s.id=e.ubicacion_id left join public.lotes b on b.id=l.lote_id;

-- Internal functions: no client execution. All mutations are serialized in the RPC.
create function public.inventario_ubicacion(p_producto uuid,p_ubicacion uuid,p_cantidad numeric) returns void
 language plpgsql set search_path = pg_catalog, public as $$
declare p public.inventario; s public.estanterias; ocupado numeric; desconocido boolean;
begin
 select * into strict p from public.inventario where id=p_producto;
 select * into strict s from public.estanterias where id=p_ubicacion;
 if not coalesce(s.is_active,false) or not (p.condiciones <@ s.condiciones) then
 raise exception 'Ubicación inactiva o incompatible con las condiciones del producto'; end if;
 if s.capacidad is not null then
 if p.espacio_unitario is null then raise exception 'Configure espacio por unidad antes de usar una ubicación con capacidad'; end if;
 select sum(e.cantidad*i.espacio_unitario),bool_or(i.espacio_unitario is null and e.cantidad>0)
 into ocupado,desconocido from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id
 join public.inventario i on i.id=l.producto_id where e.ubicacion_id=s.id and e.estado <> 'transito';
 if coalesce(desconocido,false) or coalesce(ocupado,0)+p_cantidad*p.espacio_unitario > s.capacidad then
 raise exception 'Capacidad insuficiente o pendiente de medir'; end if;
 end if;
end $$;
create function public.inventario_evento(p_tipo text,p_origen uuid,p_destino uuid,p_linea uuid,p_cantidad numeric,p_costo numeric,p_traslado uuid default null)
 returns void language plpgsql set search_path=pg_catalog,public as $$
declare a bigint; l public.recepcion_lineas; op uuid:=current_setting('stockmind.operacion')::uuid;
begin
 select * into strict l from public.recepcion_lineas where id=p_linea;
 insert into public.audit_logs(created_at,accion,entidad,entidad_id,valor_anterior,valor_nuevo,descripcion,actor_auth_id,operacion_id)
 values(now(),p_tipo,'inventario_operaciones',op,
 case when p_origen is not null then jsonb_build_object('existencia',p_origen,'delta',-p_cantidad) end,
 jsonb_build_object('destino',p_destino,'cantidad',p_cantidad),current_setting('stockmind.motivo'),auth.uid(),op)
 returning id_audit into a;
 insert into public.movimientos_inventario(id,lote_id,origen_id,destino_id,estado,solicitado_por,solicitado_en,ejecutado_por,ejecutado_en,motivo,
 tipo,cantidad,existencia_origen_id,existencia_destino_id,linea_id,traslado_id,operacion_id,audit_id,movimiento_referencia_id,costo_unitario,revision_pendiente)
 values(gen_random_uuid(),l.lote_id,(select ubicacion_id from public.existencias where id=p_origen),
 (select ubicacion_id from public.existencias where id=p_destino),'ejecutado',auth.uid(),now(),auth.uid(),now(),current_setting('stockmind.motivo'),
 p_tipo,p_cantidad,p_origen,p_destino,p_linea,p_traslado,op,a,nullif(current_setting('stockmind.referencia',true),'')::uuid,p_costo,false);
end $$;
create function public.inventario_mover(p_origen uuid,p_cantidad numeric,p_ubicacion uuid,p_estado text,p_tipo text,p_traslado uuid default null,p_extra numeric default 0)
 returns uuid language plpgsql set search_path=pg_catalog,public as $$
declare e public.existencias; l public.recepcion_lineas; destino uuid;
begin
 select * into strict e from public.existencias where id=p_origen for update;
 select * into strict l from public.recepcion_lineas where id=e.linea_id;
 if p_tipo in ('venta','consumo','traslado_despacho') and not exists(select 1 from public.stock_inventario where id=e.id and disponible>=p_cantidad) then
 raise exception 'La existencia dejó de estar disponible antes de confirmar la salida'; end if;
 if p_cantidad is null or p_cantidad<=0 or p_cantidad>e.cantidad then raise exception 'Cantidad insuficiente'; end if;
 if l.identificador is not null and p_cantidad <> 1 then raise exception 'Seleccione un equipo individual'; end if;
 update public.existencias set cantidad=cantidad-p_cantidad where id=e.id;
 if p_ubicacion is not null and p_estado <> 'transito' then perform public.inventario_ubicacion(l.producto_id,p_ubicacion,p_cantidad); end if;
 if p_estado is not null then
 insert into public.existencias(linea_id,ubicacion_id,estado,cantidad,costo_unitario)
 values(e.linea_id,p_ubicacion,p_estado,p_cantidad,e.costo_unitario+p_extra) returning id into destino;
 end if;
 perform public.inventario_evento(p_tipo,e.id,destino,e.linea_id,p_cantidad,e.costo_unitario,p_traslado);
 return destino;
end $$;

-- One transaction, idempotency key + exact payload, server actor/time, no client balances.
create function public.inventario_operar(p_id uuid,p_accion text,p_datos jsonb) returns jsonb
 language plpgsql security definer set search_path=pg_catalog,public as $$
declare
 op public.inventario_operaciones; r public.recepciones; l public.recepcion_lineas;
 p public.inventario; t public.traslados; tl public.traslado_lineas; e public.existencias;
 row_data jsonb; result jsonb; rid uuid; lid uuid; eid uuid; did uuid; bid uuid;
 q numeric; restante numeric; tomar numeric; total_base numeric; compartido numeric;
 salida public.movimientos_inventario;
 excepcion text;
 elegido uuid; automatico uuid; antes jsonb; fecha_lote timestamptz;
begin
 if not public.inventario_autorizado() then raise exception 'Se requiere rol ADMIN o WAREHOUSE en app_metadata'; end if;
 if p_id is null or p_accion is null or p_datos is null then raise exception 'Operación incompleta'; end if;
 -- ponytail: global inventory lock; replace with ordered product/location locks if throughput requires it.
 perform pg_advisory_xact_lock(73982111);
 select * into op from public.inventario_operaciones where id=p_id;
 if found then
 if op.actor<>auth.uid() or op.accion<>p_accion or op.payload<>p_datos then raise exception 'Clave de reintento reutilizada con otros datos'; end if;
 return op.resultado;
 end if;
 insert into public.inventario_operaciones(id,actor,accion,payload) values(p_id,auth.uid(),p_accion,p_datos);
 perform set_config('stockmind.operacion',p_id::text,true);
 perform set_config('stockmind.referencia','',true);
 perform set_config('stockmind.motivo',coalesce(nullif(trim(p_datos->>'motivo'),''),p_accion),true);

 if p_accion='guardar_producto' then
 rid:=nullif(p_datos->>'id','')::uuid;
 if rid is null then
 insert into public.inventario(id,sku) values(gen_random_uuid(),p_datos->>'sku') returning id into rid;
 else
 select * into strict p from public.inventario where id=rid;
 -- Reclassification of received stock needs a reviewed migration, not a silent rewrite.
 if exists(select 1 from public.recepcion_lineas l join public.recepciones r on r.id=l.recepcion_id where l.producto_id=rid and r.estado='validada')
 and (p.tipo is distinct from p_datos->>'tipo' or p.unidad_base is distinct from p_datos->>'unidad_base'
 or p.requiere_lote is distinct from (p_datos->>'requiere_lote')::boolean
 or p.requiere_vencimiento is distinct from (p_datos->>'requiere_vencimiento')::boolean
 or p.seguimiento_individual is distinct from (p_datos->>'seguimiento_individual')::boolean) then
 raise exception 'Producto con recepciones validadas: no cambie clasificación, unidad o seguimiento sin revisión de datos'; end if;
 end if;
 if nullif(trim(p_datos->>'sku'),'') is null or exists(select 1 from public.inventario where lower(trim(sku))=lower(trim(p_datos->>'sku')) and id<>rid) then raise exception 'SKU vacío o duplicado'; end if;
 update public.inventario set sku=trim(p_datos->>'sku'),nombre=p_datos->>'nombre',categoria=p_datos->>'categoria',
 tipo=p_datos->>'tipo',requiere_lote=(p_datos->>'requiere_lote')::boolean,requiere_vencimiento=(p_datos->>'requiere_vencimiento')::boolean,
 seguimiento_individual=(p_datos->>'seguimiento_individual')::boolean,unidad_base=p_datos->>'unidad_base',
 condiciones=array(select jsonb_array_elements_text(coalesce(p_datos->'condiciones','[]'))),
 espacio_unitario=(p_datos->>'espacio_unitario')::numeric,dias_alerta=(p_datos->>'dias_alerta')::integer,
 dias_reposicion=(p_datos->>'dias_reposicion')::integer,stock_seguridad=(p_datos->>'stock_seguridad')::numeric,
 stock_maximo=(p_datos->>'stock_maximo')::numeric,cobertura_dias=(p_datos->>'cobertura_dias')::integer,
 criticidad=(p_datos->>'criticidad')::integer,is_active=coalesce((p_datos->>'is_active')::boolean,true) where id=rid;
 for row_data in select distinct jsonb_build_object('ubicacion_id',e.ubicacion_id) from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id
 where l.producto_id=rid and e.cantidad>0 and e.ubicacion_id is not null and e.estado<>'transito' loop
 perform public.inventario_ubicacion(rid,(row_data->>'ubicacion_id')::uuid,0); end loop;
 result:=jsonb_build_object('id',rid);
 elsif p_accion='guardar_ubicacion' then
 rid:=nullif(p_datos->>'id','')::uuid;
 if nullif(trim(p_datos->>'codigo'),'') is null then raise exception 'Código obligatorio'; end if;
 if exists(select 1 from public.estanterias where lower(trim(codigo))=lower(trim(p_datos->>'codigo')) and id is distinct from rid) then raise exception 'Código de ubicación duplicado'; end if;
 if rid is null then insert into public.estanterias(id,codigo) values(gen_random_uuid(),p_datos->>'codigo') returning id into rid; end if;
 update public.estanterias set codigo=p_datos->>'codigo',is_active=coalesce((p_datos->>'is_active')::boolean,true),
 condiciones=array(select jsonb_array_elements_text(coalesce(p_datos->'condiciones','[]'))),capacidad=(p_datos->>'capacidad')::numeric where id=rid;
 if not found then raise exception 'Ubicación inexistente'; end if;
 -- Validate existing contents against any new conditions/capacity.
 for row_data in select distinct jsonb_build_object('producto_id',l.producto_id) from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id where e.ubicacion_id=rid and e.cantidad>0 loop
 perform public.inventario_ubicacion((row_data->>'producto_id')::uuid,rid,0); end loop;
 result:=jsonb_build_object('id',rid);
 elsif p_accion='revisar_lote' then
 select * into strict p from public.inventario where id=(select id_producto from public.lotes where id=(p_datos->>'id')::uuid);
 if p.tipo='pendiente_revision' or nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Clasifique producto y registre motivo de revisión'; end if;
 if exists(select 1 from public.recepcion_lineas where lote_id=(p_datos->>'id')::uuid) then raise exception 'Lote ya utilizado: no se reescribe su identidad'; end if;
 fecha_lote:=nullif(p_datos->>'vencimiento','')::timestamptz;
 if p.requiere_vencimiento and fecha_lote is null then raise exception 'Vencimiento obligatorio, debe verificarse documentalmente'; end if;
 if p.tipo in ('equipo','consumible') and fecha_lote is not null then raise exception 'Este producto no tiene vencimiento'; end if;
 update public.lotes set fecha_vencimiento=fecha_lote,revision_pendiente=false where id=(p_datos->>'id')::uuid and revision_pendiente;
 if not found then raise exception 'Lote no pendiente de revisión'; end if;
 result:=jsonb_build_object('id',p_datos->>'id');
 elsif p_accion='bloquear_lote' then
 if nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Motivo obligatorio'; end if;
 update public.lotes set bloqueado=coalesce((p_datos->>'bloqueado')::boolean,true) where id=(p_datos->>'id')::uuid;
 if not found then raise exception 'Lote inexistente'; end if;
 result:=jsonb_build_object('id',p_datos->>'id');
 elsif p_accion='guardar_recepcion' then
 rid:=nullif(p_datos->>'id','')::uuid;
 if rid is null then
 insert into public.recepciones(proveedor,fecha,pedido_id,motivo,creado_por)
 values(nullif(trim(p_datos->>'proveedor'),''),nullif(p_datos->>'fecha','')::timestamptz,
 nullif(p_datos->>'pedido_id','')::uuid,nullif(trim(p_datos->>'motivo'),''),auth.uid()) returning id into rid;
 else
 select * into strict r from public.recepciones where id=rid for update;
 if r.estado<>'borrador' then raise exception 'Recepción ya validada'; end if;
 update public.recepciones set proveedor=nullif(trim(p_datos->>'proveedor'),''),fecha=nullif(p_datos->>'fecha','')::timestamptz,
 pedido_id=nullif(p_datos->>'pedido_id','')::uuid,motivo=nullif(trim(p_datos->>'motivo'),'') where id=rid;
 delete from public.recepcion_lineas where recepcion_id=rid;
 end if;
 compartido:=coalesce((p_datos->>'costo_compartido')::numeric,0);
 select sum((v->>'peso_base')::numeric) into total_base from jsonb_array_elements(p_datos->'lineas') v;
 if compartido<0 or (compartido>0 and (total_base is null or total_base<=0 or p_datos->>'base_costo' is null)) then raise exception 'Indique base explícita de costos compartidos'; end if;
 for row_data in select * from jsonb_array_elements(p_datos->'lineas') loop
 if compartido>0 and nullif(row_data->>'peso_base','') is null then raise exception 'Cada línea requiere ponderación de costo'; end if;
 insert into public.recepcion_lineas(recepcion_id,producto_id,cantidad,unidad,factor,costo_unitario,numero_lote,vencimiento,
 identificador,serie,responsable,condicion,mantenimiento,calibracion,revision,ubicacion_id,costo_compartido,base_costo,peso_base)
 values(rid,(row_data->>'producto_id')::uuid,nullif(row_data->>'cantidad','')::numeric,nullif(trim(row_data->>'unidad'),''),
 nullif(row_data->>'factor','')::numeric,nullif(row_data->>'costo_unitario','')::numeric,nullif(trim(row_data->>'numero_lote'),''),
 nullif(row_data->>'vencimiento','')::timestamptz,nullif(trim(row_data->>'identificador'),''),nullif(trim(row_data->>'serie'),''),
 nullif(trim(row_data->>'responsable'),''),nullif(trim(row_data->>'condicion'),''),nullif(row_data->>'mantenimiento','')::date,
 nullif(row_data->>'calibracion','')::date,nullif(row_data->>'revision','')::date,nullif(row_data->>'ubicacion_id','')::uuid,
 case when compartido>0 then round(compartido*(row_data->>'peso_base')::numeric/total_base,12) else 0 end,
 p_datos->>'base_costo',nullif(row_data->>'peso_base','')::numeric);
 end loop;
 if compartido>0 then
 select id into lid from public.recepcion_lineas where recepcion_id=rid order by id desc limit 1;
 update public.recepcion_lineas set costo_compartido=costo_compartido+compartido-(select sum(costo_compartido) from public.recepcion_lineas where recepcion_id=rid) where id=lid;
 end if;
 result:=jsonb_build_object('id',rid,'estado','borrador');

 elsif p_accion='validar_recepcion' then
 rid:=(p_datos->>'id')::uuid;
 select * into strict r from public.recepciones where id=rid for update;
 if r.estado<>'borrador' then raise exception 'Recepción ya validada'; end if;
 if r.proveedor is null or r.fecha is null or r.fecha>now() or (r.pedido_id is null and r.motivo is null) then raise exception 'Faltan proveedor, fecha o motivo de ingreso sin pedido'; end if;
 if not exists(select 1 from public.recepcion_lineas where recepcion_id=rid) then raise exception 'Recepción sin líneas'; end if;
 for l in select * from public.recepcion_lineas where recepcion_id=rid order by id loop
 select * into strict p from public.inventario where id=l.producto_id;
 if p.tipo='pendiente_revision' or not coalesce(p.is_active,false) then raise exception 'Clasifique y active el producto'; end if;
 if l.cantidad is null or l.unidad is null or l.factor is null or l.costo_unitario is null or l.ubicacion_id is null then raise exception 'Faltan cantidad, unidad, conversión, costo o ubicación'; end if;
 if l.unidad=p.unidad_base and l.factor<>1 then raise exception 'La unidad base exige factor 1'; end if;
 if p.requiere_lote and l.numero_lote is null then raise exception 'Lote obligatorio'; end if;
 if p.requiere_vencimiento and l.vencimiento is null then raise exception 'Vencimiento obligatorio'; end if;
 if p.tipo in ('equipo','consumible') and l.vencimiento is not null then raise exception 'Equipos duraderos no requieren vencimiento'; end if;
 if p.seguimiento_individual and (l.identificador is null or l.cantidad*l.factor<>1 or l.responsable is null or l.condicion is null) then raise exception 'Equipo: identificador, cantidad individual, responsable y condición obligatorios'; end if;
 if not p.seguimiento_individual and l.identificador is not null then raise exception 'Configure seguimiento individual del producto'; end if;
 perform public.inventario_ubicacion(p.id,l.ubicacion_id,l.cantidad*l.factor);
 bid:=null;
 if l.numero_lote is not null then
 -- Reuse manufacturer lot, even on subsequent receipts at different costs.
 select id,fecha_vencimiento into bid,fecha_lote from public.lotes
 where id_producto=p.id and numero_lote=l.numero_lote order by revision_pendiente,id limit 1;
 if exists(select 1 from public.lotes where id=bid and revision_pendiente) then raise exception 'Revise el lote histórico antes de validar; no se creará un duplicado'; end if;
 if bid is null then
 insert into public.lotes(id,id_producto,numero_lote,fecha_ingreso,fecha_vencimiento,revision_pendiente)
 values(gen_random_uuid(),p.id,l.numero_lote,r.fecha,l.vencimiento,false) returning id into bid;
 elsif fecha_lote is distinct from l.vencimiento then raise exception 'El lote existente tiene otro vencimiento'; end if;
 end if;
 update public.recepcion_lineas set lote_id=bid where id=l.id;
 insert into public.existencias(linea_id,ubicacion_id,estado,cantidad,costo_unitario)
 values(l.id,l.ubicacion_id,case when l.vencimiento<=clock_timestamp() then 'bloqueado' else 'disponible' end,l.cantidad*l.factor,
 (l.cantidad*l.costo_unitario+l.costo_compartido)/(l.cantidad*l.factor)) returning id into eid;
 perform public.inventario_evento('entrada',null,eid,l.id,l.cantidad*l.factor,(l.cantidad*l.costo_unitario+l.costo_compartido)/(l.cantidad*l.factor));
 if r.pedido_id is not null then
 update public.pedidos_inventario set recibido=recibido+l.cantidad*l.factor,
 estado=case when recibido+l.cantidad*l.factor=cantidad then 'cerrado' else estado end
 where id=r.pedido_id and estado='confirmado' and producto_id=p.id and proveedor=r.proveedor and recibido+l.cantidad*l.factor<=cantidad;
 if not found then raise exception 'Pedido incompatible, cerrado o cantidad excedida'; end if;
 end if;
 end loop;
 update public.recepciones set estado='validada' where id=rid;
 result:=jsonb_build_object('id',rid,'estado','validada');

 elsif p_accion in ('salida','despachar_traslado') then
 if p_accion='despachar_traslado' then
 select * into strict t from public.traslados where id=(p_datos->>'id')::uuid for update;
 if t.estado<>'borrador' then raise exception 'Traslado ya despachado o cancelado'; end if;
 select * into strict p from public.inventario where id=t.producto_id;
 q:=t.cantidad; elegido:=t.existencia_id; excepcion:=coalesce(nullif(trim(p_datos->>'motivo_fefo'),''),t.motivo_fefo);
 perform public.inventario_ubicacion(p.id,t.destino_id,q);
 if cardinality(p.condiciones)>0 and (nullif(trim(t.transporte),'') is null or nullif(trim(t.embalaje),'') is null or nullif(trim(t.refrigeracion),'') is null) then raise exception 'Registre transporte, embalaje y conservación aplicable'; end if;
 else
 select * into strict p from public.inventario where id=(p_datos->>'producto_id')::uuid;
 q:=(p_datos->>'cantidad')::numeric; elegido:=nullif(p_datos->>'existencia_id','')::uuid; excepcion:=nullif(trim(p_datos->>'motivo_fefo'),'');
 if p_datos->>'tipo' is null or p_datos->>'tipo' not in ('venta','consumo','baja','ajuste') then raise exception 'Tipo de salida inválido'; end if;
 if p.tipo='equipo' and p_datos->>'tipo'='consumo' then raise exception 'Un equipo se asigna, no se consume'; end if;
 if p_datos->>'tipo' in ('baja','ajuste') and nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Motivo obligatorio'; end if;
 end if;
 if q is null or q<=0 then raise exception 'Cantidad debe ser positiva'; end if;
 if p_accion='salida' and p_datos->>'tipo' in ('baja','ajuste') and elegido is not null then
 select * into strict e from public.existencias where id=elegido;
 if e.estado='transito' or not exists(select 1 from public.recepcion_lineas where id=e.linea_id and producto_id=p.id)
 or e.ubicacion_id is distinct from (p_datos->>'origen_id')::uuid then raise exception 'Origen inválido para baja o ajuste'; end if;
 perform public.inventario_mover(e.id,q,null,null,p_datos->>'tipo');
 result:=jsonb_build_object('id',p_id,'cantidad',q);
 update public.inventario_operaciones set resultado=result where id=p_id;
 return result;
 end if;
 if p.seguimiento_individual and (elegido is null or q<>1) then raise exception 'Seleccione una existencia individual'; end if;
 select s.id into automatico from public.stock_inventario s
 where s.producto_id=p.id and s.disponible>0 and s.ubicacion_id=case when p_accion='salida' then (p_datos->>'origen_id')::uuid else t.origen_id end
 order by case when p.requiere_vencimiento then s.vencimiento end nulls last,s.fecha_recepcion,s.linea_id,s.id limit 1;
 if elegido is not null and elegido is distinct from automatico and not p.seguimiento_individual and excepcion is null then raise exception 'Excepción FEFO/FIFO requiere motivo'; end if;
 if elegido is not null and excepcion is not null then
 perform set_config('stockmind.motivo',current_setting('stockmind.motivo')||' | Excepción: '||excepcion,true); end if;
 restante:=q;
 for row_data in select to_jsonb(s) from public.stock_inventario s
 where s.producto_id=p.id and s.disponible>0
 and s.ubicacion_id=case when p_accion='salida' then (p_datos->>'origen_id')::uuid else t.origen_id end
 and (elegido is null or s.id=elegido)
 order by case when p.requiere_vencimiento then s.vencimiento end nulls last,s.fecha_recepcion,s.linea_id,s.id loop
 exit when restante=0;
 tomar:=least(restante,(row_data->>'disponible')::numeric);
 eid:=(row_data->>'id')::uuid;
 if p_accion='salida' then
 perform public.inventario_mover(eid,tomar,null,null,p_datos->>'tipo');
 else
 did:=public.inventario_mover(eid,tomar,null,'transito','traslado_despacho',t.id,t.costo/q);
 insert into public.traslado_lineas(traslado_id,origen_existencia_id,transito_existencia_id,enviado) values(t.id,eid,did,tomar);
 end if;
 restante:=restante-tomar;
 end loop;
 if restante>0 then raise exception 'Stock disponible insuficiente; no se despachan vencidos, bloqueados o en cuarentena'; end if;
 if p_accion='despachar_traslado' then update public.traslados set estado='transito' where id=t.id; end if;
 result:=jsonb_build_object('id',coalesce(t.id,p_id),'cantidad',q);

 elsif p_accion='crear_traslado' then
 if nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Motivo obligatorio'; end if;
 insert into public.traslados(producto_id,origen_id,destino_id,cantidad,existencia_id,motivo,motivo_fefo,transporte,embalaje,refrigeracion,costo,base_costo,creado_por)
 values((p_datos->>'producto_id')::uuid,(p_datos->>'origen_id')::uuid,(p_datos->>'destino_id')::uuid,
 (p_datos->>'cantidad')::numeric,nullif(p_datos->>'existencia_id','')::uuid,p_datos->>'motivo',nullif(trim(p_datos->>'motivo_fefo'),''),p_datos->>'transporte',p_datos->>'embalaje',
 p_datos->>'refrigeracion',coalesce((p_datos->>'costo')::numeric,0),p_datos->>'base_costo',auth.uid()) returning id into rid;
 -- All lines in a transfer are the same product: same unit weight/volume/space, so proportional quantity is equivalent.
 if coalesce((p_datos->>'costo')::numeric,0)>0 and p_datos->>'base_costo' is null then raise exception 'Indique base de distribución del transporte'; end if;
 result:=jsonb_build_object('id',rid,'estado','borrador');

 elsif p_accion in ('recibir_traslado','resolver_diferencia','cancelar_traslado') then
 select * into strict t from public.traslados where id=(p_datos->>'id')::uuid for update;
 if t.estado in ('recibido','cancelado','resuelto') then raise exception 'Traslado finalizado'; end if;
 if p_accion='cancelar_traslado' and t.estado='borrador' then
 update public.traslados set estado='cancelado' where id=t.id;
 else
 if t.estado='borrador' then raise exception 'Primero despache el traslado'; end if;
 if p_accion<>'recibir_traslado' and nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Resolución requiere motivo'; end if;
 if p_accion='cancelar_traslado' and exists(select 1 from public.traslado_lineas where traslado_id=t.id and recibido>0) then raise exception 'Traslado parcialmente recibido: resuelva diferencias y cree un retorno separado'; end if;
 restante:=case when p_accion='cancelar_traslado' then t.cantidad else (p_datos->>'cantidad')::numeric end;
 if restante is null or restante<=0 then raise exception 'Cantidad positiva obligatoria'; end if;
 if p_accion='resolver_diferencia' and (p_datos->>'resolucion' is null or p_datos->>'resolucion' not in ('baja','retorno')) then raise exception 'Resolución debe ser baja o retorno'; end if;
 for tl in select * from public.traslado_lineas where traslado_id=t.id order by id loop
 exit when restante=0;
 tomar:=least(restante,tl.enviado-tl.recibido-tl.diferencia);
 if tomar=0 then continue; end if;
 if p_accion='recibir_traslado' then
 select * into strict l from public.recepcion_lineas where id=(select linea_id from public.existencias where id=tl.transito_existencia_id);
 did:=public.inventario_mover(tl.transito_existencia_id,tomar,t.destino_id,
 case when l.vencimiento<=clock_timestamp() or exists(select 1 from public.lotes where id=l.lote_id and bloqueado) then 'bloqueado' else 'disponible' end,'traslado_recepcion',t.id);
 update public.traslado_lineas set recibido=recibido+tomar where id=tl.id;
 else
 did:=public.inventario_mover(tl.transito_existencia_id,tomar,
 case when p_accion='cancelar_traslado' or p_datos->>'resolucion'='retorno' then t.origen_id end,
 case when p_accion='cancelar_traslado' or p_datos->>'resolucion'='retorno' then 'cuarentena' end,'traslado_compensacion',t.id);
 update public.traslado_lineas set diferencia=diferencia+tomar,resolucion=coalesce(p_datos->>'resolucion','cancelacion_retorno') where id=tl.id;
 end if;
 restante:=restante-tomar;
 end loop;
 if restante>0 then raise exception 'Cantidad supera lo pendiente en tránsito'; end if;
 update public.traslados set estado=case
 when p_accion='cancelar_traslado' then 'cancelado'
 when exists(select 1 from public.traslado_lineas where traslado_id=t.id and enviado>recibido+diferencia) then 'parcial'
 when exists(select 1 from public.traslado_lineas where traslado_id=t.id and diferencia>0) then 'resuelto'
 else 'recibido' end where id=t.id;
 end if;
 result:=jsonb_build_object('id',t.id);

 elsif p_accion='actualizar_equipo' then
 select * into strict e from public.existencias where id=(p_datos->>'existencia_id')::uuid;
 select * into strict l from public.recepcion_lineas where id=e.linea_id;
 if l.identificador is null or e.cantidad<>1 or e.estado='transito' or nullif(trim(p_datos->>'motivo'),'') is null
 or nullif(trim(p_datos->>'condicion'),'') is null or nullif(trim(p_datos->>'responsable'),'') is null then raise exception 'Equipo individual, condición, responsable y motivo obligatorios; no actualice durante tránsito'; end if;
 update public.recepcion_lineas set condicion=p_datos->>'condicion',responsable=p_datos->>'responsable',
 mantenimiento=nullif(p_datos->>'mantenimiento','')::date,calibracion=nullif(p_datos->>'calibracion','')::date,revision=nullif(p_datos->>'revision','')::date where id=l.id;
 result:=jsonb_build_object('id',e.id);
 elsif p_accion in ('reservar','liberar_reserva','bloquear','revisar','asignar','devolver_equipo','reubicar') then
 select * into strict e from public.existencias where id=(p_datos->>'existencia_id')::uuid for update;
 select * into strict l from public.recepcion_lineas where id=e.linea_id;
 select * into strict p from public.inventario where id=l.producto_id;
 q:=(p_datos->>'cantidad')::numeric;
 if p_accion in ('reservar','asignar','reubicar') and not exists(select 1 from public.stock_inventario where id=e.id and disponible>=q) then raise exception 'Existencia no disponible'; end if;
 if p_accion='liberar_reserva' and (l.vencimiento<=clock_timestamp() or exists(select 1 from public.lotes where id=l.lote_id and bloqueado)) then raise exception 'No se libera una reserva vencida o bloqueada'; end if;
 if p_accion='liberar_reserva' and e.estado<>'reservado' then raise exception 'Existencia no reservada'; end if;
 if p_accion='asignar' and (not p.seguimiento_individual or nullif(trim(p_datos->>'responsable'),'') is null) then raise exception 'Asignación requiere equipo y responsable'; end if;
 if p_accion='asignar' then update public.recepcion_lineas set responsable=p_datos->>'responsable' where id=l.id; end if;
 if p_accion='devolver_equipo' and e.estado<>'asignado' then raise exception 'Equipo no asignado'; end if;
 if p_accion='revisar' then
 if e.estado not in ('cuarentena','bloqueado') or l.vencimiento<=clock_timestamp() or exists(select 1 from public.lotes where id=l.lote_id and (bloqueado or revision_pendiente)) then raise exception 'No se puede liberar esta existencia'; end if;
 end if;
 if p_accion in ('bloquear','revisar','reubicar') and nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Motivo obligatorio'; end if;
 if e.estado='transito' then raise exception 'Use recepción o resolución del traslado'; end if;
 did:=public.inventario_mover(e.id,q,coalesce(nullif(p_datos->>'destino_id','')::uuid,e.ubicacion_id),
 case p_accion when 'reservar' then 'reservado' when 'bloquear' then 'bloqueado' when 'asignar' then 'asignado'
 when 'devolver_equipo' then 'cuarentena' else 'disponible' end,p_accion);
 result:=jsonb_build_object('id',did);

 elsif p_accion in ('devolucion','ajuste_positivo') then
 select * into strict l from public.recepcion_lineas where id=(p_datos->>'linea_id')::uuid;
 select * into strict r from public.recepciones where id=l.recepcion_id;
 select * into strict p from public.inventario where id=l.producto_id;
 q:=(p_datos->>'cantidad')::numeric;
 if q is null or q<=0 or r.estado<>'validada' or nullif(trim(p_datos->>'motivo'),'') is null then raise exception 'Cantidad, origen validado y motivo obligatorios'; end if;
 if p.seguimiento_individual and (q<>1 or exists(select 1 from public.existencias where linea_id=l.id and cantidad>0)) then raise exception 'Identificador individual ya en inventario'; end if;
 if p_accion='devolucion' then
 select * into strict salida from public.movimientos_inventario where id=(p_datos->>'movimiento_id')::uuid;
 if salida.tipo not in ('venta','consumo') or salida.linea_id<>l.id then raise exception 'Seleccione una venta o consumo de la misma recepción'; end if;
 if q>salida.cantidad-coalesce((select sum(cantidad) from public.movimientos_inventario where movimiento_referencia_id=salida.id and tipo='devolucion'),0) then raise exception 'Devolución supera la salida original'; end if;
 perform set_config('stockmind.referencia',salida.id::text,true);
 select * into strict e from public.existencias where id=salida.existencia_origen_id;
 else
 select * into strict e from public.existencias where id=(p_datos->>'existencia_id')::uuid and linea_id=l.id;
 end if;
 perform public.inventario_ubicacion(p.id,(p_datos->>'destino_id')::uuid,q);
 insert into public.existencias(linea_id,ubicacion_id,estado,cantidad,costo_unitario)
 values(l.id,(p_datos->>'destino_id')::uuid,'cuarentena',q,e.costo_unitario) returning id into eid;
 perform public.inventario_evento(p_accion,null,eid,l.id,q,e.costo_unitario);
 result:=jsonb_build_object('id',eid,'estado','cuarentena');

 elsif p_accion='confirmar_pedido' then
 insert into public.pedidos_inventario(producto_id,proveedor,cantidad,llegada_estimada,creado_por)
 values((p_datos->>'producto_id')::uuid,p_datos->>'proveedor',(p_datos->>'cantidad')::numeric,nullif(p_datos->>'llegada_estimada','')::date,auth.uid()) returning id into rid;
 result:=jsonb_build_object('id',rid);
 elsif p_accion='cancelar_pedido' then
 update public.pedidos_inventario set estado='cancelado' where id=(p_datos->>'id')::uuid and estado='confirmado';
 if not found then raise exception 'Pedido no confirmado'; end if;
 result:=jsonb_build_object('id',p_datos->>'id');
 else raise exception 'Acción desconocida: %',p_accion;
 end if;
 update public.inventario_operaciones set resultado=result where id=p_id;
 return result;
end $$;

-- Demand uses only sales/clinical consumption. Transfers, equipment and adjustments do not contribute.
create view public.reposicion_inventario with (security_invoker=true) as
 with diario as (
 select l.producto_id,date_trunc('day',m.solicitado_en) dia,sum(m.cantidad) cantidad
 from public.movimientos_inventario m join public.recepcion_lineas l on l.id=m.linea_id
 where m.tipo in ('venta','consumo') and m.solicitado_en>=now()-interval '90 days' group by 1,2
 ), demanda as (
 select producto_id,sum(cantidad) salidas_90_dias,sum(cantidad)/90 promedio,count(*)::numeric/90 frecuencia,
 sqrt(greatest(sum(cantidad*cantidad)/90-power(sum(cantidad)/90,2),0)) desviacion
 from diario group by producto_id
 ), cambios as (
 select l.producto_id,m.solicitado_en,
 case when m.tipo in ('entrada','devolucion','ajuste_positivo') then m.cantidad
 when m.tipo in ('venta','consumo','baja','ajuste') or (m.tipo='traslado_compensacion' and m.existencia_destino_id is null) then -m.cantidad else 0 end delta
 from public.movimientos_inventario m join public.recepcion_lineas l on l.id=m.linea_id
 where m.solicitado_en>=now()-interval '90 days'
 ), saldo_promedio as (
 select p.id producto_id,greatest(0,
 coalesce((select sum(e.cantidad) from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id where l.producto_id=p.id),0)
 -coalesce((select sum(c.delta*extract(epoch from(c.solicitado_en-(now()-interval '90 days')))/(90*86400)) from cambios c where c.producto_id=p.id),0)) promedio
 from public.inventario p
 ), stock as (
 select s.producto_id,sum(s.disponible) disponible,
 sum(case when s.vencimiento is null or s.vencimiento>now()+make_interval(days=>p.dias_reposicion) then s.disponible else 0 end) utilizable,
 sum(case when s.estado='reservado' then s.cantidad else 0 end) reservas
 from public.stock_inventario s join public.inventario p on p.id=s.producto_id group by s.producto_id
 ), ocupacion as (
 select e.ubicacion_id,sum(e.cantidad*i.espacio_unitario) usado,
 bool_or(i.espacio_unitario is null and e.cantidad>0) desconocido
 from public.existencias e join public.recepcion_lineas l on l.id=e.linea_id join public.inventario i on i.id=l.producto_id
 where e.estado<>'transito' group by e.ubicacion_id
 ), capacidad as (
 select p.id producto_id,
 case when p.espacio_unitario is null or bool_or(s.capacidad is null or coalesce(o.desconocido,false)) then null
 else sum(greatest(0,s.capacidad-coalesce(o.usado,0))/p.espacio_unitario) end unidades
 from public.inventario p join public.estanterias s on coalesce(s.is_active,false) and p.condiciones <@ s.condiciones
 left join ocupacion o on o.ubicacion_id=s.id group by p.id
 ), pedidos as (
 select producto_id,sum(cantidad-recibido) pendiente from public.pedidos_inventario where estado='confirmado' group by producto_id
 )
 select p.id producto_id,p.tipo,p.unidad_base,coalesce(d.promedio,0) consumo_diario,
 coalesce(d.frecuencia,0) frecuencia,coalesce(d.desviacion,0) variabilidad,
 coalesce(d.salidas_90_dias,0) salidas_90_dias,sp.promedio stock_promedio_90_dias,
 case when p.tipo in ('equipo','pendiente_revision') then null else coalesce(d.salidas_90_dias,0)/nullif(sp.promedio,0) end rotacion_90_dias,
 coalesce(s.disponible,0) disponible,coalesce(s.utilizable,0) utilizable,coalesce(s.reservas,0) reservas,
 coalesce(o.pendiente,0) pedidos_confirmados,
 coalesce(d.promedio,0)*p.dias_reposicion+p.stock_seguridad punto_pedido,
 -- Reservations are already absent from utilizable; never subtract twice.
 case when p.tipo in ('equipo','pendiente_revision') or c.unidades is null then null
 when coalesce(s.utilizable,0)+coalesce(o.pendiente,0)>coalesce(d.promedio,0)*p.dias_reposicion+p.stock_seguridad then 0
 else least(greatest(0,c.unidades-coalesce(o.pendiente,0)),greatest(0,least(coalesce(p.stock_maximo,coalesce(d.promedio,0)*p.cobertura_dias+p.stock_seguridad),
 coalesce(d.promedio,0)*p.cobertura_dias+p.stock_seguridad)-coalesce(s.utilizable,0)-coalesce(o.pendiente,0))) end recomendacion_previa,
 c.unidades capacidad_disponible,
 case when p.tipo in ('equipo','pendiente_revision') then null else
 p.criticidad*(1+coalesce(d.frecuencia,0))*(1+coalesce(d.promedio,0))*(1+coalesce(d.desviacion/nullif(d.promedio,0),0))*(1+p.dias_reposicion) end prioridad,
 'Validar capacidad y vida útil del lote ofertado antes de confirmar pedido'::text revision_requerida
 from public.inventario p left join demanda d on d.producto_id=p.id
 left join stock s on s.producto_id=p.id left join pedidos o on o.producto_id=p.id left join capacidad c on c.producto_id=p.id left join saldo_promedio sp on sp.producto_id=p.id;

-- No direct stock/history writes, even if older permissive policies existed.
do $$ declare t text; pol record; begin
 foreach t in array array['inventario_operaciones','pedidos_inventario','recepciones','recepcion_lineas','existencias','traslados','traslado_lineas','movimientos_inventario','lotes'] loop
 execute format('alter table public.%I enable row level security',t);
 for pol in select policyname from pg_policies where schemaname='public' and tablename=t loop
 execute format('drop policy %I on public.%I',pol.policyname,t); end loop;
 execute format('create policy inventory_read on public.%I for select to authenticated using (public.inventario_autorizado())',t);
 execute format('revoke all on public.%I from anon,authenticated',t);
 execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
-- Prevent catalog deletion from erasing lineage; configure/disable products instead.
revoke insert,update,delete on public.inventario, public.estanterias from anon,authenticated;
-- Catalog and locations are readable only by inventory roles, even with old permissive policies.
do $$ declare t text; pol record; begin
 foreach t in array array['inventario','estanterias'] loop
 execute format('alter table public.%I enable row level security',t);
 for pol in select policyname from pg_policies where schemaname='public' and tablename=t loop
 execute format('drop policy %I on public.%I',pol.policyname,t); end loop;
 execute format('create policy inventory_read on public.%I for select to authenticated using (public.inventario_autorizado())',t);
 execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
grant select on public.stock_inventario,public.reposicion_inventario to authenticated;
revoke all on function public.inventario_operar(uuid,text,jsonb) from public,anon;
grant execute on function public.inventario_operar(uuid,text,jsonb) to authenticated;
revoke all on function public.inventario_ubicacion(uuid,uuid,numeric),
 public.inventario_evento(text,uuid,uuid,uuid,numeric,numeric,uuid),
 public.inventario_mover(uuid,numeric,uuid,text,text,uuid,numeric), public.inventario_auditar(),public.inventario_proteger_audit(),public.inventario_inmutable() from public,anon,authenticated;

-- ORIGEN: database/migrations/20261015_organization_care.sql
-- Requires the existing organization schema and 20261011_inventory_flow.sql.
-- No historical row is assigned, deleted or given an inferred doctor.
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

-- ORIGEN: database/migrations/20261016_inventory_qr.sql
-- Additive QR preferences and authorized lookups. Apply after organization_care.
-- Existing IDs remain the QR association; no duplicate registry or stock engine.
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

-- La notificación se entrega únicamente después del COMMIT exitoso.
notify pgrst, 'reload schema';
commit;
