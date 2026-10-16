-- Read-only inspection on the real Supabase project, before applying migrations.
select schemaname,tablename,policyname,roles,cmd,qual,with_check from pg_policies
where schemaname='public' order by tablename,policyname;
select ns.nspname,cl.relname,t.tgname,pg_get_triggerdef(t.oid),p.oid::regprocedure,pg_get_functiondef(p.oid)
from pg_trigger t join pg_class cl on cl.oid=t.tgrelid join pg_namespace ns on ns.oid=cl.relnamespace join pg_proc p on p.oid=t.tgfoid
where not t.tgisinternal and ns.nspname in ('public','auth') order by ns.nspname,cl.relname,t.tgname;
select p.oid::regprocedure,p.prosecdef,p.proconfig,p.proacl,pg_get_functiondef(p.oid)
from pg_proc p join pg_namespace ns on ns.oid=p.pronamespace
where ns.nspname='public' and p.prokind='f' order by p.proname;
select conrelid::regclass,conname,convalidated,pg_get_constraintdef(oid) from pg_constraint where connamespace='public'::regnamespace order by conrelid::regclass::text;
select column_name,column_default,is_identity,is_generated,generation_expression from information_schema.columns where table_schema='public' and table_name='empresa';
select id,codigo,nombre,tipo,(select count(*) from public.sucursales s where s.empresa_id=e.id) sedes from public.empresa e;
select u.id,u.email,u.email_confirmed_at,m.empresa_id,m.rol,m.is_active from auth.users u left join public.usuarios_empresa m on m.usuario_id=u.id where lower(u.email)='test@mail.com';
-- Legacy assignment queue. Counts only; do not infer ownership from names or order.
select 'pacientes' tabla,count(*) sin_empresa from public.pacientes where empresa_id is null
union all select 'consultas',count(*) from public.consultas where empresa_id is null
union all select 'citas',count(*) from public.citas where empresa_id is null
union all select 'inventario',count(*) from public.inventario where empresa_id is null
union all select 'estanterias',count(*) from public.estanterias where empresa_id is null
union all select 'lotes',count(*) from public.lotes where empresa_id is null;
select 'consultas' tabla,count(*) sin_sede_o_medico from public.consultas where sucursal_id is null or medico_usuario_id is null
union all select 'citas',count(*) from public.citas where sucursal_id is null or medico_usuario_id is null;
select empresa_id,dpi,count(*) from public.pacientes where nullif(btrim(dpi),'') is not null group by empresa_id,dpi having count(*)>1;
