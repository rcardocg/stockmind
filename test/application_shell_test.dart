import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Reuse the installed Supabase transport to reject all remote requests.
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/config/theme_preference.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/models/especialidad_tipo.dart';
import 'package:stockmind/navigation/app_router.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/screens/auth/login_screen.dart';
import 'package:stockmind/screens/settings/settings_screen.dart';
import 'package:stockmind/screens/clinic/appointments_screen.dart';
import 'package:stockmind/screens/clinic/patients_list_screen.dart';
import 'package:stockmind/screens/clinic/referrals_screen.dart';
import 'package:stockmind/screens/clinic/add_patient_screen.dart';
import 'package:stockmind/widgets/application_scaffold.dart';
import 'package:stockmind/widgets/custom_app_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await themePreference.load();
    await Supabase.initialize(
      url: 'https://shell.test',
      publishableKey: 'local-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient(
        (request) async => throw StateError('Unexpected network request'),
      ),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  for (final size in const [
    Size(1440, 900),
    Size(1280, 800),
    Size(768, 1024),
    Size(390, 844),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('Clinical shell $size dark=$dark', (tester) async {
        viewport(tester, size);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              developmentRoleProvider.overrideWith((ref) => UserRole.CLINIC),
            ],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
              routes: AppRouter.routes,
              home: const ClinicHomeScreen(
                scopeInicial: ClinicScope.ginecologia,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AppBar), findsOneWidget);
        final sidebar = find.byKey(const ValueKey('application-sidebar'));
        if (size.width >= 600) {
          expect(tester.getSize(sidebar).width, size.width >= 1024 ? 240 : 72);
          expect(find.byKey(const ValueKey('shell-nav-home')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('shell-nav-warehouse')),
            findsNothing,
          );
          expect(find.byType(ApplicationHeader), findsOneWidget);
          if (size.width >= 1024) {
            await tester.tap(find.byTooltip('Contraer navegación'));
            await tester.pumpAndSettle();
            expect(tester.getSize(sidebar).width, 72);
            await tester.tap(find.byTooltip('Expandir navegación'));
            await tester.pumpAndSettle();
            expect(tester.getSize(sidebar).width, 240);
          }
          await tester.tap(find.byKey(const ValueKey('shell-nav-settings')));
          await tester.pumpAndSettle();
          expect(find.byType(SettingsScreen), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ClinicHomeScreen>(find.byType(ClinicHomeScreen))
                .scopeInicial,
            ClinicScope.ginecologia,
          );
        } else {
          expect(sidebar, findsNothing);
          expect(find.byType(ApplicationHeader), findsNothing);
          expect(find.byTooltip('Configuración'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final role in [
    'medico',
    'secretaria',
    'inventario',
    'lector',
    'admin',
  ]) {
    testWidgets('Sidebar reflects existing organization permissions: $role', (
      tester,
    ) async {
      viewport(tester, const Size(1440, 900));
      final organization = OrganizationContext(
        empresaId: 'company',
        sucursalId: 'branch',
        tipo: 'hospital',
        rol: role,
        administrador: role == 'admin',
        empresaNombre: 'Organización actual',
        sucursalNombre: 'Sede actual',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            organizationContextProvider.overrideWith((ref) => organization),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const ApplicationScaffold(
              module: AppModule.organization,
              appBar: CustomAppBar(title: 'Página'),
              body: Text('Contenido'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('shell-nav-home')),
        // El administrador ve todos los módulos, igual que la vista previa ADMIN.
        role == 'medico' || role == 'admin' ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const ValueKey('shell-nav-warehouse')),
        role == 'inventario' || role == 'admin' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Organización actual'),
        role == 'admin' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Sede actual'),
        role == 'admin' ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('Shared clinical destinations and specialty at $width', (
      tester,
    ) async {
      viewport(tester, Size(width, 900));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            developmentRoleProvider.overrideWith((ref) => UserRole.CLINIC),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            routes: AppRouter.routes,
            home: const ClinicHomeScreen(scopeInicial: ClinicScope.ginecologia),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Registrar Nuevo Paciente'), findsNothing);
      expect(find.text('Formularios de mis especialidades'), findsNothing);
      expect(find.text('Ingreso Emergencia'), findsOneWidget);
      final types = [
        ClinicHomeScreen,
        AppointmentsScreen,
        PatientsListScreen,
        ReferralsScreen,
      ];
      for (final section in ClinicalSection.values.skip(1)) {
        final destination = width >= 600
            ? find.byKey(ValueKey('shell-nav-${section.name}'))
            : find.widgetWithText(NavigationDestination, section.label);
        await tester.tap(destination);
        await tester.pumpAndSettle();
        expect(find.byType(types[section.index]), findsOneWidget);
        expect(
          ClinicScope.fromArg(
            ModalRoute.of(tester.element(find.byType(types[section.index])))
                ?.settings
                .arguments,
          ),
          ClinicScope.ginecologia,
        );
        if (section == ClinicalSection.patients) {
          await tester.tap(find.text('Nuevo Paciente'));
          await tester.pumpAndSettle();
          expect(find.byType(AddPatientScreen), findsOneWidget);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets(
    'Settings hides stale organization tools without an authenticated profile',
    (tester) async {
      viewport(tester, const Size(1440, 900));
      for (final role in ['medico', 'inventario', 'admin']) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(role),
            overrides: [
              organizationContextProvider.overrideWith(
                (ref) => OrganizationContext(
                  empresaId: 'company',
                  sucursalId: 'branch',
                  tipo: 'hospital',
                  rol: role,
                  administrador: role == 'admin',
                ),
              ),
            ],
            child: MaterialApp(
              routes: AppRouter.routes,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Formularios de mis especialidades'), findsNothing);
        expect(find.text('Administración de empresa'), findsNothing);
        if (role == 'medico') {
          Navigator.of(tester.element(find.byType(SettingsScreen)))
              .pushNamed(RouteNames.clinicalForms);
          await tester.pumpAndSettle();
          // A stale UI context cannot bypass the existing session guard.
          expect(find.byType(LoginScreen), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Emergency agenda retains its existing no-appointments behavior',
    (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            developmentRoleProvider.overrideWith((ref) => UserRole.CLINIC),
          ],
          child: MaterialApp(
            routes: AppRouter.routes,
            home: const ClinicHomeScreen(scopeInicial: ClinicScope.emergencia),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Agenda'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AppointmentsScreen>(find.byType(AppointmentsScreen))
            .scopeInicial,
        ClinicScope.emergencia,
      );
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Resizing and collapsing retain local content and tabs', (
    tester,
  ) async {
    viewport(tester, const Size(1440, 900));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: DefaultTabController(
            length: 2,
            child: ApplicationScaffold(
              module: AppModule.settings,
              appBar: AppBar(
                title: const Text('Página'),
                bottom: const TabBar(
                  tabs: [
                    Tab(text: 'Uno'),
                    Tab(text: 'Dos'),
                  ],
                ),
              ),
              body: const TabBarView(
                children: [TextField(), Text('Segunda pestaña')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Borrador local');
    await tester.tap(find.byTooltip('Contraer navegación'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.text('Borrador local'), findsOneWidget);
    await tester.tap(find.text('Dos'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.text('Segunda pestaña'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sidebar navigation still requires a real session', (
    tester,
  ) async {
    viewport(tester, const Size(1440, 900));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          organizationContextProvider.overrideWith(
            (ref) => const OrganizationContext(
              empresaId: 'stale-company',
              sucursalId: 'stale-branch',
              tipo: 'hospital',
              rol: 'medico',
              administrador: false,
            ),
          ),
        ],
        child: MaterialApp(
          routes: AppRouter.routes,
          home: const ApplicationScaffold(
            module: AppModule.settings,
            appBar: CustomAppBar(title: 'Preferencias'),
            body: Text('Contenido'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell-nav-home')));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ClinicHomeScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Header menu changes the existing global theme preference', (
    tester,
  ) async {
    viewport(tester, const Size(1440, 900));
    SharedPreferences.setMockInitialValues({});
    await themePreference.load();
    await tester.pumpWidget(
      ProviderScope(
        child: ListenableBuilder(
          listenable: themePreference,
          builder: (context, _) => MaterialApp(
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: themePreference.mode,
            home: const ApplicationScaffold(
              module: AppModule.settings,
              appBar: CustomAppBar(title: 'Preferencias'),
              body: Text('Contenido'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Tema de apariencia'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'Oscuro'),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(themePreference.mode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Contenido'))).brightness,
      Brightness.dark,
    );
    final restored = ThemePreference();
    await restored.load();
    expect(restored.mode, ThemeMode.dark);
    restored.dispose();
    expect(tester.takeException(), isNull);
  });
}
