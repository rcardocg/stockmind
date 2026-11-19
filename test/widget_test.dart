import 'dart:convert';

import 'support/auth_storage.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// Reuse the HTTP transport already installed by supabase_flutter for isolated tests.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockmind/main.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:stockmind/screens/warehouse/inventory_qr_screen.dart';
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/screens/organization/staff_agenda_screen.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/services/auth_service.dart';
import 'package:stockmind/screens/auth/login_screen.dart';

class MemoryStorage extends LocalStorage {
  String? value;
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => value != null;
  @override
  Future<String?> accessToken() async => value;
  @override
  Future<void> persistSession(String persistSessionString) async {
    value = persistSessionString;
  }

  @override
  Future<void> removePersistedSession() async {
    value = null;
  }
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryStorage storage;
  late List<String> requests;
  bool pendingInvitation = false, accepted = false;
  String? memberRole;
  bool companyAdmin = false;
  bool autoConfirmSignup = false;
  String? failedPath, failedCode;
  final requestUris = <Uri>[];
  const companyA = '00000000-0000-4000-8000-000000000010';
  const companyB = '00000000-0000-4000-8000-000000000020';
  const branchA = '00000000-0000-4000-8000-000000000011';
  const branchB = '00000000-0000-4000-8000-000000000012';
  const branchC = '00000000-0000-4000-8000-000000000021';
  final user = {
    'id': '00000000-0000-4000-8000-000000000001',
    'email': 'test@mail.com',
    'aud': 'authenticated',
    'role': 'authenticated',
    'email_confirmed_at': '2026-01-01T00:00:00Z',
    'created_at': '2026-01-01T00:00:00Z',
    'user_metadata': <String, dynamic>{},
  };
  String jwt() =>
      [
            {'alg': 'HS256', 'typ': 'JWT'},
            {
              'sub': user['id'],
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
  Map<String, dynamic> session() => {
    'access_token': jwt(),
    'refresh_token': 'local-refresh',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': user,
  };
  Future<void> initialize() async {
    await Supabase.initialize(
      url: 'https://stockmind-test.local',
      anonKey: 'public-local-test',
      httpClient: MockClient((request) async {
        requests.add(request.url.path);
        requestUris.add(request.url);
        if (request.url.path.endsWith('/perfil_usuario')) {
          return http.Response(
            '{"code":"PGRST202","message":"Missing RPC"}',
            404,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path == failedPath) {
          return http.Response(
            jsonEncode({
              'code': failedCode,
              'error_code': failedCode,
              'message': 'Objeto no disponible',
            }),
            404,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        Object response = [];
        if (memberRole != null) {
          final memberships = [
            for (final entry in [
              (companyA, branchA),
              (companyA, branchB),
              (companyB, branchC),
            ])
              {
                'empresa_id': entry.$1,
                'sucursal_id': entry.$2,
                'usuario_id': user['id'],
                'rol': memberRole,
                'is_active': true,
              },
          ];
          switch (request.url.path) {
            case '/rest/v1/empresa':
              response = [
                {
                  'id': companyA,
                  'codigo': 'A',
                  'nombre': 'Hospital de prueba',
                  'tipo': 'hospital',
                  'is_active': true,
                },
                {
                  'id': companyB,
                  'codigo': 'B',
                  'nombre': 'Segunda empresa',
                  'tipo': 'clinica',
                  'is_active': true,
                },
              ];
            case '/rest/v1/sucursales':
              response = [
                {
                  'id': branchA,
                  'empresa_id': companyA,
                  'nombre': 'Sede central',
                  'is_active': true,
                },
                {
                  'id': branchB,
                  'empresa_id': companyA,
                  'nombre': 'Sede norte',
                  'is_active': true,
                },
                {
                  'id': branchC,
                  'empresa_id': companyB,
                  'nombre': 'Segunda sede',
                  'is_active': true,
                },
              ];
            case '/rest/v1/usuarios_empresa':
              response = [
                for (final id in [companyA, companyB])
                  {
                    'empresa_id': id,
                    'usuario_id': user['id'],
                    'rol': companyAdmin ? 'administrador' : 'miembro',
                    'is_active': true,
                  },
              ];
            case '/rest/v1/usuarios_sucursales':
              response = memberships
                  .where(
                    (m) =>
                        request.url.queryParameters['empresa_id'] == null ||
                        request.url.queryParameters['empresa_id'] ==
                            'eq.${m['empresa_id']}',
                  )
                  .toList();
            case '/rest/v1/rpc/directorio_medicos':
            case '/rest/v1/rpc/directorio_pacientes':
              response = [];
          }
        }
        if (request.url.path == '/rest/v1/invitaciones_personal' &&
            pendingInvitation &&
            !accepted)
          response = [
            {
              'id': '00000000-0000-4000-8000-000000000002',
              'empresa_id': '00000000-0000-4000-8000-000000000010',
              'email': 'test@mail.com',
              'aceptado_en': null,
              'revocado': false,
              'vence_en': DateTime.now()
                  .add(const Duration(days: 1))
                  .toIso8601String(),
            },
          ];
        if (request.url.path == '/rest/v1/rpc/organizacion_operar') {
          final body = jsonDecode(request.body);
          if (body['p_accion'] == 'consultar')
            return http.Response(
              '{}',
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          expect(body['p_accion'], 'aceptar_invitacion');
          expect(body['p_datos'], {
            'id': '00000000-0000-4000-8000-000000000002',
          });
          accepted = true;
          response = {'empresa_id': '00000000-0000-4000-8000-000000000010'};
        }
        if (request.url.path == '/auth/v1/signup')
          response = autoConfirmSignup
              ? session()
              : {...user, 'email_confirmed_at': null};
        if (request.url.path == '/auth/v1/token') response = session();
        if (request.url.path == '/auth/v1/user') response = user;
        if (request.url.path == '/auth/v1/logout' ||
            request.url.path == '/auth/v1/recover')
          response = {};
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: storage,
        pkceAsyncStorage: MemoryAuthStorage(),
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
        detectSessionInUri: false,
      ),
    );
  }

  setUp(() async {
    storage = MemoryStorage();
    requests = [];
    pendingInvitation = false;
    accepted = false;
    memberRole = null;
    companyAdmin = false;
    autoConfirmSignup = false;
    failedPath = null;
    failedCode = null;
    requestUris.clear();
    OrganizationRepository.current = null;
    LoginScreen.recovering = false;
    await initialize();
  });
  tearDown(() async {
    await Supabase.instance.dispose();
    OrganizationRepository.current = null;
  });

  testWidgets('Registro solicita confirmación y no crea una membresía', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear una cuenta'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), 'test@mail.com');
    await tester.enterText(find.byType(TextField).at(1), 'test-password');
    await tester.tap(find.text('Registrarme'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confirma la cuenta'), findsOneWidget);
    expect(Supabase.instance.client.auth.currentSession, isNull);
    expect(requests.contains('/auth/v1/signup'), isTrue);
    expect(requests.any((p) => p.contains('/rest/v1/')), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Registro con confirmación automática continúa a organización', (
    tester,
  ) async {
    autoConfirmSignup = true;
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Crear una cuenta'));
    await tester.enterText(find.byType(TextField).first, 'test@mail.com');
    await tester.enterText(find.byType(TextField).last, 'test-password');
    await tapVisible(tester, find.text('Registrarme'));
    expect(Supabase.instance.client.auth.currentSession, isNotNull);
    expect(find.text('Registrar mi empresa'), findsOneWidget);
    expect(find.textContaining('confirma la cuenta'), findsNothing);
    expect(requests.contains('/auth/v1/signup'), isTrue);
    expect(requests.contains('/rest/v1/rpc/crear_empresa_con_qr'), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Enter en contraseña inicia sesión una sola vez', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'test@mail.com');
    await tester.enterText(find.byType(TextField).last, 'test-password');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Registrar mi empresa'), findsOneWidget);
    expect(Supabase.instance.client.auth.currentSession, isNotNull);
    expect(requests.where((path) => path == '/auth/v1/token'), hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final code in [
    'invalid_credentials',
    'email_not_confirmed',
    'over_request_rate_limit',
    'unexpected_failure',
  ]) {
    testWidgets(
      'Login muestra mensaje neutral sin detalles del servidor: $code',
      (tester) async {
        failedPath = '/auth/v1/token';
        failedCode = code;
        await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'test@mail.com');
        await tester.enterText(find.byType(TextField).last, 'test-password');
        await tapVisible(tester, find.text('Iniciar sesión'));
        expect(
          find.text(
            'Verifique que su correo y su contraseña hayan sido escritos correctamente',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Objeto no disponible'), findsNothing);
        expect(find.textContaining(code), findsNothing);
        expect(find.text('Procesando…'), findsNothing);
        expect(Supabase.instance.client.auth.currentSession, isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final role in <String?>[null, 'inventario']) {
    testWidgets('Invitaciones fallidas no alteran membresías: $role', (
      tester,
    ) async {
      memberRole = role;
      failedPath = '/rest/v1/invitaciones_personal';
      failedCode = 'PGRST205';
      await Supabase.instance.client.auth.setInitialSession(
        jsonEncode(session()),
      );
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No se pudieron cargar las invitaciones'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No tienes membresías activas'),
        role == null ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Registrar mi empresa'),
        role == null ? findsOneWidget : findsNothing,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      failedPath = null;
      await tapVisible(tester, find.text('Reintentar carga'));
      expect(
        find.textContaining('No se pudieron cargar las invitaciones'),
        findsNothing,
      );
      expect(requests.any((p) => p == '/auth/v1/signup'), isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'Error de membresías no se muestra como ausencia ni habilita alta',
    (tester) async {
      failedPath = '/rest/v1/usuarios_empresa';
      failedCode = '42501';
      await Supabase.instance.client.auth.setInitialSession(
        jsonEncode(session()),
      );
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'No se pudieron cargar la organización y las membresías',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('No tienes membresías activas'), findsNothing);
      expect(find.text('Registrar mi empresa'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Cuenta existente puede continuar alta de empresa; RPC ausente no se reintenta',
    (tester) async {
      failedPath = '/rest/v1/rpc/crear_empresa_con_qr';
      failedCode = 'PGRST202';
      await Supabase.instance.client.auth.setInitialSession(
        jsonEncode(session()),
      );
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Registrar mi empresa'));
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
      await tapVisible(tester, find.text('Registrar empresa'));
      expect(find.text('Preparar hospital'), findsNothing);
      expect(find.text('Preparar warehouse'), findsNothing);
      expect(
        find.textContaining('Esta solicitud no ejecutó la operación'),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(requests.where((p) => p == failedPath).length, 1);
      expect(requests.contains('/auth/v1/signup'), isFalse);
      expect(
        find.textContaining('Hospital y sede central SEDE-1 registrados'),
        findsNothing,
      );
      await tapVisible(tester, find.text('Reintentar carga'));
      expect(requests.where((p) => p == failedPath).length, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Auth informa cuenta existente y libera el formulario', (
    tester,
  ) async {
    failedPath = '/auth/v1/signup';
    failedCode = 'user_already_exists';
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Crear una cuenta'));
    await tester.enterText(find.byType(TextField).first, 'test@mail.com');
    await tester.enterText(find.byType(TextField).last, 'test-password');
    await tapVisible(tester, find.text('Registrarme'));
    expect(find.textContaining('La cuenta ya existe'), findsOneWidget);
    expect(find.text('Procesando…'), findsNothing);
    expect(requests.any((p) => p.startsWith('/rest/v1/')), isFalse);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Login de cuenta sin membresías muestra onboarding y permite salir',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'test@mail.com');
      await tester.enterText(find.byType(TextField).at(1), 'test-password');
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('Registrar mi empresa'), findsOneWidget);
      expect(
        find.textContaining('No tienes membresías activas'),
        findsOneWidget,
      );
      expect(requests.contains('/rest/v1/profiles'), isFalse);
      expect(OrganizationRepository.current, isNull);
      await tester.tap(find.byTooltip('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(Supabase.instance.client.auth.currentSession, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Una cuenta existente acepta la invitación desde onboarding', (
    tester,
  ) async {
    pendingInvitation = true;
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode(session()),
    );
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Invitación pendiente'),
      findsOneWidget,
      reason:
          'Requests: $requests; UI: ${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
    );
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
    expect(find.text('Aceptar'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'Restaurar sesión usa identidad de Auth sin requerir profiles',
    () async {
      final saved = jsonEncode(session());
      storage.value = saved;
      await Supabase.instance.dispose();
      await initialize();
      final restored = await SupabaseAuthService().getCurrentUser();
      expect(restored?.email, 'test@mail.com');
      expect(OrganizationRepository.current, isNull);
      expect(requests.contains('/rest/v1/profiles'), isFalse);
    },
  );
  testWidgets('Recuperación presenta cambio de contraseña y conserva sesión', (
    tester,
  ) async {
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode(session()),
    );
    LoginScreen.recovering = true;
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    expect(find.text('Restablecer contraseña'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'new-password');
    await tester.tap(find.text('Guardar contraseña'));
    await tester.pumpAndSettle();
    expect(requests.contains('/auth/v1/user'), isTrue);
    expect(find.text('Registrar mi empresa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> selectCompany(WidgetTester tester, String name) async {
    await tapVisible(
      tester,
      find.byType(DropdownButtonFormField<String>).first,
    );
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  Future<void> selectBranch(WidgetTester tester, String name) async {
    await tapVisible(
      tester,
      find.byType(DropdownButtonFormField<String>).at(1),
    );
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  testWidgets('Configuración conserva el selector en el árbol accesible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(LoginScreen)))
        .pushNamed(RouteNames.settings);
    await tester.pumpAndSettle();
    var tree = '';
    tester.binding.rootPipelineOwner.visitChildren((owner) {
      tree += owner.semanticsOwner?.rootSemanticsNode?.toStringDeep() ?? '';
    });
    for (final label in ['Claro', 'Oscuro', 'Sistema', 'Apariencia']) {
      expect(tree, contains(label));
    }
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Login y registro recuperan marca y control de contraseña en móvil',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      expect(find.byType(Card), findsOneWidget);
      expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
      expect(find.byIcon(Icons.email_outlined), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient ==
                  AppTheme.authGradient(
                    tester.element(find.byType(LoginScreen)),
                  ),
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField).last, 'local-password');
      await tapVisible(tester, find.byTooltip('Mostrar contraseña'));
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
      await tapVisible(tester, find.byTooltip('Ocultar contraseña'));
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isTrue,
      );
      await tapVisible(tester, find.text('Crear una cuenta'));
      expect(find.text('Crear cuenta'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Mostrar contraseña'));
      expect(
        tester.widget<TextField>(find.byType(TextField).last).obscureText,
        isFalse,
      );
      await tapVisible(tester, find.text('Ya tengo cuenta'));
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final role in ['inventario', 'medico']) {
    for (final size in [const Size(360, 800), const Size(1280, 900)]) {
      testWidgets(
        'Router real: login → organización → $role → cambio de contexto (${size.width})',
        (tester) async {
          memberRole = role;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).first, 'test@mail.com');
          await tester.enterText(find.byType(TextField).last, 'local-password');
          await tapVisible(tester, find.text('Iniciar sesión'));
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.text('Mi organización'),
            ),
            findsOneWidget,
          );
          await selectCompany(tester, 'A · Hospital de prueba');
          await selectBranch(tester, 'Sede central');
          expect(OrganizationRepository.current?.sucursalId, branchA);
          expect(find.text('Invitar personal'), findsNothing);
          expect(find.text('Crear sucursal'), findsNothing);
          expect(find.text('Registro administrativo y agenda'), findsNothing);
          final module = role == 'inventario'
              ? 'Inventario'
              : 'Mis pacientes y consultas';
          expect(
            find.text(
              role == 'inventario' ? 'Mis pacientes y consultas' : 'Inventario',
            ),
            findsNothing,
          );
          if (role == 'inventario') {
            expect(find.byType(WarehouseHomeScreen), findsOneWidget);
            expect(find.text('No disponible por sucursal'), findsNWidgets(3));
            await tapVisible(tester, find.text('Etiquetas QR'));
            expect(find.byType(InventoryQrScreen), findsOneWidget);
            Navigator.of(tester.element(find.byType(InventoryQrScreen))).pop();
            await tester.pumpAndSettle();
          } else {
            expect(find.byType(ClinicHomeScreen), findsOneWidget);
            expect(find.text('Pendientes'), findsOneWidget);
            final query = requestUris.lastWhere(
              (u) => u.path == '/rest/v1/citas',
            );
            expect(query.queryParameters['empresa_id'], 'eq.$companyA');
            expect(query.queryParameters['sucursal_id'], 'eq.$branchA');
          }
          final moduleFinder = role == 'inventario'
              ? find.byType(WarehouseHomeScreen)
              : find.byType(ClinicHomeScreen);
          Navigator.of(tester.element(moduleFinder)).pop();
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.text('Mi organización'),
            ),
            findsOneWidget,
          );
          await selectBranch(tester, 'Sede norte');
          expect(OrganizationRepository.current?.sucursalId, branchB);
          Navigator.of(tester.element(moduleFinder)).pop();
          await tester.pumpAndSettle();
          await selectCompany(tester, 'B · Segunda empresa');
          expect(OrganizationRepository.current, isNull);
          expect(find.text(module), findsNothing);
          await selectBranch(tester, 'Segunda sede');
          expect(OrganizationRepository.current?.empresaId, companyB);
          expect(OrganizationRepository.current?.sucursalId, branchC);
          expect(moduleFinder, findsOneWidget);
          // The real router must still reject the other module.
          Navigator.of(tester.element(moduleFinder)).pushNamed(
            role == 'inventario'
                ? RouteNames.CLINIC_HOME
                : RouteNames.WAREHOUSE_HOME,
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Acceso no autorizado. Regrese a Mi organización.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  for (final admin in [false, true]) {
    testWidgets(
      'Agenda adaptada respeta acciones de ${admin ? 'administrador' : 'secretaría'}',
      (tester) async {
        memberRole = admin ? 'administrador_sucursal' : 'secretaria';
        companyAdmin = admin;
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await Supabase.instance.client.auth.setInitialSession(
          jsonEncode(session()),
        );
        await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
        await tester.pumpAndSettle();
        await selectCompany(tester, 'A · Hospital de prueba');
        await selectBranch(tester, 'Sede central');
        expect(find.text('Inventario'), findsNothing);
        expect(find.text('Mis pacientes y consultas'), findsNothing);
        if (admin) {
          expect(find.text('Panel Administrador'), findsOneWidget);
          expect(find.text('Registrar mi empresa'), findsNothing);
          expect(find.text('Invitar personal'), findsOneWidget);
          await tapVisible(
            tester,
            find.text('Registro administrativo y agenda'),
          );
        }
        expect(find.byType(StaffAgendaScreen), findsOneWidget);
        expect(find.text('Agendar'), admin ? findsNothing : findsOneWidget);
        expect(
          find.text('Motivo administrativo'),
          admin ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('Registrar paciente y asignarlo a este médico'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
