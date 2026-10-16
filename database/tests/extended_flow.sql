\set ON_ERROR_STOP on
set request.jwt.claim.sub='11111111-1111-4111-8111-111111111111';
set request.jwt.claims='{"app_metadata":{"role":"WAREHOUSE"}}';
-- Test helpers are session-local; this file can be included with inventory_flow.sql.
do $$ declare cmd jsonb; r uuid; e uuid; newer uuid; t uuid; original uuid; total numeric; cost numeric; available numeric; oldop uuid;
begin
 insert into public.inventario(id,sku,tipo,espacio_unitario,stock_seguridad,stock_maximo,dias_reposicion,cobertura_dias)
 values('00000000-0000-0000-0000-000000000040','FIFO','consumible',1,20,30,5,10);
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now()-interval '8 days','motivo','Recepción verificada','lineas',jsonb_build_array(jsonb_build_object(
 'producto_id','00000000-0000-0000-0000-000000000040','cantidad',3,'unidad','unidad','factor',1,'costo_unitario',2,'numero_lote','SAME','ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 select id into original from public.stock_inventario where producto_id='00000000-0000-0000-0000-000000000040';
 cmd:=jsonb_set(cmd,'{fecha}',to_jsonb(now()-interval '1 day'));
 cmd:=jsonb_set(cmd,'{lineas,0,cantidad}','2');
 cmd:=jsonb_set(cmd,'{lineas,0,costo_unitario}','5');
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 perform pg_temp.assert((select count(*)=1 from public.lotes where numero_lote='SAME'),'manufacturer lot reused across costs and receipts');
 select id into newer from public.existencias where linea_id in(select id from public.recepcion_lineas where recepcion_id=r);
 cmd:='{"producto_id":"00000000-0000-0000-0000-000000000040","origen_id":"00000000-0000-0000-0000-000000000100","cantidad":1,"tipo":"venta"}';
 perform pg_temp.must_fail('salida',cmd||jsonb_build_object('existencia_id',newer));
 perform pg_temp.command('salida',cmd);
 perform pg_temp.assert((select cantidad=2 from public.existencias where id=original),'FIFO consumes oldest reception');
 perform pg_temp.assert((select cantidad=2 from public.existencias where id=newer),'FIFO retains newer reception');
 perform pg_temp.assert((select sum(cantidad*costo_unitario)=14 from public.stock_inventario where producto_id='00000000-0000-0000-0000-000000000040'),'per-receipt costs retained');
 -- Explicit unit conversions and weighted shared cost, no duplicated acquisition cost.
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Conversión y costo compartido','costo_compartido',9,'base_costo','peso','lineas',jsonb_build_array(
 jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000040','cantidad',2,'unidad','caja','factor',5,'costo_unitario',10,'numero_lote','SAME','peso_base',1,'ubicacion_id','00000000-0000-0000-0000-000000000100'),
 jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000040','cantidad',1,'unidad','unidad','factor',1,'costo_unitario',4,'numero_lote','SAME','peso_base',2,'ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 perform pg_temp.assert((select sum(cantidad)=11 from public.existencias where linea_id in(select id from public.recepcion_lineas where recepcion_id=r)),'unit conversion explicit');
 perform pg_temp.assert((select sum(cantidad*costo_unitario)=33 from public.existencias where linea_id in(select id from public.recepcion_lineas where recepcion_id=r)),'shared costs allocated once');
 -- At full capacity, reserving in the same shelf must not double-count occupancy.
 update public.inventario set espacio_unitario=1 where espacio_unitario is null;
 update public.estanterias s set capacidad=(select sum(cantidad) from public.existencias where ubicacion_id=s.id);
 perform pg_temp.command('reservar',jsonb_build_object('existencia_id',original,'cantidad',1));
 perform pg_temp.assert((select reservas=1 and utilizable=14 from public.reposicion_inventario where producto_id='00000000-0000-0000-0000-000000000040'),'reservations excluded exactly once');
 update public.estanterias set capacidad=capacidad+case when codigo='A' then 2 else 1 end;
 perform pg_temp.assert((select capacidad_disponible=3 and recomendacion_previa=3 from public.reposicion_inventario where producto_id='00000000-0000-0000-0000-000000000040'),'replenishment capped by free compatible capacity');
 -- In-transit cancel is a compensating return to quarantine, preserving freight once.
 select sum(cantidad),sum(cantidad*costo_unitario) into total,cost from public.existencias;
 t:=(pg_temp.command('crear_traslado',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000040','origen_id','00000000-0000-0000-0000-000000000100','destino_id','00000000-0000-0000-0000-000000000200','cantidad',1,'motivo','Prueba de cancelación','costo',4,'base_costo','peso'))->>'id')::uuid;
 perform pg_temp.command('despachar_traslado',jsonb_build_object('id',t));
 perform pg_temp.command('cancelar_traslado',jsonb_build_object('id',t,'motivo','Retorno físico confirmado'));
 perform pg_temp.assert((select sum(cantidad)=total from public.existencias),'cancellation conserves stock');
 perform pg_temp.assert((select abs(sum(cantidad*costo_unitario)-cost-4)<0.000001 from public.existencias),'freight capitalized exactly once');
 perform pg_temp.assert((select estado='cancelado' from public.traslados where id=t),'cancellation retained');
 perform pg_temp.assert((select count(*)=1 from public.movimientos_inventario where traslado_id=t and tipo='traslado_compensacion'),'cancellation creates compensating history');
 -- Equipment assignment changes custody, never consumption or quantity.
 select id into e from public.stock_inventario where identificador='EQ-1' and disponible=1;
 perform pg_temp.must_fail('salida',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000020','origen_id','00000000-0000-0000-0000-000000000200','existencia_id',e,'cantidad',1,'tipo','consumo'));
 e:=(pg_temp.command('asignar',jsonb_build_object('existencia_id',e,'cantidad',1,'responsable','Custodio'))->>'id')::uuid;
 perform pg_temp.assert((select cantidad=1 and disponible=0 and responsable='Custodio' from public.stock_inventario where id=e),'assignment retains identity/quantity and excludes availability');
 e:=(pg_temp.command('devolver_equipo',jsonb_build_object('existencia_id',e,'cantidad',1))->>'id')::uuid;
 perform pg_temp.assert((select estado='cuarentena' from public.existencias where id=e),'equipment return requires review');
 perform pg_temp.command('revisar',jsonb_build_object('existencia_id',e,'cantidad',1,'motivo','Revisión satisfactoria'));
 -- Historical lot is never silently duplicated.
 update public.inventario set tipo='consumible' where sku='LEGACY';
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Datos físicos verificados','lineas',jsonb_build_array(jsonb_build_object(
 'producto_id','00000000-0000-0000-0000-000000000001','cantidad',1,'unidad','unidad','factor',1,'costo_unitario',1,'numero_lote','LEGACY','ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.must_fail('validar_recepcion',jsonb_build_object('id',r));
 perform pg_temp.assert((select count(*)=1 from public.lotes where numero_lote='LEGACY'),'no duplicate historical lot');
 select id into e from public.lotes where numero_lote='LEGACY';
 perform pg_temp.command('revisar_lote',jsonb_build_object('id',e,'motivo','Identidad documental verificada'));
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 -- Blocking a manufacturer lot affects every reception, including otherwise available stock.
 select lote_id into r from public.recepcion_lineas where id=(select linea_id from public.existencias where id=newer);
 perform pg_temp.command('bloquear_lote',jsonb_build_object('id',r,'motivo','Alerta sanitaria'));
 perform pg_temp.assert((select sum(disponible)=0 from public.stock_inventario where lote_id=r),'manufacturer block excludes all positions');
 perform pg_temp.must_fail('salida',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000040','origen_id','00000000-0000-0000-0000-000000000100','cantidad',1,'tipo','venta','existencia_id',newer,'motivo_fefo','No habilita bloqueados'));
 perform pg_temp.command('bloquear_lote',jsonb_build_object('id',r,'motivo','Revisión satisfactoria','bloqueado',false));
 perform pg_temp.assert((select sum(disponible)>0 from public.stock_inventario where lote_id=r),'review unblocks only eligible positions');
 -- Inventory audit cannot be rewritten, even by a table owner.
 begin
 update public.audit_logs set descripcion='Cambio retroactivo' where operacion_id is not null;
 raise exception 'Expected immutable inventory audit';
 exception when raise_exception then if SQLERRM='Expected immutable inventory audit' then raise; end if;
 end;
 perform pg_temp.assert(not exists(select 1 from public.audit_logs where operacion_id is not null and actor_auth_id is distinct from auth.uid()),'server actor recorded on every audit row');
 -- Capacity is configured generously for subsequent independent concurrency checks.
 update public.estanterias set capacidad=10000;
 -- Expiry is checked against wall-clock time, not the transaction's start time.
 cmd:=jsonb_build_object('proveedor','Proveedor','fecha',now(),'motivo','Vencimiento durante transacción','lineas',jsonb_build_array(jsonb_build_object(
 'producto_id','00000000-0000-0000-0000-000000000010','cantidad',1,'unidad','unidad','factor',1,'costo_unitario',1,'numero_lote','CLOCK',
 'vencimiento',clock_timestamp()+interval '0.1 seconds','ubicacion_id','00000000-0000-0000-0000-000000000100')));
 r:=(pg_temp.command('guardar_recepcion',cmd)->>'id')::uuid;
 perform pg_temp.command('validar_recepcion',jsonb_build_object('id',r));
 perform pg_sleep(0.15);
 select id into e from public.stock_inventario where numero_lote='CLOCK';
 perform pg_temp.assert((select disponible=0 from public.stock_inventario where id=e),'expiry advances even while transaction is open');
 perform pg_temp.must_fail('salida',jsonb_build_object('producto_id','00000000-0000-0000-0000-000000000010','origen_id','00000000-0000-0000-0000-000000000100','cantidad',1,'tipo','venta','existencia_id',e,'motivo_fefo','No habilita vencidos'));

end $$;
select 'Extended flow assertions passed' as result;
