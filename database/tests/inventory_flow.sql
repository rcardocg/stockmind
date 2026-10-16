\set ON_ERROR_STOP on
set request.jwt.claim.sub='11111111-1111-4111-8111-111111111111';
set request.jwt.claims='{"app_metadata":{"role":"WAREHOUSE"}}';
create function pg_temp.assert(ok boolean,msg text) returns void language plpgsql as $$ begin if not coalesce(ok,false) then raise exception 'ASSERT: %',msg; end if; end $$;
create function pg_temp.command(action text,data jsonb) returns jsonb language sql as $$ select public.inventario_operar(gen_random_uuid(),action,data) $$;
create function pg_temp.must_fail(action text,data jsonb) returns void language plpgsql as $$ begin
 begin perform pg_temp.command(action,data); exception when others then return; end;
 raise exception 'Expected rejection: %',action;
end $$;
-- Representative isolated fixtures only. No fake inventory is inserted by application code.
insert into inventario(id,sku,tipo,requiere_lote,requiere_vencimiento) values('00000000-0000-0000-0000-000000000010','MED','medicamento',true,true);
insert into inventario(id,sku,tipo,seguimiento_individual) values('00000000-0000-0000-0000-000000000020','EQ','equipo',true);
insert into inventario(id,sku,tipo) values('00000000-0000-0000-0000-000000000030','CONS','consumible');
insert into estanterias(id,codigo) values('00000000-0000-0000-0000-000000000100','A'),('00000000-0000-0000-0000-000000000200','B');
select pg_temp.assert((select count(*)=1 from lotes where revision_pendiente),'legacy lot retained for review');
select pg_temp.assert((select count(*)=0 from existencias),'legacy lot creates no fictional stock');

do $$ declare r uuid; early uuid; late uuid; draft uuid; t uuid; e uuid; op uuid; cmd jsonb; n bigint; a numeric; b numeric;
begin
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now()-interval '5 days','motivo','Sin pedido',
 'lineas',jsonb_build_array(jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000010','cantidad',10,'unidad','unidad','factor',1,'costo_unitario',5,'ubicacion_id','00000000-0000-0000-0000-000000000100')));
 draft:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.must_fail('validar_recepcion',jsonb_build_object('id',draft));
 perform pg_temp.assert((select count(*)=0 from existencias),'missing medication lot/expiry cannot increase stock');
 cmd:=jsonb_set(cmd,'{lineas,0,numero_lote}','"LATE"');
 cmd:=jsonb_set(cmd,'{lineas,0,vencimiento}',to_jsonb(now()+interval '60 days'));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 select id into late from existencias;
 cmd:=jsonb_set(cmd,'{fecha}',to_jsonb(now()-interval '1 day'));
 cmd:=jsonb_set(cmd,'{lineas,0,numero_lote}','"EARLY"');
 cmd:=jsonb_set(cmd,'{lineas,0,vencimiento}',to_jsonb(now()+interval '15 days'));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 select s.id into early from stock_inventario s where numero_lote='EARLY';
 op:=gen_random_uuid();
 cmd:='{"producto_id":"00000000-0000-0000-0000-000000000010","origen_id":"00000000-0000-0000-0000-000000000100","cantidad":3,"tipo":"consumo"}';
 perform inventario_operar(op,'salida',cmd);
 perform pg_temp.assert((select cantidad=7 from existencias where id=early),'FEFO chooses earlier expiry despite later receipt');
 select count(*) into n from movimientos_inventario;
 perform inventario_operar(op,'salida',cmd);
 perform pg_temp.assert((select count(*)=n from movimientos_inventario),'retry creates no duplicate movement');
 perform pg_temp.assert((select cantidad=7 from existencias where id=early),'retry does not decrease twice');
 perform pg_temp.must_fail('salida',jsonb_set(cmd,'{cantidad}','1000'));
 perform pg_temp.assert((select cantidad=7 from existencias where id=early),'insufficient stock rolls back');
 perform pg_temp.command('bloquear',jsonb_build_object('existencia_id',early,'cantidad',7,'motivo','Revisión sanitaria'));
 perform pg_temp.must_fail('salida',cmd||jsonb_build_object('existencia_id',early,'motivo_fefo','Excepción'));
 -- Return is quarantined and cannot be dispatched.
 select linea_id into r from existencias where id=early;
 select id into op from movimientos_inventario where tipo='consumo' limit 1;
 e:=(pg_temp.command('devolucion',jsonb_build_object('linea_id',r,'movimiento_id',op,'cantidad',1,'destino_id','00000000-0000-0000-0000-000000000100','motivo','Devuelto'))->>'id')::uuid;
 perform pg_temp.assert((select disponible=0 from stock_inventario where id=e),'return is quarantined');
 perform pg_temp.must_fail('salida',cmd||jsonb_build_object('existencia_id',e,'cantidad',1,'motivo_fefo','Excepción'));
 -- Stock conservation origin -> transit -> destination, then explicit difference resolution.
 select sum(cantidad) into a from existencias;
 t:=(pg_temp.command('crear_traslado','{"producto_id":"00000000-0000-0000-0000-000000000010","origen_id":"00000000-0000-0000-0000-000000000100","destino_id":"00000000-0000-0000-0000-000000000200","cantidad":6,"motivo":"Reposición"}')->>'id')::uuid;
 perform pg_temp.command('despachar_traslado',jsonb_build_object('id',t));
 perform pg_temp.assert((select sum(cantidad)=a from existencias),'dispatch conserves stock');
 perform pg_temp.assert((select sum(cantidad)=6 from existencias where estado='transito'),'dispatched units in transit');
 perform pg_temp.assert((select count(*)=0 from existencias where ubicacion_id='00000000-0000-0000-0000-000000000200'),'no destination stock before receipt');
 perform pg_temp.command('recibir_traslado',jsonb_build_object('id',t,'cantidad',2));
 perform pg_temp.assert((select sum(cantidad)=4 from existencias where estado='transito'),'partial receipt retains transit');
 perform pg_temp.assert((select estado='parcial' from traslados where id=t),'partial state');
 perform pg_temp.must_fail('recibir_traslado',jsonb_build_object('id',t,'cantidad',5));
 perform pg_temp.must_fail('resolver_diferencia',jsonb_build_object('id',t,'cantidad',4,'motivo','Faltante'));
 perform pg_temp.command('resolver_diferencia',jsonb_build_object('id',t,'cantidad',4,'motivo','Retorno confirmado','resolucion','retorno'));
 perform pg_temp.assert((select sum(cantidad)=a from existencias),'return resolution conserves all quantities');
 perform pg_temp.assert((select estado='resuelto' from traslados where id=t),'difference explicitly resolved');
 perform pg_temp.assert((select abs(consumo_diario-3.0/90)<0.000001 from reposicion_inventario where producto_id='00000000-0000-0000-0000-000000000010'),'transfers and adjustments do not change demand');
 perform pg_temp.assert((select sum(cantidad*costo_unitario)=a*5 from existencias),'transfer does not duplicate costs');
 -- Expired medication received as blocked, never available even with an override.
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Ingreso vencido para baja','lineas',jsonb_build_array(jsonb_build_object(
 'producto_id','00000000-0000-0000-0000-000000000010','cantidad',2,'unidad','unidad','factor',1,'costo_unitario',5,'numero_lote','EXPIRED','vencimiento',now()-interval '1 day','ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 select s.id into e from stock_inventario s where numero_lote='EXPIRED';
 perform pg_temp.must_fail('salida',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000010','origen_id','00000000-0000-0000-0000-000000000100','cantidad',1,'tipo','venta','existencia_id',e,'motivo_fefo','Urgente'));
 -- Equipment without expiry: individual receipt and transfer, same identity and cost.
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Equipo','lineas',jsonb_build_array(jsonb_build_object(
 'producto_id','00000000-0000-0000-0000-000000000020','cantidad',1,'unidad','unidad','factor',1,'costo_unitario',150,'identificador','EQ-1','serie','SN-1','responsable','Técnico','condicion','Operativo','ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 select s.id into e from stock_inventario s where identificador='EQ-1';
 t:=(pg_temp.command('crear_traslado',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000020','origen_id','00000000-0000-0000-0000-000000000100','destino_id','00000000-0000-0000-0000-000000000200','cantidad',1,'existencia_id',e,'motivo','Equipo'))->>'id')::uuid;
 perform pg_temp.command('despachar_traslado',jsonb_build_object('id',t));
 perform pg_temp.command('recibir_traslado',jsonb_build_object('id',t,'cantidad',1));
 perform pg_temp.assert((select count(*)=1 from stock_inventario where identificador='EQ-1' and cantidad=1 and vencimiento is null and ubicacion_id='00000000-0000-0000-0000-000000000200'),'equipment identity preserved without invented expiry');
 perform pg_temp.assert((select recomendacion_previa is null from reposicion_inventario where producto_id='00000000-0000-0000-0000-000000000020'),'equipment excluded from consumption replenishment');
 perform pg_temp.assert(not exists(select 1 from movimientos_inventario where not revision_pendiente and audit_id is null),'all inventory events linked to audit');
end $$;
select 'Inventory flow assertions passed' as result;
