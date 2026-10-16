-- SOLO LECTURA. Ejecutar en SQL Editor de Supabase; no aplica migraciones.
-- Un resultado FALTA confirma una dependencia ausente, no autoriza su creación.
with requeridas(nombre) as (values
 ('inventario'), ('lotes'), ('estanterias'), ('audit_logs'),
 ('inventario_operaciones'), ('recepciones'), ('recepcion_lineas'),
 ('existencias'), ('traslados'), ('traslado_lineas'), ('pedidos_inventario'),
 ('stock_inventario'), ('reposicion_inventario'))
select nombre, case when to_regclass('public.' || nombre) is null
 then 'FALTA' else 'EXISTE' end estado from requeridas order by nombre;

with requeridas(tabla, columna) as (values
 ('empresa','qr_tipos'), ('inventario','tipo'), ('inventario','requiere_lote'),
 ('inventario','requiere_vencimiento'), ('inventario','unidad_base'),
 ('inventario','empresa_id'), ('estanterias','empresa_id'),
 ('estanterias','sucursal_id'), ('estanterias','capacidad'),
 ('estanterias','condiciones'), ('lotes','revision_pendiente'),
 ('audit_logs','empresa_id'), ('audit_logs','operacion_id'),
 ('audit_logs','actor_usuario_id'))
select r.*, case when c.column_name is null then 'FALTA' else 'EXISTE' end estado
from requeridas r left join information_schema.columns c
 on c.table_schema='public' and c.table_name=r.tabla and c.column_name=r.columna
order by tabla,columna;

with requeridas(firma) as (values
 ('public.inventario_operar(uuid,text,jsonb,uuid,uuid)'),
 ('public.consultar_qr(uuid,uuid,text,uuid,boolean)'),
 ('public.configurar_qr(uuid,text[])'))
select firma, case when to_regprocedure(firma) is null then 'FALTA'
 else 'EXISTE' end estado from requeridas;

-- Las tablas por sí solas no prueban permisos ni atomicidad.
select tablename,policyname,roles,cmd,qual,with_check from pg_policies
where schemaname='public' and tablename in
 ('inventario','lotes','estanterias','existencias','recepciones','traslados','audit_logs')
order by tablename,policyname;
