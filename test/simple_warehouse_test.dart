import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/repositories/simple_warehouse_repository.dart';
import 'package:stockmind/screens/warehouse/simple_warehouse_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

class _Warehouse extends SimpleWarehouseRepository {
  final calls = <({String action, String? id, Map<String, dynamic> data})>[];
  bool uncertain = false;
  @override
  Future<Map<String, dynamic>> call(
    String action, {
    Map<String, dynamic> data = const {},
    String? id,
  }) async {
    if (action == 'consultar')
      return {
        'productos': [
          {
            'id': 'p1',
            'sku': 'P-1',
            'nombre': 'Guantes',
            'tipo': 'consumible',
            'unidad_base': 'unidad',
            'is_active': true,
          },
        ],
        'ubicaciones': [
          {'id': 's1', 'codigo': 'A-1', 'is_active': true},
        ],
        'lotes': [],
        'movimientos': [],
      };
    calls.add((action: action, id: id, data: Map.of(data)));
    if (uncertain) {
      uncertain = false;
      throw Exception('Conexión interrumpida');
    }
    return {'id': id};
  }
}

Future<void> _pump(WidgetTester tester, _Warehouse repository) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        simpleWarehouseRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        home: const SimpleWarehouseScreen(initialTab: 1),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://stockmind-test.local',
      anonKey: 'local-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });
  setUp(() {
    OrganizationRepository.current = const OrganizationContext(
      empresaId: 'empresa',
      sucursalId: 'sucursal',
      tipo: 'hospital',
      rol: 'inventario',
      administrador: false,
      consultaOnly: true,
    );
  });
  tearDown(() => OrganizationRepository.current = null);
  tearDownAll(() async => Supabase.instance.dispose());

  testWidgets(
    'Ingreso conserva proveedor, tipo seleccionado, lote, cantidad, fecha y especificaciones; reintenta con el mismo ID',
    (tester) async {
      final repository = _Warehouse()..uncertain = true;
      await _pump(tester, repository);
      await tester.tap(find.text('Ingresar lote'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Producto'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guantes · Consumible · unidad').last);
      await tester.pumpAndSettle();
      await _fill(tester, 'Proveedor', 'Proveedor A');
      await _fill(tester, 'Referencia del lote', 'L-1');
      await _fill(tester, 'Cantidad en unidad de medida del producto', '12');
      final location = find.widgetWithText(
        DropdownButtonFormField<String>,
        'Ubicación de destino',
      );
      await tester.ensureVisible(location);
      await tester.tap(location);
      await tester.pumpAndSettle();
      await tester.tap(find.text('A-1').last);
      await tester.pumpAndSettle();
      await _fill(tester, 'Motivo de la operación', 'Compra');
      await _fill(
        tester,
        'Especificaciones / observaciones (opcional)',
        'Talla M, caja sellada',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(repository.calls, hasLength(1));
      final request = repository.calls.single;
      expect(request.action, 'ingreso');
      expect(request.data['producto_id'], 'p1');
      expect(request.data['proveedor'], 'Proveedor A');
      expect(request.data['numero_lote'], 'L-1');
      expect(request.data['cantidad'], 12);
      expect(request.data['destino_id'], 's1');
      expect(request.data['especificaciones'], 'Talla M, caja sellada');
      expect(DateTime.parse(request.data['fecha']).isUtc, isTrue);
      expect(find.text('Reintentar la misma operación'), findsOneWidget);
      await tester.tap(find.text('Reintentar la misma operación'));
      await tester.pumpAndSettle();
      expect(repository.calls, hasLength(2));
      expect(repository.calls.last.id, request.id);
      expect(repository.calls.last.data, request.data);
      expect(find.text('Reintentar la misma operación'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Producto exige seleccionar tipo antes de guardar', (
    tester,
  ) async {
    final repository = _Warehouse();
    await _pump(tester, repository);
    await tester.tap(find.text('Productos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar producto'));
    await tester.pumpAndSettle();
    await _fill(tester, 'Código / SKU', 'N-1');
    await _fill(tester, 'Nombre del producto', 'Nuevo producto');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    expect(find.text('Selecciona el tipo de producto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Formulario incompleto no envía operaciones a la base', (
    tester,
  ) async {
    final repository = _Warehouse();
    await _pump(tester, repository);
    await tester.tap(find.text('Ingresar lote'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    expect(find.text('Ingresar lote'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
