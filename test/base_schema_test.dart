import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/main.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/auth/login_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const userId = '00000000-0000-4000-8000-000000000001';
  const company = '00000000-0000-4000-8000-000000000010';
  const branch = '00000000-0000-4000-8000-000000000011';
  const product = '00000000-0000-4000-8000-000000000020';
  const shelf = '00000000-0000-4000-8000-000000000030';
  const lot = '00000000-0000-4000-8000-000000000040';
  bool registered = false;
  final calls = <String>[];
  final companyRow = {
    'id': company,
    'nombre': 'Empresa de prueba',
    'codigo': 'EMP-1',
    'tipo': 'hospital',
    'is_active': true,
    'qr_tipos': ['producto', 'lote', 'estanteria'],
  };
  final branchRow = {
    'id': branch,
    'empresa_id': company,
    'nombre': 'Sede central',
    'codigo': 'SEDE-1',
    'is_active': true,
  };
  final catalog = {
    'productos': [
      {
        'id': product,
        'sku': 'SKU-1',
        'nombre': 'Producto existente',
        'empresa_id': company,
        'is_active': true,
      },
    ],
    'estanterias': [
      {
        'id': shelf,
        'codigo': 'E-1',
        'empresa_id': company,
        'sucursal_id': branch,
        'is_active': true,
      },
    ],
    'lotes': [
      {
        'id': lot,
        'id_producto': product,
        'id_estanteria': shelf,
        'numero_lote': 'L-1',
        'fecha_ingreso': '2026-01-01T00:00:00Z',
        'fecha_vencimiento': '2027-01-01T00:00:00Z',
        'empresa_id': company,
      },
    ],
    'qr_tipos': ['producto', 'lote', 'estanteria'],
  };
  setUp(() async {
    registered = false;
    calls.clear();
    OrganizationRepository.current = null;
    LoginScreen.recovering = false;
    await Supabase.initialize(
      url: 'https://base.test',
      publishableKey: 'public-test',
      httpClient: MockClient((request) async {
        final name = request.url.path.split('/').last;
        if (name == 'perfil_usuario') {
          return http.Response(
            '{"code":"PGRST202","message":"Missing RPC"}',
            404,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        Object result;
        if (name == 'crear_empresa_con_qr') {
          calls.add(name);
          expect(registered, isFalse);
          expect(body.keys.toSet(), {'p_datos', 'p_tipos'});
          expect(body['p_datos'], {
            'nombre': 'Prueba Nombre',
            'tipo': 'hospital',
            'sucursal': 'Sede central',
            'codigo_sucursal': 'SEDE-1',
            'direccion': 'Prueba Dirección',
            'departamento': 'Prueba Departamento',
            'municipio': 'Prueba Municipio',
          });
          expect(body['p_tipos'], ['lote', 'estanteria']);
          registered = true;
          result = {'empresa': companyRow, 'sucursal': branchRow};
        } else if (name == 'organizacion_operar') {
          final action = body['p_accion'];
          calls.add('$name/$action');
          if (action == 'consultar') {
            result = {
              'solo_consulta': true,
              'invitaciones_habilitadas': false,
              'empresas': registered ? [companyRow] : [],
              'sucursales': registered ? [branchRow] : [],
              'membresias': registered
                  ? [
                      {
                        'empresa_id': company,
                        'usuario_id': userId,
                        'rol': 'administrador',
                        'is_active': true,
                      },
                    ]
                  : [],
              'asignaciones': registered
                  ? [
                      {
                        'empresa_id': company,
                        'sucursal_id': branch,
                        'usuario_id': userId,
                        'rol': 'administrador_sucursal',
                        'is_active': true,
                      },
                    ]
                  : [],
            };
          } else {
            expect(['catalogo_qr', 'seleccionar_sucursal'], contains(action));
            expect(body['p_datos'], {
              'empresa_id': company,
              'sucursal_id': branch,
            });
            result = catalog;
          }
        } else if (name == 'warehouse_simple') {
          calls.add('$name/${body['p_accion']}');
          expect(body['p_accion'], 'consultar');
          expect(body['p_empresa_id'], company);
          expect(body['p_sucursal_id'], branch);
          result = {
            'productos': catalog['productos'],
            'ubicaciones': catalog['estanterias'],
            'lotes': catalog['lotes'],
            'movimientos': [],
          };
        } else if (name == 'consultar_qr') {
          calls.add(name);
          expect(body['p_empresa_id'], company);
          expect(body['p_sucursal_id'], branch);
          result = {
            ...catalog,
            'registro': (catalog['lotes'] as List).single,
            'existencias': [],
            'solo_consulta': true,
          };
        } else {
          throw StateError('Unexpected API call: ${request.url.path}');
        }
        return http.Response(
          jsonEncode(result),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    final token =
        'header.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600}))).replaceAll('=', '')}.signature';
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode({
        'access_token': token,
        'refresh_token': 'test',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': userId,
          'email': 'existing@local.test',
          'email_confirmed_at': '2026-01-01T00:00:00Z',
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
  });
  tearDown(() async {
    OrganizationRepository.current = null;
    await Supabase.instance.dispose();
  });
  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty)
      await tester.scrollUntilVisible(
        finder,
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Cuenta existente → empresa → sucursal → almacén sencillo → QR consultivo',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No tienes membresías activas'),
        findsOneWidget,
      );
      await tap(tester, find.text('Registrar mi empresa'));
      await tap(tester, find.text('Cancelar'));
      expect(calls.where((c) => c == 'crear_empresa_con_qr'), isEmpty);
      await tap(tester, find.text('Registrar mi empresa'));
      await tap(tester, find.text('Registrar empresa'));
      expect(find.text('Requerido'), findsNWidgets(4));
      expect(calls.where((c) => c == 'crear_empresa_con_qr'), isEmpty);
      for (final label in [
        'Nombre',
        'Dirección',
        'Departamento',
        'Municipio',
      ]) {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, 'Prueba $label');
      }
      expect(
        find.widgetWithText(DropdownButtonFormField<String>, 'Tipo'),
        findsNothing,
      );
      expect(find.text('Primera sucursal'), findsNothing);
      expect(find.text('Código de sucursal'), findsNothing);
      await tap(tester, find.text('Registrar empresa'));
      expect(calls.where((c) => c == 'crear_empresa_con_qr').length, 1);
      expect(find.text('Guardar preferencia'), findsNothing);
      expect(find.text('Registrar nueva clínica'), findsOneWidget);
      expect(find.text('Registrar bodega'), findsOneWidget);
      expect(OrganizationRepository.context.empresaId, company);
      expect(OrganizationRepository.context.sucursalId, branch);
      expect(find.text('Panel Administrador'), findsOneWidget);
      expect(find.text('Preparar organización'), findsNothing);
      expect(find.text('Crear sucursal'), findsNothing);
      expect(
        find.textContaining('Hospital y sede central SEDE-1 registrados'),
        findsOneWidget,
      );
      expect(OrganizationRepository.context.consultaOnly, isTrue);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Invitar personal'),
            )
            .onPressed,
        isNull,
      );
      await tap(tester, find.text('Inventario'));
      expect(find.text('Productos'), findsOneWidget);
      expect(find.text('Producto existente'), findsOneWidget);
      await tap(tester, find.text('Lotes'));
      expect(find.textContaining('Cantidad por verificar'), findsOneWidget);
      await tap(tester, find.text('Productos'));
      await tap(tester, find.text('Consultar etiquetas QR'));
      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.textContaining('L-1 ·').last);
      await tap(tester, find.text('Generar etiqueta QR'));
      expect(find.text('stockmind:v1:lote:$lot'), findsOneWidget);
      expect(find.textContaining('Ubicación registrada: E-1'), findsOneWidget);
      expect(find.text('Registrar retiro'), findsNothing);
      expect(find.text('Preparar traslado'), findsNothing);
      await tap(tester, find.text('Cerrar'));
      await tap(tester, find.text('Leer etiqueta QR'));
      await tester.enterText(find.byType(TextField), 'stockmind:v1:lote:$lot');
      await tap(tester, find.text('Leer código'));
      expect(find.text('Lote L-1'), findsOneWidget);
      expect(find.textContaining('Ubicación registrada: E-1'), findsOneWidget);
      expect(find.text('Registrar retiro'), findsNothing);
      expect(calls.where((c) => c == 'crear_empresa_con_qr').length, 1);
      await tap(tester, find.text('Cerrar'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Ver perfiles de desarrollo'));
      await tap(tester, find.text('Entrar como WAREHOUSE'));
      expect(
        find.text(OrganizationRepository.consultationNotice),
        findsNothing,
      );
      await tap(tester, find.text('Recibir productos'));
      await tap(tester, find.text('Recibir productos'));
      expect(find.text('Recepción en borrador'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
