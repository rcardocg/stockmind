// Opt-in: run through database/tests/run_qr_tests.py, against a disposable DB.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// Existing Supabase transport dependency; only the HTTP layer is adapted to psql.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/inventory_item_model.dart';
import 'package:stockmind/models/inventory_qr.dart';
import 'package:stockmind/navigation/app_router.dart';
import 'package:stockmind/repositories/inventory_flow_repository.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/warehouse/inventory_qr_screen.dart';
import 'package:stockmind/services/supabase_service.dart';

import 'support/auth_storage.dart';

void main() {
  final env = Platform.environment;
  final database = env['STOCKMIND_QR_DATABASE'];
  testWidgets(
    'PostgreSQL: registro → QR → lectura → retiro → confirmación → stock y auditoría',
    (tester) async {
      final actor = env['STOCKMIND_QR_ACTOR']!;
      final company = env['STOCKMIND_QR_COMPANY']!;
      final branch = env['STOCKMIND_QR_BRANCH']!;
      final shelf = env['STOCKMIND_QR_SHELF']!;
      String quote(Object? value) =>
          "'${value.toString().replaceAll("'", "''")}'";
      Future<String> sql(String query, {bool authenticated = true}) async {
        final result = Process.runSync('psql', [
          '-X',
          '-q',
          '-h',
          '/tmp',
          '-p',
          env['STOCKMIND_TEST_PORT'] ?? '55440',
          '-U',
          'stockmind',
          '-d',
          database!,
          '-v',
          'ON_ERROR_STOP=1',
          '-Atc',
          '${authenticated ? "SET request.jwt.claim.sub=${quote(actor)}; SET ROLE authenticated;" : ''}$query',
        ]);
        if (result.exitCode != 0) throw StateError(result.stderr.toString());
        return result.stdout.toString().trim();
      }

      const tables = {
        'empresa',
        'inventario',
        'estanterias',
        'lotes',
        'stock_inventario',
        'recepciones',
        'recepcion_lineas',
        'traslados',
        'traslado_lineas',
        'movimientos_inventario',
        'pedidos_inventario',
        'reposicion_inventario',
      };
      const columns = {
        'id',
        'empresa_id',
        'producto_id',
        'id_producto',
        'sucursal_id',
        'is_active',
        'lote_id',
        'ubicacion_id',
      };
      final user = {
        'id': actor,
        'email': '$actor@test.local',
        'aud': 'authenticated',
        'role': 'authenticated',
        'email_confirmed_at': '2026-01-01T00:00:00Z',
        'created_at': '2026-01-01T00:00:00Z',
        'user_metadata': <String, dynamic>{},
      };
      final requests = <String>[];
      await Supabase.initialize(
        url: 'https://stockmind-test.local',
        publishableKey: 'public-test-only',
        authOptions: FlutterAuthClientOptions(
          localStorage: const EmptyLocalStorage(),
          pkceAsyncStorage: MemoryAuthStorage(),
          detectSessionInUri: false,
          autoRefreshToken: false,
        ),
        httpClient: MockClient((request) async {
          requests.add(request.url.path);
          try {
            Object response;
            if (request.url.path == '/auth/v1/user') {
              response = user;
            } else if (request.url.path.startsWith('/rest/v1/rpc/')) {
              final name = request.url.path.split('/').last;
              if (!{'inventario_operar', 'consultar_qr'}.contains(name))
                throw StateError('Unexpected RPC: $name');
              final params = Map<String, dynamic>.from(
                jsonDecode(request.body),
              );
              final arguments = params.entries
                  .map((e) {
                    if (!{
                      'p_id',
                      'p_accion',
                      'p_datos',
                      'p_empresa_id',
                      'p_sucursal_id',
                      'p_tipo',
                      'p_generar',
                    }.contains(e.key))
                      throw StateError('Unexpected parameter');
                    final type = e.key == 'p_datos'
                        ? 'jsonb'
                        : e.key == 'p_generar'
                        ? 'boolean'
                        : e.key.endsWith('_id') || e.key == 'p_id'
                        ? 'uuid'
                        : 'text';
                    return '${e.key}=>${quote(e.key == 'p_datos' ? jsonEncode(e.value) : e.value)}::$type';
                  })
                  .join(',');
              response = jsonDecode(
                await sql('select public.$name($arguments)'),
              );
            } else {
              final table = request.url.path.split('/').last;
              if (!tables.contains(table) || request.method != 'GET')
                throw StateError('Unexpected table or write');
              final filters = <String>[];
              for (final entry in request.url.queryParameters.entries) {
                if (!columns.contains(entry.key)) continue;
                if (entry.value.startsWith('eq.'))
                  filters.add(
                    '${entry.key}=${quote(entry.value.substring(3))}',
                  );
                if (entry.value.startsWith('in.('))
                  filters.add(
                    '${entry.key} in (${entry.value.substring(4, entry.value.length - 1).split(',').map(quote).join(',')})',
                  );
              }
              final rows = List<dynamic>.from(
                jsonDecode(
                  await sql(
                    "select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) from public.$table t ${filters.isEmpty ? '' : 'where ${filters.join(' and ')}'}",
                  ),
                ),
              );
              response =
                  (request.headers['accept'] ?? '').contains('vnd.pgrst.object')
                  ? rows.single
                  : rows;
            }
            return http.Response(
              jsonEncode(response),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          } catch (e) {
            return http.Response(
              jsonEncode({
                'code': 'P0001',
                'message': '$e',
                'details': null,
                'hint': null,
              }),
              400,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
        }),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        debugPrint('[QR-PG] disposing Supabase');
        await tester.runAsync(
          () => Supabase.instance.dispose().timeout(const Duration(seconds: 8)),
        );
        debugPrint('[QR-PG] disposed');
        OrganizationRepository.current = null;
      });
      final token =
          [
                {'alg': 'HS256', 'typ': 'JWT'},
                {
                  'sub': actor,
                  'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
                },
                'signature',
              ]
              .map(
                (p) => base64Url
                    .encode(utf8.encode(p is String ? p : jsonEncode(p)))
                    .replaceAll('=', ''),
              )
              .join('.');
      await Supabase.instance.client.auth.setInitialSession(
        jsonEncode({
          'access_token': token,
          'refresh_token': 'local-test',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': user,
        }),
      );
      final context = OrganizationContext(
        empresaId: company,
        sucursalId: branch,
        tipo: 'hospital',
        rol: 'inventario',
        administrador: false,
      );
      OrganizationRepository.current = context;
      // Use actual application services for registration and receipt, through real RPCs/RLS.
      final service = SupabaseService();
      final repository = InventoryFlowRepository();
      final suffix = DateTime.now().microsecondsSinceEpoch.toString();
      late InventoryItem product;
      late InventoryQr qr;
      await tester.runAsync(() async {
        product = await service.insertInventoryItem(
          InventoryItem(
            id: 'pending',
            sku: 'UI-$suffix',
            nombre: 'Medicamento UI',
            tipo: 'medicamento',
            requiereLote: true,
            requiereVencimiento: true,
            espacioUnitario: 1,
          ),
        );
        final receipt = await repository.execute(
          InventoryFlowRepository.operationId(),
          'guardar_recepcion',
          {
            'proveedor': 'UI',
            'fecha': DateTime.now().toUtc().toIso8601String(),
            'motivo': 'Ingreso UI',
            'lineas': [
              {
                'producto_id': product.id,
                'cantidad': 4,
                'unidad': 'unidad',
                'factor': 1,
                'costo_unitario': 1,
                'ubicacion_id': shelf,
                'numero_lote': 'UI-LOTE-$suffix',
                'vencimiento': DateTime.now()
                    .add(const Duration(days: 365))
                    .toUtc()
                    .toIso8601String(),
              },
            ],
          },
        );
        await repository.execute(
          InventoryFlowRepository.operationId(),
          'validar_recepcion',
          {'id': receipt['id']},
        );
        final lots = await service.getLots();
        qr = InventoryQr(
          type: InventoryQrType.lote,
          id: lots.singleWhere((l) => l.numeroLote == 'UI-LOTE-$suffix').id,
        );
      });
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            organizationContextProvider.overrideWith((ref) => context),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            routes: AppRouter.routes,
            home: const InventoryQrScreen(),
          ),
        ),
      );
      Future<void> settleDatabase() async {
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          });
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );
      }

      await settleDatabase();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      await tester.tap(find.textContaining('UI-LOTE-$suffix').last);
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      await tester.tap(find.text('Generar etiqueta QR'));
      await settleDatabase();
      expect(find.text(qr.value), findsOneWidget);
      expect(requests.contains('/rest/v1/rpc/consultar_qr'), isTrue);
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      late String before;
      await tester.runAsync(() async {
        before = await sql(
          'select count(*) from audit_logs',
          authenticated: false,
        );
      });
      await tester.tap(find.text('Leer etiqueta QR'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      await tester.enterText(find.byType(TextField), qr.value);
      await tester.tap(find.text('Leer código'));
      await settleDatabase();
      expect(find.textContaining('Disponible: 4'), findsOneWidget);
      await tester.runAsync(() async {
        expect(
          await sql('select count(*) from audit_logs', authenticated: false),
          before,
        );
      });
      await tester.tap(find.text('Registrar retiro'));
      await settleDatabase();
      expect(
        find.byType(AlertDialog),
        findsOneWidget,
        reason:
            tester
                .widgetList<Text>(find.byType(Text))
                .map((t) => t.data)
                .join(' | ') +
            '\nRequests: $requests',
      );
      Future<void> select(String label, String option) async {
        await tester.tap(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(DropdownButtonFormField<String>),
          ),
        );
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );
        await tester.tap(find.text(option).last);
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );
      }

      await select('Origen', 'ORIGEN');
      await select(
        'Equipo o lote específico (opcional para granel)',
        'UI-LOTE-$suffix · 4',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Cantidad'), '2');
      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo'),
        'Retiro confirmado UI',
      );
      await tester.tap(find.text('Confirmar salida'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
      expect(find.text('Confirmar operación de inventario'), findsOneWidget);
      await tester.runAsync(() async {
        expect(
          await sql(
            "select sum(cantidad) from stock_inventario where producto_id=${quote(product.id)}",
          ),
          '4',
        );
      });
      await tester.tap(find.text('Confirmar operación'));
      debugPrint('[QR-PG] confirmation sent');
      await settleDatabase();
      debugPrint('[QR-PG] UI settled after withdrawal');
      await tester.runAsync(() async {
        debugPrint('[QR-PG] checking committed balance');
        expect(
          await sql(
            "select sum(cantidad) from stock_inventario where producto_id=${quote(product.id)}",
          ),
          '2',
        );
        expect(
          await sql(
            "select count(*) from movimientos_inventario where tipo='consumo' and linea_id in(select id from recepcion_lineas where producto_id=${quote(product.id)})",
          ),
          '1',
        );
        expect(
          await sql(
            "select count(*)>0 from audit_logs where actor_usuario_id=${quote(actor)} and accion='consumo' and valor_anterior is not null and valor_nuevo is not null",
            authenticated: false,
          ),
          't',
        );
        debugPrint('[QR-PG] checking fresh QR lookup');
        expect(
          (await repository.resolveQr(qr))['existencias'][0]['cantidad'],
          2,
        );
      });
      debugPrint('[QR-PG] all assertions completed');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    skip: database == null,
  );
}
