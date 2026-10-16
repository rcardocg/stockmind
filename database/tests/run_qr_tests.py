"""QR integration on a disposable PostgreSQL database; never reads .env/cloud.
Requires local server /tmp:55440 (override STOCKMIND_TEST_PORT).
Also runs the existing organization/inventory security regression suite.
"""
import json
import argparse
import signal
import os
import uuid
from datetime import datetime, timedelta, timezone
import subprocess
import run_organization_tests as db

db.BASE[db.BASE.index('-p')+1] = os.environ.get('STOCKMIND_TEST_PORT', '55440')


def run(with_ui=False):
    db.run()
    db.DB = 'stockmind_qr_' + uuid.uuid4().hex
    original_sql = db.sql
    def sql(query, database=None, fail=False):
        return original_sql(query, db=db.DB if database is None else database, fail=fail)
    db.sql = sql
    q, auth = db.q, db.auth
    sql('create database '+db.DB, 'postgres')
    try:
        for path in ['database/tests/organization_fixture.sql', 'database/migrations/20261011_inventory_flow.sql', 'database/migrations/20261015_organization_care.sql', 'database/migrations/20261016_inventory_qr.sql']:
            r = subprocess.run(db.BASE+['-d',db.DB,'-f',path],text=True,capture_output=True,cwd=db.ROOT)
            assert r.returncode == 0, r.stderr
        admin, worker, outsider = [str(uuid.uuid4()) for _ in range(3)]
        for u in [admin,worker,outsider]: sql(f"insert into auth.users values({q(u)},{q(u+'@test.local')},now())")
        def configure(u,e,types,fail=False):
            return sql(auth(u)+f"select configurar_qr({q(e)},array[{','.join(q(t) for t in types)}]::text[])",fail=fail)
        payload={'nombre':'QR A','tipo':'hospital','sucursal':'Central','codigo_sucursal':'A'}
        a=json.loads(sql(auth(admin)+f"select crear_empresa_con_qr({q(json.dumps(payload))}::jsonb,array['producto','lote','estanteria'])"))
        assert set(a['empresa']['qr_tipos'])=={'producto','lote','estanteria'}
        e,s=a['empresa']['id'],a['sucursal']['id']
        b=json.loads(db.call(outsider,'crear_empresa',{'nombre':'QR B','tipo':'hospital','sucursal':'B','codigo_sucursal':'B'}))
        e2,s2=b['empresa']['id'],b['sucursal']['id']
        for owner,company,branch in [(admin,e,s),(outsider,e2,s2)]:
            inv=db.invite(owner,company,branch,worker+'@test.local','inventario')
            db.call(worker,'aceptar_invitacion',{'id':inv})
        configure(worker,e,['producto'],fail=True)
        configure(admin,e,[],fail=True)
        configure(admin,e,['movimiento'],fail=True)
        # Failed QR configuration rolls the whole onboarding back.
        sql(auth(admin)+f"select crear_empresa_con_qr({q(json.dumps({**payload,'nombre':'QR rollback'}))}::jsonb,array['invalido'])",fail=True)
        assert sql("select count(*) from empresa where nombre='QR rollback'")=='0'
        def op(action,data,key=None,fail=False):
            return sql(auth(worker)+f"select inventario_operar({q(key or str(uuid.uuid4()))},{q(action)},{q(json.dumps(data))}::jsonb,{q(e)},{q(s)})",fail=fail)
        def lookup(kind,rid,company=e,branch=s,generate=False,u=worker,fail=False):
            return sql(auth(u)+f"select consultar_qr({q(company)},{q(branch)},{q(kind)},{q(rid)},{str(generate).lower()})",fail=fail)
        shelves=[json.loads(op('guardar_ubicacion',{'codigo':code,'condiciones':[],'capacidad':20}))['id'] for code in ['ORIGEN','DESTINO']]
        product=json.loads(op('guardar_producto',{'sku':'QR-MED','nombre':'Medicamento QR','tipo':'medicamento','unidad_base':'unidad','condiciones':[],'espacio_unitario':1,'dias_alerta':30,'dias_reposicion':0,'stock_seguridad':0,'cobertura_dias':30,'criticidad':1,'requiere_lote':True,'requiere_vencimiento':True,'seguimiento_individual':False}))['id']
        expiry=(datetime.now(timezone.utc)+timedelta(days=365)).isoformat()
        def receipt(lot,amount=5):
            return json.loads(op('guardar_recepcion',{'proveedor':'Prueba','fecha':datetime.now(timezone.utc).isoformat(),'motivo':'Ingreso QR','lineas':[{'producto_id':product,'cantidad':amount,'unidad':'unidad','factor':1,'costo_unitario':2,'ubicacion_id':shelves[0],'numero_lote':lot,'vencimiento':expiry}]}))['id']
        r=receipt('QR-LOTE');op('validar_recepcion',{'id':r})
        lot=sql(f"select id from lotes where numero_lote='QR-LOTE'")
        before=sql('select count(*) from audit_logs')
        first=lookup('lote',lot,generate=True)
        for _ in range(3): assert lookup('lote',lot,generate=True)==first
        assert sql('select count(*) from audit_logs')==before, 'Reading/generating cannot write'
        info=json.loads(first);existence=info['existencias'][0]['id']
        assert info['existencias'][0]['cantidad']==5
        assert json.loads(lookup('producto',product))['registro']['sku']=='QR-MED'
        assert len(json.loads(lookup('estanteria',shelves[0]))['existencias'])==1
        lookup('producto',product,company=e2,branch=s2,fail=True) # user belongs to both: explicit tenant is still enforced
        lookup('producto',product,u=admin,fail=True) # admin alone is not inventory
        lookup('producto',str(uuid.uuid4()),fail=True)
        configure(admin,e,['producto'])
        lookup('lote',lot,generate=True,fail=True)
        assert json.loads(lookup('lote',lot))['registro']['id']==lot, 'Historical labels remain readable'
        assert sql(f"select qr_tipos::text from empresa where id={q(e2)}")=='{lote,estanteria}'
        configure(admin,e,['producto','lote','estanteria'])
        assert sql(f"select count(*)>0 from audit_logs where accion='CONFIGURAR_QR' and actor_usuario_id={q(admin)} and valor_anterior is not null and valor_nuevo is not null")=='t'
        # Repeated confirmations reuse the operation key; no double subtraction/audit.
        key=str(uuid.uuid4());data={'producto_id':product,'origen_id':shelves[0],'existencia_id':existence,'cantidad':2,'tipo':'consumo','motivo':'Retiro QR'}
        op('salida',data,key);count=sql('select count(*) from movimientos_inventario');op('salida',data,key)
        assert sql('select count(*) from movimientos_inventario')==count
        assert json.loads(lookup('lote',lot))['existencias'][0]['cantidad']==3
        count=sql('select count(*) from audit_logs');op('salida',{**data,'cantidad':100},fail=True)
        assert sql('select count(*) from audit_logs')==count, 'Rejected operations must roll back audit too'
        transfer=json.loads(op('crear_traslado',{'producto_id':product,'origen_id':shelves[0],'destino_id':shelves[1],'existencia_id':existence,'cantidad':1,'motivo':'Traslado QR'}))['id']
        op('despachar_traslado',{'id':transfer});op('recibir_traslado',{'id':transfer,'cantidad':1})
        positions=json.loads(lookup('lote',lot))['existencias']
        assert sum(x['cantidad'] for x in positions)==3
        assert any(x['ubicacion_id']==shelves[1] and x['cantidad']==1 for x in positions)
        assert sql(f"select count(*)>0 from audit_logs where operacion_id={q(key)} and actor_usuario_id={q(worker)} and created_at is not null and valor_anterior is not null and valor_nuevo is not null")=='t'
        assert sql('select min(cantidad)>=0 from existencias')=='t'
        op('guardar_ubicacion',{'id':shelves[0],'codigo':'ORIGEN','is_active':False,'condiciones':[]},fail=True)
        assert sql('select count(*) from inventario where empresa_id is null')=='1'
        if with_ui:
            env={**os.environ,'STOCKMIND_QR_DATABASE':db.DB,'STOCKMIND_QR_ACTOR':worker,'STOCKMIND_QR_COMPANY':e,'STOCKMIND_QR_BRANCH':s,'STOCKMIND_QR_SHELF':shelves[0],'STOCKMIND_TEST_PORT':db.BASE[db.BASE.index('-p')+1]}
            process=subprocess.Popen(['flutter','test','--no-pub','--concurrency=1','test/qr_postgres_flow_test.dart'],env=env,cwd=db.ROOT,start_new_session=True)
            try:
                code=process.wait(timeout=90)
            finally:
                if process.poll() is None:
                    os.killpg(process.pid,signal.SIGTERM)
                    process.wait(timeout=10)
            assert code==0,'Application → PostgreSQL QR workflow failed'
        print('PASS QR: atomic onboarding/preferences, old-label compatibility, persisted identity, tenant/role denials, read-only repeat scans, live content/expiry/location, idempotent withdrawal, transfer, rollback and server audit')
    finally:
        sql('drop database if exists '+db.DB,'postgres')

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--with-ui',action='store_true',help='Opt in to the heavier Flutter/PostgreSQL workflow (90-second limit)')
    run(parser.parse_args().with_ui)
