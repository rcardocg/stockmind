-- Isolated schema fixture matching db.md, never run against production.
do $$ begin if not exists(select 1 from pg_roles where rolname='anon') then create role anon; end if; if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated; end if; end $$;
create schema auth;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}') $$;
create table inventario(id uuid primary key default gen_random_uuid(),sku varchar not null,nombre varchar,categoria text,is_active bool default true);
create table estanterias(id uuid primary key default gen_random_uuid(),codigo varchar,is_active bool default true);
create table lotes(id uuid primary key default gen_random_uuid(),id_producto uuid not null references inventario(id),id_estanteria uuid references estanterias(id),numero_lote text not null,fecha_ingreso timestamptz not null,fecha_vencimiento timestamptz,condiciones_almacenamiento text);
create table audit_logs(id_audit bigint generated always as identity primary key,user_id int,created_at timestamp not null,accion varchar not null,entidad varchar not null,entidad_id uuid,valor_anterior jsonb,valor_nuevo jsonb,descripcion text);
create table movimientos_inventario(id uuid primary key,lote_id uuid not null references lotes(id),origen_id uuid not null references estanterias(id),destino_id uuid not null references estanterias(id),estado text not null,solicitado_por uuid not null,solicitado_en timestamptz not null,autorizado_por uuid,autorizado_en timestamptz,ejecutado_por uuid,ejecutado_en timestamptz,motivo text not null);
insert into inventario(id,sku) values('00000000-0000-0000-0000-000000000001','LEGACY');
insert into lotes(id_producto,numero_lote,fecha_ingreso) values('00000000-0000-0000-0000-000000000001','LEGACY',now());
