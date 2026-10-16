/// ═════════════════════════════════════════════
/// FILE: inventory_qr_test.dart
/// PURPOSE: Verificar formato QR, lectura manual y consulta sin servicios externos
/// STATUS: READY
/// NEXT PHASE: Verificar lectura física en dispositivos con cámara
/// ═════════════════════════════════════════════
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:stockmind/services/inventory_qr_export.dart';
import 'package:stockmind/widgets/qr_configuration_dialog.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/inventory_item_model.dart';
import 'package:stockmind/models/inventory_qr.dart';
import 'package:stockmind/models/product_lot_model.dart';
import 'package:stockmind/models/shelf_model.dart';
import 'package:stockmind/providers/app_providers.dart';
import 'package:stockmind/screens/warehouse/inventory_qr_screen.dart';
import 'package:stockmind/screens/warehouse/qr_scanner_screen.dart';
import 'package:stockmind/screens/warehouse/register_movement_screen.dart';
import 'package:stockmind/services/supabase_service.dart';
import 'package:stockmind/providers/inventory_flow_provider.dart';
import 'package:stockmind/repositories/inventory_flow_repository.dart';

// Datos exclusivamente de test; la aplicación no crea registros sintéticos.
const _lotId = '12345678-1234-4234-8234-123456789abc';
const _shelfId = '12345678-1234-4234-8234-123456789def';
const _destinationId = '12345678-1234-4234-8234-123456789aaa';

class _SlowCamera extends MobileScannerPlatform {
  final starts = <Completer<MobileScannerViewAttributes>>[];
  int stops = 0;
  int disposals = 0;
  bool active = false;
  Completer<void>? pendingStop;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) {
    final pending = Completer<MobileScannerViewAttributes>();
    starts.add(pending);
    return pending.future.then((attributes) {
      active = true;
      return attributes;
    });
  }

  @override
  Widget buildCameraView() => const SizedBox();
  @override
  Future<void> stop() async {
    stops++;
    await pendingStop?.future;
    active = false;
  }

  @override
  Future<void> dispose() async {
    disposals++;
    active = false;
  }
}

class _ReadOnlyWarehouse extends SupabaseService {
  final bool fail;
  _ReadOnlyWarehouse({this.fail = false});

  @override
  Future<List<InventoryItem>> getInventoryItems() async => [];

  @override
  Future<List<Shelf>> getShelves() async {
    if (fail) throw Exception('Sin conexión');
    return [Shelf(id: _shelfId, codigo: 'TEST-01')];
  }

  @override
  Future<List<ProductLot>> getLots() async => [
    ProductLot(
      id: _lotId,
      idProducto: _shelfId,
      idEstanteria: _shelfId,
      numeroLote: 'TEST-LOTE',
      fechaIngreso: DateTime.utc(2026, 1, 1),
    ),
  ];
}

class _MovementWarehouse extends _ReadOnlyWarehouse {
  int writes = 0;

  @override
  Future<List<InventoryItem>> getInventoryItems() async => [
    InventoryItem(
      id: _shelfId,
      sku: 'TEST-SKU',
      nombre: 'Medicamento de prueba',
    ),
  ];

  @override
  Future<List<Shelf>> getShelves() async => [
    Shelf(id: _shelfId, codigo: 'TEST-01'),
    Shelf(id: _destinationId, codigo: 'TEST-02'),
  ];

  @override
  Future<void> updateLot(ProductLot lot) async => writes++;
}

class _QrRepository extends InventoryFlowRepository {
  final bool fail;
  _QrRepository({this.fail = false});
  Set<InventoryQrType> types = {
    InventoryQrType.lote,
    InventoryQrType.estanteria,
    InventoryQrType.producto,
  };
  @override
  Future<Set<InventoryQrType>> qrTypes() async => types;
  @override
  Future<Map<String, dynamic>> resolveQr(
    InventoryQr qr, {
    bool generate = false,
  }) async {
    if (fail) throw Exception('Sin conexión');
    if (generate && !types.contains(qr.type))
      throw const FormatException('Tipo no habilitado');
    final record = switch (qr.type) {
      InventoryQrType.producto when qr.id == _shelfId => {
        'id': _shelfId,
        'sku': 'TEST-SKU',
        'nombre': 'Medicamento de prueba',
      },
      InventoryQrType.lote when qr.id == _lotId => {
        'id': _lotId,
        'id_producto': _shelfId,
        'numero_lote': 'TEST-LOTE',
        'revision_pendiente': true,
        'fecha_vencimiento': '2027-10-15',
      },
      InventoryQrType.estanteria
          when [_shelfId, _destinationId].contains(qr.id) =>
        {
          'id': qr.id,
          'codigo': qr.id == _shelfId ? 'TEST-01' : 'TEST-02',
          'is_active': true,
        },
      _ => throw const FormatException(
        'QR no disponible en esta organización o sin permiso',
      ),
    };
    return {
      'registro': record,
      'existencias': <Map<String, dynamic>>[],
      'productos': [
        {'id': _shelfId, 'nombre': 'Medicamento de prueba'},
      ],
      'estanterias': <Map<String, dynamic>>[],
      'qr_tipos': types.map((t) => t.key).toList(),
    };
  }
}

class _FlowRepository extends _QrRepository {
  final commands = <(String, String, Map<String, dynamic>)>[];
  @override
  Future<List<Map<String, dynamic>>> rows(String table) async => [];
  @override
  Future<Map<String, dynamic>> execute(
    String id,
    String action,
    Map<String, dynamic> data,
  ) async {
    commands.add((id, action, Map.of(data)));
    if (commands.length == 1) throw Exception('Conexión interrumpida');
    return {'id': id};
  }
}

Future<void> _openQr(WidgetTester tester, {bool fail = false}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        inventoryFlowRepositoryProvider.overrideWithValue(
          _QrRepository(fail: fail),
        ),
        supabaseServiceProvider.overrideWithValue(
          _ReadOnlyWarehouse(fail: fail),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        home: const InventoryQrScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _read(WidgetTester tester, String value) async {
  await tester.tap(find.text('Leer etiqueta QR'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), value);
  await tester.ensureVisible(find.text('Leer código'));
  await tester.tap(find.text('Leer código'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Traslado integrado valida QR y conserva la clave al reintentar',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final warehouse = _MovementWarehouse();
      final flow = _FlowRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            supabaseServiceProvider.overrideWithValue(warehouse),
            inventoryFlowRepositoryProvider.overrideWithValue(flow),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const RegisterMovementScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preparar traslado'));
      await tester.pumpAndSettle();
      Future<void> select(String label, String option) async {
        await tester.tap(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(DropdownButtonFormField<String>),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(option).last);
        await tester.pumpAndSettle();
      }

      await select('Producto', 'Medicamento de prueba · unidad');
      await select('Origen', 'TEST-01');
      await tester.tap(find.text('Escanear estantería destino'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'stockmind:v1:estanteria:$_shelfId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.text('El destino debe ser distinto del origen'),
        findsOneWidget,
      );
      await tester.tap(find.text('Escanear estantería destino'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'stockmind:v1:estanteria:$_destinationId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('TEST-02'), findsOneWidget);
      await tester.tap(find.text('Escanear estantería destino'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'stockmind:v1:estanteria:$_shelfId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Guardar traslado en borrador'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Escanear estantería destino'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'stockmind:v1:estanteria:$_destinationId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Cantidad'), '2');
      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo'),
        'Reposición',
      );
      expect(flow.commands, isEmpty);
      await tester.tap(find.text('Guardar traslado en borrador'));
      await tester.pumpAndSettle();
      expect(flow.commands, isEmpty);
      await tester.tap(find.text('Confirmar operación'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar la misma operación'), findsOneWidget);
      expect(flow.commands.length, 1);
      await tester.tap(find.text('Reintentar la misma operación'));
      await tester.pumpAndSettle();
      expect(flow.commands.length, 2);
      expect(flow.commands[0].$1, flow.commands[1].$1);
      expect(flow.commands[0].$2, 'crear_traslado');
      expect(flow.commands[0].$3['destino_id'], _destinationId);
      expect(flow.commands[0].$3['cantidad'], 2);
      expect(warehouse.writes, 0);
      expect(find.text('Reintentar la misma operación'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cerrar durante el inicio espera y libera la cámara antes de permitir reabrir',
    (tester) async {
      final previousPlatform = MobileScannerPlatform.instance;
      final camera = _SlowCamera();
      MobileScannerPlatform.instance = camera;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        MobileScannerPlatform.instance = previousPlatform;
        MobileScannerController.resetPlatformSessionOwner();
        debugDefaultTargetPlatformOverride = null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const QrScannerScreen(),
        ),
      );
      await tester.tap(find.text('Activar cámara'));
      await tester.pump();
      await tester.pump();
      expect(camera.starts, hasLength(1));
      await tester.tap(find.text('Cerrar cámara'));
      await tester.pump();
      expect(find.text('Cerrando cámara…'), findsOneWidget);
      expect(find.text('Activar cámara'), findsNothing);
      expect(camera.disposals, 0);

      const attributes = MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.unavailable,
        size: Size(640, 480),
      );
      camera.starts.first.complete(attributes);
      await tester.pumpAndSettle();
      expect(camera.stops, 1);
      expect(camera.disposals, 1);
      expect(camera.active, isFalse);
      expect(find.byType(MobileScanner), findsNothing);

      await tester.tap(find.text('Activar cámara'));
      await tester.pump();
      await tester.pump();
      expect(camera.starts, hasLength(2));
      camera.starts.last.complete(attributes);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar cámara'));
      await tester.pumpAndSettle();
      expect(camera.active, isFalse);
      expect(camera.stops, 2);
      expect(camera.disposals, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      debugDefaultTargetPlatformOverride = null;
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'La lectura de destino rechaza lotes y libera la cámara antes de salir',
    (tester) async {
      final previousPlatform = MobileScannerPlatform.instance;
      final camera = _SlowCamera();
      MobileScannerPlatform.instance = camera;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() {
        MobileScannerPlatform.instance = previousPlatform;
        MobileScannerController.resetPlatformSessionOwner();
        debugDefaultTargetPlatformOverride = null;
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<InventoryQr>(
                    builder: (_) => const QrScannerScreen(
                      expectedType: InventoryQrType.estanteria,
                    ),
                  ),
                ),
                child: const Text('Abrir destino'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir destino'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Activar cámara'));
      await tester.pump();
      await tester.pump();
      camera.starts.single.complete(
        const MobileScannerViewAttributes(
          cameraDirection: CameraFacing.back,
          currentTorchMode: TorchState.unavailable,
          size: Size(640, 480),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'stockmind:v1:lote:$_lotId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('Escanea el QR'), findsOneWidget);
      expect(camera.active, isTrue);

      camera.pendingStop = Completer<void>();
      await tester.enterText(
        find.byType(TextField),
        'stockmind:v1:estanteria:$_shelfId',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(camera.stops, 1);
      expect(camera.disposals, 0);
      expect(find.byType(MobileScanner), findsOneWidget);
      camera.pendingStop!.complete();
      await tester.pumpAndSettle();
      expect(camera.active, isFalse);
      expect(camera.disposals, 1);
      expect(find.text('Abrir destino'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
      expect(tester.takeException(), isNull);
    },
  );

  test('Generación y lectura conservan tipo e ID de ambos registros', () {
    for (final type in InventoryQrType.values) {
      final qr = InventoryQr(type: type, id: _lotId.toUpperCase());
      final read = InventoryQr.parse(' ${qr.value}\r\n');
      expect(read.type, type);
      expect(read.id, _lotId);
      expect(read.value, 'stockmind:v1:${type.key}:$_lotId');
    }
  });

  test(
    'Rechaza etiquetas ajenas, versiones desconocidas e IDs malformados',
    () {
      for (final value in [
        '',
        _lotId,
        'https://example.com',
        'otro:v1:lote:$_lotId',
        'stockmind:v2:lote:$_lotId',
        'stockmind:v1:movimiento:$_lotId',
        'stockmind:v1:lote:invalido',
        'stockmind:v1:lote:$_lotId:extra',
      ]) {
        expect(() => InventoryQr.parse(value), throwsFormatException);
      }
      expect(
        () => InventoryQr(type: InventoryQrType.lote, id: 'invalido'),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'Genera una etiqueta solo tras resolver el registro persistido (RPC simulada)',
    (tester) async {
      await _openQr(tester);
      expect(
        find.widgetWithText(FilledButton, 'Generar etiqueta QR'),
        findsOneWidget,
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('TEST-LOTE ·').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generar etiqueta QR'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('stockmind:v1:lote:$_lotId'), findsOneWidget);
      expect(
        find.textContaining('Pendiente de revisión histórica'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('La lectura manual consulta una estantería existente', (
    tester,
  ) async {
    await _openQr(tester);
    await _read(tester, 'stockmind:v1:estanteria:$_shelfId');
    expect(find.text('Estantería TEST-01'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Una etiqueta válida de un registro ausente muestra el error', (
    tester,
  ) async {
    await _openQr(tester);
    await _read(tester, 'stockmind:v1:lote:$_shelfId');
    expect(
      find.text('QR no disponible en esta organización o sin permiso'),
      findsOneWidget,
    );
    expect(find.byType(QrImageView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Un QR ajeno conserva el lector abierto y permite corregirlo', (
    tester,
  ) async {
    await _openQr(tester);
    await _read(tester, 'https://example.com');
    expect(
      find.text('Usa una etiqueta QR de StockMind versión 1.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'stockmind:v1:lote:$_lotId');
    await tester.tap(find.text('Leer código'));
    await tester.pumpAndSettle();
    expect(find.text('Lote TEST-LOTE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Si falla la consulta no presenta un QR como encontrado', (
    tester,
  ) async {
    await _openQr(tester, fail: true);
    await _read(tester, 'stockmind:v1:estanteria:$_shelfId');
    expect(find.textContaining('No se pudo consultar el QR.'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test('La etiqueta PDF contiene un documento descargable sin consultas ni escrituras', () async {
    final bytes = await buildInventoryQrPdf(
      InventoryQr(type: InventoryQrType.producto, id: _shelfId),
      'Producto TEST',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
  testWidgets(
    'Configuración obliga a elegir tipos válidos y permite combinado',
    (tester) async {
      Set<InventoryQrType>? selection;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selection = await showQrConfiguration(context);
              },
              child: const Text('Configurar'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Configurar'));
      await tester.pumpAndSettle();
      expect(
        find.text('¿Cómo utilizarás los códigos QR en tu inventario?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Productos'));
      await tester.pump();
      await tester.tap(find.text('Guardar preferencia'));
      await tester.pumpAndSettle();
      expect(selection, {InventoryQrType.producto});
      await tester.tap(find.text('Configurar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Combinado'));
      await tester.pump();
      await tester.tap(find.text('Guardar preferencia'));
      await tester.pumpAndSettle();
      expect(selection!.length, greaterThan(1));
    },
  );
  testWidgets(
    'Configuración de productos oculta generación de otros tipos y muestra exportación',
    (tester) async {
      final repository = _QrRepository()..types = {InventoryQrType.producto};
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            supabaseServiceProvider.overrideWithValue(_MovementWarehouse()),
            inventoryFlowRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const InventoryQrScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'Producto'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Lote'), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TEST-SKU · Medicamento de prueba').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Generar etiqueta QR'));
      await tester.tap(find.text('Generar etiqueta QR'));
      await tester.pumpAndSettle();
      expect(find.text('stockmind:v1:producto:$_shelfId'), findsOneWidget);
      expect(find.text('Descargar PDF'), findsOneWidget);
      expect(find.text('Imprimir'), findsOneWidget);
      expect(find.text('Registrar ingreso'), findsOneWidget);
    },
  );
}
