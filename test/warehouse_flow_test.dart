import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockmind/repositories/organization_repository.dart';

import 'support/auth_storage.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/widgets/warehouse_bento.dart';
import 'package:stockmind/models/inventory_item_model.dart';
import 'package:stockmind/models/product_lot_model.dart';
import 'package:stockmind/models/shelf_model.dart';
import 'package:stockmind/navigation/app_router.dart';
import 'package:stockmind/providers/inventory_flow_provider.dart';
import 'package:stockmind/providers/inventory_provider.dart';
import 'package:stockmind/providers/lot_provider.dart';
import 'package:stockmind/providers/shelf_provider.dart';
import 'package:stockmind/screens/warehouse/inventory_flow_screen.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:stockmind/screens/warehouse/register_product_screen.dart';
import 'package:stockmind/repositories/inventory_flow_repository.dart';

class _Flow extends InventoryFlowRepository {
  @override
  Future<List<Map<String, dynamic>>> rows(String table) async => [];
}

class _Products extends InventoryNotifier {
  @override
  Future<List<InventoryItem>> build() async => [];
}

class _Lots extends LotNotifier {
  @override
  Future<List<ProductLot>> build() async => [];
}

class _Shelves extends ShelfNotifier {
  @override
  Future<List<Shelf>> build() async => [];
}

Future<void> _pump(
  WidgetTester tester, {
  Widget home = const WarehouseHomeScreen(),
  Map<String, List<Map<String, dynamic>>> rows = const {},
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        inventoryFlowRepositoryProvider.overrideWithValue(_Flow()),
        inventoryProvider.overrideWith(_Products.new),
        lotsProvider.overrideWith(_Lots.new),
        shelvesProvider.overrideWith(_Shelves.new),
        inventoryFlowRowsProvider.overrideWith(
          (ref, table) async => rows[table] ?? [],
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        home: home,
        routes: AppRouter.routes,
      ),
    ),
  );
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
    final token = [
      'header',
      base64Url
          .encode(
            utf8.encode(
              jsonEncode({
                'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
              }),
            ),
          )
          .replaceAll('=', ''),
      'signature',
    ].join('.');
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode({
        'access_token': token,
        'refresh_token': 'local',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': '00000000-0000-4000-8000-000000000001',
          'email': 'inventory@test.local',
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
  });
  setUp(() {
    OrganizationRepository.current = const OrganizationContext(
      empresaId: '00000000-0000-4000-8000-000000000010',
      sucursalId: '00000000-0000-4000-8000-000000000011',
      tipo: 'hospital',
      rol: 'inventario',
      administrador: false,
    );
  });
  tearDown(() => OrganizationRepository.current = null);
  tearDownAll(() async {
    await Supabase.instance.dispose();
  });
  testWidgets(
    'Recepción pide datos básicos y ofrece calendario sin guardar datos incompletos',
    (tester) async {
      await _pump(tester, home: const InventoryFlowScreen());
      await tester.tap(find.text('Recibir productos'));
      await tester.pumpAndSettle();
      expect(find.text('Proveedor *'), findsOneWidget);
      expect(find.text('Fecha y hora de operación'), findsOneWidget);
      await tester.tap(find.text('Fecha y hora de operación'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar borrador'));
      await tester.pumpAndSettle();
      expect(find.text('Recepción en borrador'), findsOneWidget);
      expect(
        find.textContaining('Completa proveedor, fecha, productos'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Registro muestra datos principales y conserva opciones avanzadas plegadas',
    (tester) async {
      await _pump(tester, home: const RegisterProductScreen());
      expect(find.text('Tipo de producto'), findsOneWidget);
      expect(find.text('Nombre del producto'), findsOneWidget);
      expect(find.text('Stock de seguridad').hitTestable(), findsNothing);
      await tester.ensureVisible(
        find.text('Opciones de almacenamiento y reposición'),
      );
      await tester.tap(find.text('Opciones de almacenamiento y reposición'));
      await tester.pumpAndSettle();
      expect(find.text('Stock de seguridad'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Las tareas del almacén abren la sección correspondiente', (
    tester,
  ) async {
    await _pump(tester);
    for (final task in {
      'Lotes': 'Recibir → revisar → ubicar',
      'Consultar inventario': 'Existencias por ubicación',
      'Nuevo movimiento': 'Preparar → despachar → recibir',
      'Ver historial': 'Sin registros',
      'Reposición': 'Gestionar pedidos confirmados',
    }.entries) {
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(WarehouseHomeScreen),
                  matching: find.byType(Scrollable),
                )
                .last,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(task.key),
        150,
        scrollable: find
            .descendant(
              of: find.byType(WarehouseHomeScreen),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(task.key));
      await tester.pumpAndSettle();
      expect(find.text(task.value), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(find.text('Flujo de inventario'), findsNothing);
  });

  testWidgets('El resumen integrado usa movimientos reales del período', (
    tester,
  ) async {
    await _pump(
      tester,
      rows: {
        'movimientos_inventario': [
          {
            'tipo': 'consumo',
            'cantidad': 3,
            'solicitado_en': DateTime.now().toIso8601String(),
            'motivo': 'Consumo registrado',
          },
          {
            'tipo': 'consumo',
            'cantidad': 2,
            'solicitado_en': DateTime.now()
                .subtract(const Duration(days: 31))
                .toIso8601String(),
          },
          {'tipo': 'ingreso', 'cantidad': 4, 'solicitado_en': null},
        ],
      },
    );
    final metrics = tester
        .widgetList<WarehouseMetricCard>(find.byType(WarehouseMetricCard))
        .toList();
    expect(metrics.map((metric) => metric.value), [null, null, null, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Una recepción validada lleva a existencias sin volver a registrarla',
    (tester) async {
      await _pump(
        tester,
        home: const InventoryFlowScreen(),
        rows: {
          'recepciones': [
            {'id': 'r1', 'estado': 'validada', 'proveedor': 'Proveedor A'},
          ],
        },
      );
      expect(find.text('Validar y ubicar'), findsNothing);
      await tester.tap(find.text('Ver existencias'));
      await tester.pumpAndSettle();
      expect(find.text('Existencias por ubicación'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Existencias muestra disponibilidad y permite desplegar trazabilidad',
    (tester) async {
      await _pump(
        tester,
        home: const InventoryFlowScreen(initialTab: 1),
        rows: {
          'stock_inventario': [
            {
              'id': 'e1',
              'producto_id': 'Producto A',
              'ubicacion_id': null,
              'cantidad': 10,
              'disponible': 6,
              'unidad_base': 'unidad',
              'estado': 'disponible',
              'numero_lote': 'L-1',
              'lote_id': 'l1',
              'proveedor': 'Proveedor A',
              'recepcion_id': 'r1',
              'costo_unitario': 2,
            },
          ],
        },
      );
      expect(find.textContaining('Disponible: 6 de 10 unidad'), findsOneWidget);
      expect(find.text('Origen y almacenamiento').hitTestable(), findsNothing);
      await tester.tap(find.textContaining('Disponible: 6 de 10 unidad'));
      await tester.pumpAndSettle();
      expect(
        find.text('Origen y almacenamiento').hitTestable(),
        findsOneWidget,
      );
      expect(find.textContaining('Recepción: r1'), findsOneWidget);
      await tester.ensureVisible(
        find.text('Reservar, revisar y otras acciones'),
      );
      await tester.tap(find.text('Reservar, revisar y otras acciones'));
      await tester.pumpAndSettle();
      expect(find.text('Reservar').hitTestable(), findsOneWidget);
      expect(find.text('Bloquear lote completo').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
