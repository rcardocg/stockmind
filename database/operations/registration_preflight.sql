-- SOLO LECTURA. SQL Editor del proyecto rbftvirewtzhbiwhwqtu.
-- No crea usuarios, empresas, membresías ni objetos. No modifica RLS/cache.
-- Catálogo PostgreSQL: permite distinguir ausencia real de caché/permisos.
select current_database(), current_user,
 current_setting('pgrst.db_schemas', true) as esquemas_configurados;

select to_regclass('public.invitaciones_personal') as invitaciones,
 to_regprocedure('public.crear_empresa_con_qr(jsonb,text[])') as alta_con_qr,
 to_regprocedure('public.organizacion_operar(text,jsonb)') as motor_organizacion,
 to_regprocedure('public.configurar_qr(uuid,text[])') as configurar_qr,
 to_regprocedure('public.consultar_qr(uuid,uuid,text,uuid,boolean)') as consultar_qr;

-- Incluye otras firmas/esquemas: no basta con encontrar el mismo nombre.
select n.nspname as esquema,p.proname,p.oid::regprocedure as firma,
 p.proargnames as parametros, pg_get_function_identity_arguments(p.oid) as argumentos,
 p.prosecdef as security_definer,p.proconfig,
 has_function_privilege('authenticated',p.oid,'EXECUTE') as ejecutable_authenticated,
 pg_get_functiondef(p.oid) as definicion
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where p.proname in ('crear_empresa_con_qr','organizacion_operar','configurar_qr','consultar_qr')
order by n.nspname,p.proname;

select n.nspname as esquema,c.relname,c.relrowsecurity as rls,
 has_table_privilege('authenticated',c.oid,'SELECT') as lectura_authenticated
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where c.relname='invitaciones_personal';
select column_name,data_type,udt_name from information_schema.columns
where table_schema='public' and table_name in ('invitaciones_personal','empresa')
order by table_name,ordinal_position;
select schemaname,tablename,policyname,roles,cmd,qual,with_check from pg_policies
where schemaname='public' and tablename in
 ('empresa','sucursales','usuarios_empresa','usuarios_sucursales','invitaciones_personal')
order by tablename,policyname;

-- Sustituir SOLO el correo vacío por el correo de la cuenta afectada.
-- Si se deja vacío, no devuelve cuentas. Nunca imprimir tokens/contraseñas.
with cuenta as (
 select id,email,email_confirmed_at,created_at from auth.users
 where lower(email)=lower(nullif('',''))
)
select c.id,c.email,c.email_confirmed_at,c.created_at,
 (select count(*) from public.usuarios_empresa m where m.usuario_id=c.id and m.is_active) membresias_activas,
 (select count(*) from public.usuarios_sucursales s where s.usuario_id=c.id and s.is_active) asignaciones_activas
from cuenta c;
