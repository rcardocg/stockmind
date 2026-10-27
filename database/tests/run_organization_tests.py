"""Isolated PostgreSQL security/integration tests. Never reads .env or cloud data.
Run with the temporary PostgreSQL server on /tmp:55439 (user stockmind).
"""
import json
from pathlib import Path
import subprocess
import uuid
from concurrent.futures import ThreadPoolExecutor

ROOT=Path(__file__).resolve().parents[2]
DB='stockmind_org_'+uuid.uuid4().hex
BASE=['psql','-X','-q','-h','/tmp','-p','55439','-U','stockmind','-v','ON_ERROR_STOP=1']

def sql(query, db=DB, fail=False):
    r=subprocess.run(BASE+['-d',db,'-Atc',query],text=True,capture_output=True,cwd=ROOT)
    if fail:
        assert r.returncode!=0, 'Expected denial: '+query
        return r
    assert r.returncode==0, r.stderr+'\n'+query
    return r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ''

def q(v): return "'"+str(v).replace("'","''")+"'"
def auth(u): return f"SET request.jwt.claim.sub={q(u)};SET ROLE authenticated;"
def call(u,action,data,fail=False):return sql(auth(u)+f"select organizacion_operar({q(action)},{q(json.dumps(data))}::jsonb)",fail=fail)
def invite(admin,e,s,email,role='medico',spec=None):
    return json.loads(call(admin,'invitar',{'empresa_id':e,'email':email,'asignaciones':[{'sucursal_id':s,'rol':role,'especialidades':[spec] if spec else []}]}))['id']

def run():
    sql('create database '+DB+" template template0 encoding 'UTF8'",'postgres')
    try:
        for path in ['database/tests/organization_fixture.sql','database/migrations/20261011_inventory_flow.sql','database/migrations/20261015_organization_care.sql','database/migrations/20261017_hospital_preparation.sql']:
            r=subprocess.run(BASE+['-d',DB,'-f',path],text=True,capture_output=True,cwd=ROOT)
            assert r.returncode==0,r.stderr
        test='00000000-0000-4000-8000-000000000001'
        assert sql('select count(*) from empresa')=='2'
        assert sql('select count(*) from sucursales')=='0'
        assert sql('select count(*) from usuarios_empresa')=='0'
        assert sql('select count(*) from pacientes where empresa_id is null')=='1'
        assert sql(auth(test)+'select count(*) from empresa')=='0'
        call(test,'crear_empresa',{'nombre':'Hospital rusbel','tipo':'hospital','sucursal':'No duplicar','codigo_sucursal':'NO'},fail=True)
        users=[str(uuid.uuid4()) for _ in range(8)]
        admin,admin2,doc,doc2,secretary,inventory,inactive,unconfirmed=users
        for i,u in enumerate(users):sql(f"insert into auth.users values({q(u)},{q(str(i)+'@test.local')},{'null' if u==unconfirmed else 'now()'})")
        call(unconfirmed,'crear_empresa',{'nombre':'No','tipo':'hospital'},fail=True)
        call(admin,'crear_empresa',{'nombre':'Rollback','tipo':'hospital','sucursal':'','codigo_sucursal':''},fail=True)
        assert sql('select count(*) from empresa')=='2'
        a=json.loads(call(admin,'crear_empresa',{'nombre':'A','tipo':'hospital','sucursal':'Sede A','codigo_sucursal':'A'}))
        b=json.loads(call(admin2,'crear_empresa',{'nombre':'B','tipo':'hospital','sucursal':'Sede B','codigo_sucursal':'B'}))
        restaurant=json.loads(call(admin2,'crear_empresa',{'nombre':'Restaurante','tipo':'restaurante','sucursal':'Restaurante','codigo_sucursal':'R'}))
        e,s=a['empresa']['id'],a['sucursal']['id']; e2,s2=b['empresa']['id'],b['sucursal']['id']
        spec=str(uuid.uuid4());sql(f"insert into especialidades(id,nombre) values({q(spec)},'General')")
        call(admin,'habilitar_especialidad',{'empresa_id':e,'sucursal_id':s,'especialidad_id':spec})
        general_template='10000000-0000-4000-8000-000000000001'
        sql(auth(admin)+f"select configurar_especialidad_sede({q(e)},{q(s)},{q(spec)},{q(general_template)})")
        prepared=json.loads(sql(auth(admin)+f"select preparar_sede({q(e)},{q(s)},'{{\"codigo\":\"CENTRAL\",\"nombre\":\"Clínica central\",\"direccion\":\"Zona 1\",\"departamento\":\"Guatemala\",\"municipio\":\"Guatemala\",\"tipo_sede\":\"clinica\"}}')"))
        assert prepared['preparada'] is True and prepared['tipo_sede']=='clinica'
        sql(auth(admin)+f"select asignar_personal_directo({q(e)},{q(inactive)},'miembro','[{{\"sucursal_id\":\"{s}\",\"rol\":\"lector\",\"especialidades\":[]}}]')")
        assert sql(f"select rol from usuarios_sucursales where empresa_id={q(e)} and sucursal_id={q(s)} and usuario_id={q(inactive)}")=='lector'
        call(admin2,'habilitar_especialidad',{'empresa_id':restaurant['empresa']['id'],'sucursal_id':restaurant['sucursal']['id'],'especialidad_id':spec},fail=True)
        call(doc,'invitar',{'empresa_id':e,'email':'attacker@test.local','asignaciones':[]},fail=True)
        inv=invite(admin,e,s,'2@test.local',spec=spec)
        call(doc2,'aceptar_invitacion',{'id':inv},fail=True)
        # Concurrent accepts: exactly one transaction consumes the invitation.
        with ThreadPoolExecutor(max_workers=2) as pool:
            responses=list(pool.map(lambda _: subprocess.run(BASE+['-d',DB,'-Atc',auth(doc)+f"select organizacion_operar('aceptar_invitacion','{{\"id\":\"{inv}\"}}')"],text=True,capture_output=True),range(2)))
        assert sorted(r.returncode for r in responses)==[0,1],[r.stderr for r in responses]
        for u,email,role in [(doc2,'3@test.local','medico'),(secretary,'4@test.local','secretaria'),(inventory,'5@test.local','inventario')]:
            inv=invite(admin,e,s,email,role,spec if role=='medico' else None);call(u,'aceptar_invitacion',{'id':inv})
        expired=invite(admin,e,s,'6@test.local','inventario');sql(f"update invitaciones_personal set vence_en=now()-interval '1 minute' where id={q(expired)}")
        call(inactive,'aceptar_invitacion',{'id':expired},fail=True)
        revoked=invite(admin,e,s,'6@test.local','inventario');call(admin,'revocar_invitacion',{'empresa_id':e,'id':revoked});call(inactive,'aceptar_invitacion',{'id':revoked},fail=True)
        sql(auth(doc)+f"update usuarios_empresa set rol='administrador' where usuario_id={q(doc)}",fail=True)
        sql(auth(doc)+f"insert into usuarios_empresa values({q(e2)},{q(doc)},'administrador',true)",fail=True)
        p=json.loads(call(doc,'registrar_paciente',{'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc,'paciente':{'nombre':'Paciente único','numero_expediente':'A-1','dpi':'123'}}))['id']
        call(doc2,'registrar_paciente',{'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc2,'paciente':{'nombre':'Duplicado','numero_expediente':'A-2','dpi':'123'}},fail=True)
        call(admin,'guardar_contacto',{'empresa_id':e,'paciente_id':p,'nombre':'Contacto','telefono':'555'})
        call(admin2,'guardar_contacto',{'empresa_id':e2,'paciente_id':p,'nombre':'Cruce','telefono':'555'},fail=True)
        assert sql(auth(doc2)+'select count(*) from pacientes')=='0'
        assert sql(auth(admin)+'select count(*) from pacientes')=='0'
        assert sql(auth(secretary)+'select count(*) from pacientes')=='1'
        assert sql(auth(inventory)+'select count(*) from pacientes')=='0'
        call(doc2,'asignar_paciente',{'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc2,'paciente_id':p},fail=True)
        call(admin,'asignar_paciente',{'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc2,'paciente_id':p})
        assert sql(auth(doc2)+'select count(*) from pacientes')=='1'
        assert sql(auth(doc)+'select count(*) from empresa')=='1'
        payload={'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc,'paciente_id':p,'especialidad_id':spec,'tipo_consulta':'programada','fecha_consulta':'2026-10-15T10:00:00Z','diagnostico':'Historial','requiere_seguimiento':False,'es_emergencia_confirmada':False}
        def consult(u,body,cita=None,fail=False):return sql(auth(u)+f"select registrar_consulta({q(json.dumps(body))}::jsonb,{q(cita)+'::uuid' if cita else 'null'})",fail=fail)
        cita=sql(auth(secretary)+f"insert into citas(empresa_id,sucursal_id,medico_usuario_id,paciente_id,especialidad_id,fecha_cita,hora_cita) values({q(e)},{q(s)},{q(doc)},{q(p)},{q(spec)},current_date,'10:00') returning id")
        c=json.loads(consult(doc,payload,cita))
        assert c['plantilla_id']==general_template and c['plantilla_version']==1
        assert c['plantilla_snapshot']=={'fields':[]}
        assert sql(auth(secretary)+'select count(*) from consultas')=='0'
        assert sql(auth(admin)+'select count(*) from consultas')=='0'
        assert sql(auth(admin2)+'select count(*) from consultas')=='0'
        assert sql(auth(doc2)+'select count(*) from consultas')=='1'
        assert sql(auth(secretary)+f"select estado from citas where id={q(cita)}")=='atendida'
        consult(doc,{**payload,'empresa_id':e2},fail=True)
        consult(doc,{**payload,'sucursal_id':s2},fail=True)
        consult(secretary,payload,fail=True)
        consult(doc2,payload,fail=True)
        before=sql('select count(*) from consultas')
        consult(doc,payload,str(uuid.uuid4()),fail=True)
        assert sql('select count(*) from consultas')==before
        sql(auth(doc)+f"delete from consultas where id={q(c['id'])}",fail=True)
        sql(auth(doc)+"insert into audit_logs(created_at,accion,entidad) values(now(),'FORGED','consultas')",fail=True)
        assert sql(f"select actor_usuario_id from audit_logs where entidad='consultas' and entidad_id={q(c['id'])}")==doc
        call(admin,'asignar_paciente',{'empresa_id':e,'sucursal_id':s,'medico_usuario_id':doc2,'paciente_id':p,'is_active':False})
        assert sql(auth(doc2)+'select count(*) from consultas')=='0'
        # Different institutions can use the same local expediente number and DPI.
        call(admin2,'habilitar_especialidad',{'empresa_id':e2,'sucursal_id':s2,'especialidad_id':spec})
        inv=invite(admin2,e2,s2,'3@test.local','medico',spec)
        call(doc2,'aceptar_invitacion',{'id':inv,'empresa_id':e,'rol_empresa':'administrador'})
        assert sql(f"select rol from usuarios_empresa where empresa_id={q(e2)} and usuario_id={q(doc2)}")=='miembro'
        p2=json.loads(call(doc2,'registrar_paciente',{'empresa_id':e2,'sucursal_id':s2,'medico_usuario_id':doc2,'paciente':{'nombre':'Otra empresa','numero_expediente':'A-1','dpi':'123'}}))['id']
        assert p2!=p
        assert sql(auth(doc)+'select count(*) from pacientes')=='1'
        # Inventory RPC runs through the existing engine, bounded by tenant RLS.
        def invop(u,action,data,company=e,branch=s,fail=False):return sql(auth(u)+f"select inventario_operar(gen_random_uuid(),{q(action)},{q(json.dumps(data))}::jsonb,{q(company)},{q(branch)})",fail=fail)
        invop(admin,'guardar_ubicacion',{'codigo':'ADMIN'},fail=True)
        shelf=json.loads(invop(inventory,'guardar_ubicacion',{'codigo':'EST-A','condiciones':[]}))['id']
        product=json.loads(invop(inventory,'guardar_producto',{'sku':'SKU-A','nombre':'A','tipo':'consumible','unidad_base':'unidad','condiciones':[],'dias_alerta':30,'dias_reposicion':0,'stock_seguridad':0,'cobertura_dias':30,'criticidad':1,'requiere_lote':False,'requiere_vencimiento':False,'seguimiento_individual':False}))['id']
        receipt=json.loads(invop(inventory,'guardar_recepcion',{'proveedor':'Prueba','fecha':'2026-10-15T10:00:00Z','motivo':'Prueba','lineas':[{'producto_id':product,'cantidad':3,'unidad':'unidad','factor':1,'costo_unitario':4,'ubicacion_id':shelf}]}))['id']
        invop(inventory,'validar_recepcion',{'id':receipt})
        invop(inventory,'salida',{'producto_id':product,'origen_id':shelf,'cantidad':1,'tipo':'consumo'})
        assert sql(auth(inventory)+'select count(*) from stock_inventario')=='1'
        invop(inventory,'guardar_producto',{'id':product,'sku':'ATTACK'},company=e2,branch=s2,fail=True)
        assert sql(auth(admin2)+'select count(*) from inventario')=='0'
        inv=invite(admin2,e2,s2,'5@test.local','inventario');call(inventory,'aceptar_invitacion',{'id':inv})
        invop(inventory,'guardar_producto',{'id':product,'sku':'CROSS-TENANT'},company=e2,branch=s2,fail=True)
        sql(auth(inventory)+f"select inventario_operar_interno(gen_random_uuid(),'guardar_producto','{{}}')",fail=True)
        sql(auth(secretary)+f"update citas set estado='atendida' where id={q(cita)}",fail=True)
        assert sql('select count(*) from inventario where empresa_id is null')=='1'
        call(admin,'estado_membresia',{'empresa_id':e,'usuario_id':doc,'is_active':False})
        assert sql(auth(doc)+'select count(*) from consultas')=='0'
        consult(doc,payload,fail=True)
        assert sql(f"select count(*) from usuarios_empresa where usuario_id={q(test)}")=='0'
        assert sql("select count(*) from empresa where nombre in ('Sanatorio Hutatlan','Hospital rusbel')")=='2'
        # A company administrator may become a doctor without creating an Auth user.
        auth_users_before = sql('select count(*) from auth.users')
        def assign_owner(actor, company=e, branch=s, specialties=None, fail=False):
            data = [{'sucursal_id': branch, 'rol': 'medico',
                     'especialidades': [spec] if specialties is None else specialties}]
            return sql(auth(actor) + f"select asignar_personal_directo({q(company)},{q(actor)},'administrador',{q(json.dumps(data))}::jsonb)", fail=fail)
        assign_owner(admin2, fail=True)  # Foreign company.
        assign_owner(doc2, fail=True)  # A doctor cannot promote their company role.
        assign_owner(admin, specialties=[], fail=True)
        assert sql(f"select rol from usuarios_sucursales where empresa_id={q(e)} and sucursal_id={q(s)} and usuario_id={q(admin)}") == 'administrador_sucursal'
        assign_owner(admin)
        assign_owner(admin)  # Repeating does not create another membership or user.
        assert sql('select count(*) from auth.users') == auth_users_before
        assert sql(f"select count(*) from usuarios_empresa where empresa_id={q(e)} and usuario_id={q(admin)} and rol='administrador' and is_active") == '1'
        assert sql(f"select count(*) from usuarios_sucursales where empresa_id={q(e)} and sucursal_id={q(s)} and usuario_id={q(admin)} and rol='medico' and is_active") == '1'
        assert sql(f"select count(*) from medico_especialidades where empresa_id={q(e)} and sucursal_id={q(s)} and medico_usuario_id={q(admin)} and especialidad_id={q(spec)} and is_active") == '1'
        own_patient = json.loads(call(admin, 'registrar_paciente', {
            'empresa_id': e, 'sucursal_id': s, 'medico_usuario_id': admin,
            'paciente': {'nombre': 'Paciente propio', 'numero_expediente': 'OWNER-1'},
        }))['id']
        owner_consultation = json.loads(consult(admin, {
            **payload, 'medico_usuario_id': admin, 'paciente_id': own_patient,
        }))
        assert owner_consultation['medico_usuario_id'] == admin
        assert sql(auth(admin) + 'select count(*) from consultas') == '1'
        consult(admin, {**payload, 'medico_usuario_id': admin}, fail=True)
        # Administration still works after changing the branch role to doctor.
        call(admin, 'crear_sucursal', {'empresa_id': e, 'codigo': 'OWNER-ADMIN', 'nombre': 'Nueva sede'})
        print('PASS: preservation, transactional onboarding, confirmed email, invite expiry/revocation/concurrent single use, role protection, assigned care, secretary/admin isolation, atomic consultation, audit, tenant-scoped inventory, active-state revocation, owner as doctor retaining company administration')
    finally:sql('drop database if exists '+DB,'postgres')

if __name__=='__main__':run()
