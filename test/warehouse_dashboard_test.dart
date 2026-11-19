import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/providers/inventory_flow_provider.dart';
import 'package:stockmind/repositories/simple_warehouse_repository.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:stockmind/widgets/warehouse_bento.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

// Isolated fixtures exercise presentation only; no production data or writes.
Map<String, dynamic> snapshot() {
  final today = DateUtils.dateOnly(DateTime.now());
  String day(int offset) =>
      today.add(Duration(days: offset)).toIso8601String().split('T').first;
  return {
    'productos': [
      {'id': 'product', 'nombre': 'Producto de prueba'},
    ],
    'ubicaciones': [
      {'id': 'shelf', 'codigo': 'A-1'},
    ],
    'lotes': [
      for (final entry in [
        ('today', day(0)),
        ('edge', day(30)),
        ('later', day(31)),
        ('expired', day(-1)),
        ('missing', null),
        ('invalid', '2026-02-30'),
      ])
        {
          'id': entry.$1,
          'id_producto': 'product',
          'numero_lote': entry.$1,
          'fecha_vencimiento': entry.$2,
        },
    ],
    'movimientos': [
      {
        'tipo': 'ingreso',
        'cantidad': 12,
        'estado': 'ejecutado',
        'fecha_operacion': day(-1),
        'lote_id': 'today',
        'destino_id': 'shelf',
        'motivo': 'Motivo conservado',
        'especificaciones': 'Detalle conservado',
      },
    ],
  };
}

Future<void> pumpDashboard(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  bool dark = false,
  bool simple = true,
  double textScale = 1,
  Future<Map<String, dynamic>> Function()? load,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        developmentRoleProvider.overrideWith((ref) => UserRole.WAREHOUSE),
        inventoryConsultationOnlyProvider.overrideWith((ref) => simple),
        simpleWarehouseProvider.overrideWith(
          (ref) => load?.call() ?? Future.value(snapshot()),
        ),
        inventoryFlowRowsProvider.overrideWith((ref, table) async {
          expect(
            simple,
            isFalse,
            reason: 'Simple dashboard must not read the legacy engine',
          );
          expect(table, 'movimientos_inventario');
          return [];
        }),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        routes: {
          for (final route in [
            RouteNames.REGISTER_MOVEMENT,
            RouteNames.WAREHOUSE_STOCK,
            RouteNames.INVENTORY_QR,
          ])
            route: (_) => Scaffold(body: Text('Destino: $route')),
        },
        home: const WarehouseHomeScreen(),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://dashboard.test',
      publishableKey: 'local-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  for (final size in const [
    Size(1440, 900),
    Size(1280, 800),
    Size(768, 1024),
    Size(390, 844),
  ]) {
    for (final dark in [false, true]) {
      for (final simple in [true, false]) {
        testWidgets('Bento $size dark=$dark simple=$simple', (tester) async {
          await pumpDashboard(tester, size: size, dark: dark, simple: simple);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(TabBar), findsNothing);
          final metrics = tester
              .widgetList<WarehouseMetricCard>(find.byType(WarehouseMetricCard))
              .toList();
          expect(
            metrics.map((metric) => metric.value).toList(),
            simple ? [1, 6, 2, 1] : [null, null, null, 0],
          );
          await tester.scrollUntilVisible(
            find.text('Ver lotes'),
            350,
            scrollable: find
                .descendant(
                  of: find.byType(WarehouseHomeScreen),
                  matching: find.byType(Scrollable),
                )
                .last,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (simple) {
            expect(find.text('today'), findsOneWidget);
            expect(find.text('edge'), findsOneWidget);
            expect(find.text('later'), findsNothing);
            expect(find.textContaining('Motivo conservado'), findsOneWidget);
            expect(find.textContaining('Detalle conservado'), findsOneWidget);
          }
        });
      }
    }
  }

  testWidgets('Loading, failure, retry and empty are distinct', (tester) async {
    final pending = Completer<Map<String, dynamic>>();
    var calls = 0;
    await pumpDashboard(
      tester,
      load: () {
        calls++;
        return calls == 1
            ? pending.future
            : Future.value({
                'productos': [],
                'lotes': [],
                'ubicaciones': [],
                'movimientos': [],
              });
      },
    );
    expect(find.text('Cargando movimientos…'), findsOneWidget);
    pending.completeError(StateError('RPC not installed'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudieron cargar los movimientos.'), findsOneWidget);
    expect(
      tester
          .widgetList<WarehouseMetricCard>(find.byType(WarehouseMetricCard))
          .every((m) => m.value == null),
      isTrue,
    );
    await tester.tap(find.text('Reintentar').first);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(
      find.text('Todavía no hay movimientos registrados.'),
      findsOneWidget,
    );
    expect(
      find.text('Sin vencimientos registrados en este período.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final entry in [
    ('Nuevo movimiento', RouteNames.REGISTER_MOVEMENT),
    ('Consultar inventario', RouteNames.WAREHOUSE_STOCK),
    ('Leer etiqueta QR', RouteNames.INVENTORY_QR),
  ]) {
    testWidgets('${entry.$1} reuses ${entry.$2}', (tester) async {
      await pumpDashboard(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.$1));
      await tester.pumpAndSettle();
      expect(find.text('Destino: ${entry.$2}'), findsOneWidget);
    });
  }

  testWidgets('Mobile with enlarged text remains usable', (tester) async {
    await pumpDashboard(tester, size: const Size(390, 844), textScale: 2);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Leer etiqueta QR'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(WarehouseHomeScreen),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(tester.takeException(), isNull);
  });
}
