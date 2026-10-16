-- Administrative SQL ONLY. Execute manually after reviewing the chosen IDs.
-- psql -v empresa_id=UUID -v sucursal_id=UUID -f .../assign_test_admin.sql
-- Requires an EXISTING branch in the chosen company. Never creates/duplicates a company.
-- No changes occur without both parameters. Never run from Flutter.
begin;
select set_config('stockmind.admin_empresa', :'empresa_id', true);
select set_config('stockmind.admin_sucursal', :'sucursal_id', true);
do $$ declare e uuid:=current_setting('stockmind.admin_empresa')::uuid;
 s uuid:=current_setting('stockmind.admin_sucursal')::uuid; u uuid;
begin
 select id into strict u from auth.users where lower(email)='test@mail.com' and email_confirmed_at is not null;
 if not exists(select 1 from public.sucursales b join public.empresa x on x.id=b.empresa_id where b.id=s and b.empresa_id=e and b.is_active and x.is_active) then raise exception 'Seleccione una empresa y una sede existentes y activas'; end if;
 -- This is an explicitly administrative operation, never an automatic login assignment.
 -- Set an authenticated actor when the operator has an Auth account; otherwise NULL
 -- accurately identifies a privileged SQL operation, without impersonating the patient doctor.
 insert into public.usuarios_empresa(empresa_id,usuario_id,rol,is_active) values(e,u,'administrador',true) on conflict(empresa_id,usuario_id) do update set rol=excluded.rol,is_active=true;
 insert into public.usuarios_sucursales(empresa_id,sucursal_id,usuario_id,rol,is_active) values(e,s,u,'administrador_sucursal',true) on conflict(empresa_id,sucursal_id,usuario_id) do update set rol=excluded.rol,is_active=true;
end $$;
commit;
