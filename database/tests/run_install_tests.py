"""Checks the installation bundle on disposable local PostgreSQL, never Supabase/.env."""
import os
from pathlib import Path
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[2]
BASE = ['psql', '-X', '-q', '-h', '/tmp', '-p',
        os.environ.get('STOCKMIND_TEST_PORT', '55440'), '-U', 'stockmind',
        '-v', 'ON_ERROR_STOP=1']


def sql(database, query, fail=False):
    result = subprocess.run(BASE + ['-d', database, '-Atc', query],
                            text=True, capture_output=True, cwd=ROOT)
    assert (result.returncode != 0) if fail else (result.returncode == 0), result.stderr
    return result.stdout.strip()


bundle = (ROOT / 'database/operations/install_missing_stockmind.sql').read_text()
for failure in [False, True]:
    database = 'stockmind_install_' + uuid.uuid4().hex
    sql('postgres', 'create database ' + database)
    try:
        fixture = subprocess.run(BASE + ['-d', database, '-f',
            'database/tests/organization_fixture.sql'],
            text=True, capture_output=True, cwd=ROOT)
        assert fixture.returncode == 0, fixture.stderr
        before = sql(database, "select (select count(*) from inventario),"
            "(select count(*) from lotes),(select count(*) from empresa),"
            "(select count(*) from pacientes),(select count(*) from auth.users)")
        installation = bundle
        if failure:
            installation = installation.replace("notify pgrst, 'reload schema';",
                "do $$ begin raise exception 'Fallo final simulado'; end $$;")
        sql(database, installation, fail=failure)
        assert before == sql(database, "select (select count(*) from inventario),"
            "(select count(*) from lotes),(select count(*) from empresa),"
            "(select count(*) from pacientes),(select count(*) from auth.users)")
        assert sql(database, 'select count(*) from usuarios_empresa') == '0'
        assert sql(database, 'select count(*) from pacientes where empresa_id is null') == '1'
        if failure:
            assert sql(database, "select to_regclass('public.existencias') is null") == 't'
            assert sql(database, "select count(*) from information_schema.columns where "
                "table_schema='public' and table_name='inventario' and column_name='tipo'") == '0'
            print('PASS: fallo final revierte todas las migraciones y conserva datos')
        else:
            assert sql(database, "select proargnames::text from pg_proc where "
                "oid='public.crear_empresa_con_qr(jsonb,text[])'::regprocedure") == '{p_datos,p_tipos}'
            assert sql(database, "select relrowsecurity from pg_class where "
                "oid='public.invitaciones_personal'::regclass") == 't'
            sql(database, bundle, fail=True)
            assert sql(database, 'select count(*) from existencias') == '0'
            print('PASS: instalación, firma exacta, RLS, historial y rechazo de repetición')
    finally:
        sql('postgres', 'drop database ' + database + ' with (force)')
