import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/config/theme_preference.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/models/user_model.dart' as model;
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/providers/auth_provider.dart';
import 'package:stockmind/providers/user_presentation_provider.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/settings/settings_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

model.User identity() => model.User(
  id: 'settings-user',
  email: 'account@local.test',
  firstName: 'Cuenta',
  lastName: 'de prueba',
  role: UserRole.ADMIN,
);

class _Auth extends AuthNotifier {
  _Auth(this.user);
  final model.User? user;
  @override
  model.User? build() => user;
  @override
  Future<void> logout() async => state = null;
  void clear() => state = null;
  void replace(model.User user) => state = user;
}

OrganizationContext organization({
  String role = 'lector',
  bool admin = false,
  bool simple = false,
  bool clinic = true,
  String company = 'company',
}) => OrganizationContext(
  empresaId: company,
  sucursalId: 'branch',
  tipo: 'hospital',
  rol: role,
  administrador: admin,
  consultaOnly: simple,
  clinicaDisponible: clinic,
  empresaNombre: company,
  sucursalNombre: 'Sucursal activa',
);

void main() {
  final requests = <http.Request>[];
  bool failRecovery = false;
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://settings.test',
      publishableKey: 'local-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        expect(request.url.path, '/auth/v1/recover');
        return http.Response(
          failRecovery ? '{"msg":"Unavailable"}' : '{}',
          failRecovery ? 400 : 200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());
  setUp(() async {
    requests.clear();
    failRecovery = false;
    SharedPreferences.setMockInitialValues({});
    await themePreference.load();
  });

  Future<ProviderContainer> pump(
    WidgetTester tester,
    OrganizationContext? context, {
    bool signedIn = true,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _Auth(signedIn ? identity() : null)),
        organizationContextProvider.overrideWith((ref) => context),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const SettingsScreen(),
          routes: {
            for (final route in [
              RouteNames.ADMIN_DASHBOARD,
              RouteNames.INVENTORY_LIST,
              RouteNames.SHELVES,
              RouteNames.INVENTORY_QR,
              RouteNames.clinicalForms,
              RouteNames.LOGIN,
            ])
              route: (_) => Scaffold(body: Text('Destino: $route')),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  for (final entry in [
    (organization(role: 'medico'), false, false, true),
    (organization(role: 'medico', clinic: false), false, false, false),
    (organization(role: 'inventario'), false, true, false),
    (organization(admin: true), true, false, false),
    (organization(admin: true, simple: true), true, true, false),
    (organization(role: 'medico', admin: true), true, false, true),
    (organization(role: 'administrador_sucursal'), false, false, false),
    (organization(), false, false, false),
  ]) {
    testWidgets(
      'Capabilities role=${entry.$1.rol} admin=${entry.$1.administrador} simple=${entry.$1.consultaOnly} clinic=${entry.$1.clinicaDisponible}',
      (tester) async {
        await pump(tester, entry.$1);
        expect(
          find.text('Administración de empresa'),
          entry.$2 ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Productos y catálogo'),
          entry.$3 ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Formularios de mis especialidades'),
          entry.$4 ? findsOneWidget : findsNothing,
        );
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(TextField), findsNothing);
        for (final text in [
          'Notificaciones',
          'Almacenamiento y datos',
          'Leer etiqueta QR',
          'Nuevo movimiento',
        ]) {
          expect(find.text(text), findsNothing);
        }
        expect(requests, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Company transition, loading and logout remove stale tools without queries',
    (tester) async {
      final container = await pump(
        tester,
        organization(admin: true, simple: true),
      );
      container.read(organizationContextProvider.notifier).state = null;
      await tester.pumpAndSettle();
      expect(find.text('Administración de empresa'), findsNothing);
      expect(find.text('Productos y catálogo'), findsNothing);
      expect(container.read(userPresentationProvider).organization, isNull);
      container.read(organizationContextProvider.notifier).state = organization(
        role: 'medico',
        company: 'new-company',
      );
      await tester.pumpAndSettle();
      expect(find.text('Formularios de mis especialidades'), findsOneWidget);
      expect(find.text('Administración de empresa'), findsNothing);
      (container.read(authProvider.notifier) as _Auth).clear();
      await tester.pumpAndSettle();
      expect(container.read(userPresentationProvider).organization, isNull);
      expect(find.text('Formularios de mis especialidades'), findsNothing);
      expect(find.byType(SelectableText), findsNothing);
      expect(requests, isEmpty);
    },
  );

  testWidgets('No session hides tools even with a lingering organization', (
    tester,
  ) async {
    await pump(
      tester,
      organization(admin: true, simple: true),
      signedIn: false,
    );
    expect(find.text('Administración'), findsNothing);
    expect(find.text('Cerrar sesión'), findsNothing);
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  for (final entry in [
    ('Administración de empresa', RouteNames.ADMIN_DASHBOARD),
    ('Productos y catálogo', RouteNames.INVENTORY_LIST),
    ('Ubicaciones', RouteNames.SHELVES),
    ('Generar etiquetas QR', RouteNames.INVENTORY_QR),
    ('Formularios de mis especialidades', RouteNames.clinicalForms),
  ]) {
    testWidgets('${entry.$1} reuses ${entry.$2}', (tester) async {
      await pump(
        tester,
        organization(
          role: entry.$2 == RouteNames.clinicalForms ? 'medico' : 'inventario',
          admin: true,
        ),
      );
      await tester.ensureVisible(find.text(entry.$1));
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.$1));
      await tester.pumpAndSettle();
      expect(find.text('Destino: ${entry.$2}'), findsOneWidget);
      expect(requests, isEmpty);
    });
  }

  testWidgets(
    'Recovery requires confirmation, uses real existing request and handles failure',
    (tester) async {
      await pump(tester, organization());
      await tester.tap(find.text('Recuperar contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      await tester.tap(find.text('Recuperar contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();
      expect(jsonDecode(requests.single.body)['email'], 'account@local.test');
      expect(
        find.text('Revisa tu correo para recuperar tu contraseña.'),
        findsOneWidget,
      );
      failRecovery = true;
      await tester.tap(find.text('Recuperar contraseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();
      expect(
        find.text('No se pudo enviar el enlace. Intenta nuevamente.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Changing identity during recovery confirmation never sends to another account',
    (tester) async {
      final container = await pump(tester, organization());
      await tester.tap(find.text('Recuperar contraseña'));
      await tester.pumpAndSettle();
      (container.read(authProvider.notifier) as _Auth).replace(
        model.User(
          id: 'other-user',
          email: 'other@local.test',
          firstName: 'Otra',
          lastName: 'Cuenta',
          role: UserRole.CLINIC,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Logout reuses notifier and removes navigation history', (
    tester,
  ) async {
    final container = await pump(tester, organization(admin: true));
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(container.read(authProvider), isNull);
    expect(container.read(userPresentationProvider).organization, isNull);
    expect(find.text('Destino: ${RouteNames.LOGIN}'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });
}
