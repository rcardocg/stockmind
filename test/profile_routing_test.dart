import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/main.dart';
import 'package:stockmind/config/theme_preference.dart';
import 'package:stockmind/widgets/warehouse_bento.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/auth/login_screen.dart';
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/screens/organization/staff_agenda_screen.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:stockmind/screens/warehouse/simple_warehouse_screen.dart';
import 'package:stockmind/screens/organization/organization_screen.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  const userId = '00000000-0000-4000-8000-000000000001';
  const companyId = '00000000-0000-4000-8000-000000000010';
  const branchId = '00000000-0000-4000-8000-000000000011';
  String? role;
  bool temporary = false;
  bool loadFails = false;
  bool multipleBranches = false;
  bool suspended = false;
  bool clinicCreated = false;
  final calls = <Uri>[];
  final doctorBranches = <String>{};
  final assignments = <Map<String, dynamic>>[];
  bool failDoctorAssignment = false;
  const specialtyId = '00000000-0000-4000-8000-000000000099';

  Map<String, dynamic> session() => {
    'access_token':
        'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': userId, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600}))).replaceAll('=', '')}.signature',
    'refresh_token': 'test-refresh',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': {
      'id': userId,
      'email': 'profile@local.test',
      'aud': 'authenticated',
      'role': 'authenticated',
      'email_confirmed_at': '2026-01-01T00:00:00Z',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': {'must_change_password': temporary},
      'user_metadata': <String, dynamic>{},
    },
  };

  setUp(() async {
    role = null;
    loadFails = false;
    themePreference.mode = ThemeMode.system;
    temporary = false;
    multipleBranches = false;
    suspended = false;
    clinicCreated = false;
    calls.clear();
    doctorBranches.clear();
    assignments.clear();
    failDoctorAssignment = false;
    OrganizationRepository.current = null;
    LoginScreen.recovering = false;
    await Supabase.initialize(
      url: 'https://profiles.test',
      publishableKey: 'test-public',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        calls.add(request.url);
        final endpoint = request.url.path.split('/').last;
        Object result = [];
        if (endpoint == 'perfil_usuario') {
          if (loadFails) {
            return http.Response(
              jsonEncode({'code': '42501', 'message': 'Lectura no disponible'}),
              403,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          expect(temporary, isFalse);
          result = {
            'solo_consulta': true,
            'clinica_disponible': true,
            'empresas': role == null || suspended
                ? []
                : [
                    {
                      'id': companyId,
                      'nombre': 'Hospital real',
                      'codigo': 'EMP-1',
                      'tipo': 'hospital',
                      'is_active': true,
                    },
                  ],
            'membresias': role == null
                ? []
                : [
                    {
                      'empresa_id': companyId,
                      'usuario_id': userId,
                      'rol': role == 'admin' ? 'administrador' : 'miembro',
                      'is_active': !suspended,
                    },
                  ],
            'sucursales': role == null || suspended
                ? []
                : [
                    for (final id in [
                      branchId,
                      if (multipleBranches || clinicCreated)
                        '00000000-0000-4000-8000-000000000012',
                    ])
                      {
                        'id': id,
                        'empresa_id': companyId,
                        'nombre': id == branchId
                            ? 'Clínica Central'
                            : 'Clínica Norte',
                        'codigo': 'CENTRAL',
                        'is_active': true,
                      },
                  ],
            'asignaciones': role == null || suspended
                ? []
                : [
                    for (final id in [
                      branchId,
                      if (multipleBranches || clinicCreated)
                        '00000000-0000-4000-8000-000000000012',
                    ])
                      {
                        'empresa_id': companyId,
                        'sucursal_id': id,
                        'usuario_id': userId,
                        'rol': role == 'admin'
                            ? doctorBranches.contains(id)
                                  ? 'medico'
                                  : 'administrador_sucursal'
                            : role,
                        'is_active': true,
                      },
                  ],
          };
        } else if (endpoint == 'preparar_sede') {
          final data = jsonDecode(request.body) as Map<String, dynamic>;
          expect(data['p_empresa_id'], companyId);
          expect(data['p_sucursal_id'], isNull);
          expect(data['p_datos']['tipo_sede'], 'clinica');
          clinicCreated = true;
          result = {'id': '00000000-0000-4000-8000-000000000012'};
        } else if (endpoint == 'catalogo_preparacion') {
          result = {
            'especialidades': [
              {'id': specialtyId, 'nombre': 'Medicina general'},
            ],
            'plantillas': [
              {
                'id': 'template',
                'codigo': 'general',
                'nombre': 'General',
                'version': 1,
              },
            ],
          };
        } else if (endpoint == 'configurar_especialidad_sede') {
          result = {};
        } else if (endpoint == 'asignar_personal_directo') {
          final data = jsonDecode(request.body) as Map<String, dynamic>;
          assignments.add(data);
          expect(data['p_usuario_id'], userId);
          expect(data['p_rol_empresa'], 'administrador');
          expect(data['p_empresa_id'], companyId);
          if (failDoctorAssignment) {
            return http.Response(
              jsonEncode({
                'code': '42501',
                'message': 'Asignación no autorizada',
              }),
              403,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }
          doctorBranches.add(
            data['p_asignaciones'][0]['sucursal_id'] as String,
          );
          result = {};
        } else if (endpoint == 'usuarios_sucursales') {
          result = {'especialidades': <String>[]};
        } else if (endpoint == 'agenda_clinica') {
          result = {
            'medicos': [],
            'pacientes': [],
            'asignaciones': [],
            'especialidades': [],
            'citas': [],
          };
        } else if (endpoint == 'change-temporary-password') {
          temporary = false;
          result = {'changed': true};
        } else if (endpoint == 'token') {
          result = session();
        } else if (endpoint == 'user') {
          result = session()['user'] as Map<String, dynamic>;
        }
        return http.Response(
          jsonEncode(result),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });
  tearDown(() async {
    OrganizationRepository.current = null;
    await Supabase.instance.dispose();
  });

  Future<void> open(WidgetTester tester) async {
    await Supabase.instance.client.auth.setInitialSession(
      jsonEncode(session()),
    );
    await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
    await tester.pumpAndSettle();
  }

  for (final size in const [
    Size(1440, 900),
    Size(1280, 800),
    Size(768, 1024),
    Size(390, 844),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('Authorized organization $size dark=$dark', (tester) async {
        role = 'admin';
        themePreference.mode = dark ? ThemeMode.dark : ThemeMode.light;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await open(tester);
        final metrics = tester.widgetList<WarehouseMetricCard>(
          find.byType(WarehouseMetricCard),
        );
        expect(metrics.map((m) => m.value).toList(), [null, 1, null]);
        final reads = calls.length;
        for (final label in [
          'Registrar nueva clínica',
          'Registrar personal',
          'Registrar bodega',
          'Formularios por especialidad',
          'Atender como médico',
        ]) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(
          calls.length,
          reads,
          reason: 'Cards must reuse the loaded snapshot',
        );
        expect(find.text('Mis pacientes y consultas'), findsNothing);
        expect(OrganizationRepository.context.administrador, isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('Organization read failure can retry without inventing counts', (
    tester,
  ) async {
    role = 'admin';
    await open(tester);
    loadFails = true;
    final refresh = find.text('Actualizar membresías e invitaciones');
    await tester.ensureVisible(refresh);
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(find.textContaining('Lectura no disponible'), findsOneWidget);
    expect(find.byType(WarehouseMetricCard), findsNothing);
    loadFails = false;
    await tester.tap(find.text('Reintentar carga'));
    await tester.pumpAndSettle();
    expect(find.byType(WarehouseMetricCard), findsNWidgets(3));
    expect(find.text('Registrar personal'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final profile in [
    'medico',
    'secretaria',
    'inventario',
    'administrador_sucursal',
    'lector',
    'admin',
  ]) {
    testWidgets('loads the assigned profile automatically: $profile', (
      tester,
    ) async {
      role = profile;
      await open(tester);
      expect(OrganizationRepository.current?.sucursalId, branchId);
      expect(OrganizationRepository.current?.empresaId, companyId);
      expect(find.text('Registrar mi empresa'), findsNothing);
      switch (profile) {
        case 'medico':
          expect(find.byType(ClinicHomeScreen), findsOneWidget);
          expect(find.text('Hospital real · Clínica Central'), findsOneWidget);
          expect(
            find.text('Formularios de mis especialidades'),
            findsOneWidget,
          );
          final patients = calls.lastWhere(
            (uri) => uri.path.endsWith('/pacientes'),
          );
          expect(patients.queryParameters['empresa_id'], 'eq.$companyId');
          expect(patients.queryParameters['sucursal_id'], 'eq.$branchId');
          expect(patients.queryParameters['medico_usuario_id'], 'eq.$userId');
          expect(
            calls.any((uri) => uri.path.endsWith('/paciente_medicos')),
            isFalse,
          );
        case 'inventario':
          expect(find.byType(WarehouseHomeScreen), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Nuevo movimiento'),
            250,
            scrollable: find
                .descendant(
                  of: find.byType(WarehouseHomeScreen),
                  matching: find.byType(Scrollable),
                )
                .last,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Nuevo movimiento'));
          await tester.pumpAndSettle();
          expect(find.byType(SimpleWarehouseScreen), findsOneWidget);
          expect(
            tester
                .widget<SimpleWarehouseScreen>(
                  find.byType(SimpleWarehouseScreen),
                )
                .initialTab,
            2,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.byType(WarehouseHomeScreen), findsOneWidget);
        case 'secretaria':
        case 'administrador_sucursal':
          expect(find.byType(StaffAgendaScreen), findsOneWidget);
          expect(
            calls.any((uri) => uri.path.endsWith('/agenda_clinica')),
            isTrue,
          );
        case 'admin':
          expect(find.text('Panel Administrador'), findsOneWidget);
          expect(find.text('Registrar nueva clínica'), findsOneWidget);
          expect(find.text('Registrar personal'), findsOneWidget);
          expect(find.text('Preparar organización'), findsNothing);
        case 'lector':
          expect(find.text('Mi organización'), findsOneWidget);
          expect(find.byType(ClinicHomeScreen), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'creating a clinic refreshes the unified panel without losing its selection',
    (tester) async {
      role = 'admin';
      await open(tester);
      final create = find.text('Registrar nueva clínica');
      await tester.ensureVisible(create);
      await tester.tap(create);
      // The section keeps its progress indicator active while the dialog is open.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final label in ['Dirección', 'Departamento', 'Municipio']) {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, 'Prueba $label');
      }
      final save = find.text('Continuar');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(clinicCreated, isTrue);
      expect(find.text('Clínica registrada correctamente.'), findsOneWidget);
      expect(find.text('Panel Administrador'), findsOneWidget);
      expect(OrganizationRepository.current?.sucursalId, branchId);
      final branches = find.widgetWithText(
        DropdownButtonFormField<String>,
        'Sucursal autorizada',
      );
      await Scrollable.ensureVisible(tester.element(branches), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(branches);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(DropdownMenuItem<String>, 'Clínica Norte'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  Future<void> ownerRegistration(
    WidgetTester tester, {
    bool north = false,
  }) async {
    final button = find.text('Atender como médico');
    await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    if (north) {
      await tester.tap(find.text('Clínica Central · CENTRAL').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Clínica Norte · CENTRAL').last);
      await tester.pump(const Duration(milliseconds: 400));
    }
    for (final label in [
      'Continuar',
      'Medicina general',
      'Continuar',
      'Continuar',
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('company administration opens the clinical module', (
    tester,
  ) async {
    role = 'admin';
    await open(tester);
    expect(OrganizationRepository.context.medico, isFalse);
    expect(find.text('Mis pacientes y consultas'), findsNothing);
    Navigator.of(tester.element(find.byType(OrganizationScreen)))
        .pushNamed(RouteNames.CLINIC_HOME);
    await tester.pumpAndSettle();
    expect(
      find.text('Acceso no autorizado. Regrese a Mi organización.'),
      findsNothing,
    );
    expect(assignments, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  for (final north in [false, true]) {
    testWidgets(
      'owner attends with the same account and retains administration, north: $north',
      (tester) async {
        role = 'admin';
        multipleBranches = north;
        await open(tester);
        await ownerRegistration(tester, north: north);
        final clinic = north
            ? '00000000-0000-4000-8000-000000000012'
            : branchId;
        expect(assignments.single['p_asignaciones'], [
          {
            'sucursal_id': clinic,
            'rol': 'medico',
            'especialidades': [specialtyId],
          },
        ]);
        expect(OrganizationRepository.context.administrador, isTrue);
        expect(OrganizationRepository.context.medico, isTrue);
        expect(OrganizationRepository.context.sucursalId, clinic);
        expect(
          find.text('Perfil: Administrador de empresa · Doctor'),
          findsOneWidget,
        );
        expect(find.text('Panel Administrador'), findsOneWidget);
        expect(
          calls.any(
            (uri) =>
                uri.path.contains('/functions/') ||
                uri.path.endsWith('/signup'),
          ),
          isFalse,
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(OrganizationScreen)),
        );
        expect(container.read(authProvider)?.role, UserRole.ADMIN);
        final patients = find.text('Mis pacientes y consultas');
        await Scrollable.ensureVisible(
          tester.element(patients),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(patients);
        await tester.pumpAndSettle();
        expect(find.byType(ClinicHomeScreen), findsOneWidget);
        final query = calls.lastWhere((uri) => uri.path.endsWith('/pacientes'));
        expect(query.queryParameters['empresa_id'], 'eq.$companyId');
        expect(query.queryParameters['sucursal_id'], 'eq.$clinic');
        expect(query.queryParameters['medico_usuario_id'], 'eq.$userId');
        Navigator.of(tester.element(find.byType(ClinicHomeScreen))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Panel Administrador'), findsOneWidget);
        expect(find.text('Registrar personal'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        // A new app instance restores both roles from the server profile.
        await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
        await tester.pumpAndSettle();
        if (!north) {
          expect(OrganizationRepository.context.medico, isTrue);
          expect(OrganizationRepository.context.administrador, isTrue);
          expect(find.text('Mis pacientes y consultas'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'a rejected assignment leaves the owner without clinical access',
    (tester) async {
      role = 'admin';
      failDoctorAssignment = true;
      await open(tester);
      await ownerRegistration(tester);
      expect(
        find.textContaining('Asignación no autorizada'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((text) => text.data)
            .join(' | '),
      );
      expect(OrganizationRepository.context.administrador, isTrue);
      expect(OrganizationRepository.context.medico, isFalse);
      expect(find.text('Mis pacientes y consultas'), findsNothing);
      expect(doctorBranches, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final route in [
    RouteNames.ADMIN_DASHBOARD,
    RouteNames.USERS_MANAGEMENT,
    RouteNames.CLINICS_MANAGEMENT,
  ]) {
    for (final admin in [false, true]) {
      testWidgets(
        'legacy route $route requires company administration: $admin',
        (tester) async {
          role = admin ? 'admin' : 'lector';
          await open(tester);
          Navigator.of(tester.element(find.byType(OrganizationScreen)))
              .pushNamed(route);
          await tester.pumpAndSettle();
          if (admin) {
            expect(find.byType(OrganizationScreen), findsOneWidget);
            expect(find.text('Panel Administrador'), findsOneWidget);
            expect(find.text('Registrar nueva clínica'), findsOneWidget);
            expect(find.text('Registrar personal'), findsOneWidget);
            expect(find.text('Preparar organización'), findsNothing);
          } else {
            expect(
              find.text('Acceso no autorizado. Regrese a Mi organización.'),
              findsOneWidget,
            );
            expect(find.byType(OrganizationScreen), findsNothing);
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets('only a new unassigned account can register a company', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Registrar mi empresa'), findsOneWidget);
    expect(OrganizationRepository.current, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a suspended member cannot register a replacement company', (
    tester,
  ) async {
    role = 'medico';
    suspended = true;
    await open(tester);
    expect(find.text('Registrar mi empresa'), findsNothing);
    expect(find.textContaining('Solicita al administrador'), findsOneWidget);
    expect(OrganizationRepository.current, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a doctor with multiple clinics chooses the assigned clinic', (
    tester,
  ) async {
    role = 'medico';
    multipleBranches = true;
    await open(tester);
    expect(OrganizationRepository.current, isNull);
    expect(find.byType(ClinicHomeScreen), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clínica Norte').last);
    await tester.pumpAndSettle();
    expect(find.byType(ClinicHomeScreen), findsOneWidget);
    expect(OrganizationRepository.current?.sucursalNombre, 'Clínica Norte');
    final patients = calls.lastWhere((uri) => uri.path.endsWith('/pacientes'));
    expect(
      patients.queryParameters['sucursal_id'],
      'eq.00000000-0000-4000-8000-000000000012',
    );
    Navigator.of(tester.element(find.byType(ClinicHomeScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clínica Central').last);
    await tester.pumpAndSettle();
    expect(OrganizationRepository.current?.sucursalId, branchId);
    expect(
      calls
          .lastWhere((uri) => uri.path.endsWith('/pacientes'))
          .queryParameters['sucursal_id'],
      'eq.$branchId',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('changing the temporary password loads the doctor profile', (
    tester,
  ) async {
    role = 'medico';
    temporary = true;
    await open(tester);
    expect(find.text('Crea tu contraseña'), findsOneWidget);
    expect(calls.any((uri) => uri.path.endsWith('/perfil_usuario')), isFalse);
    await tester.enterText(find.byType(TextField).first, 'New-password-123');
    await tester.enterText(find.byType(TextField).last, 'New-password-123');
    await tester.tap(find.text('Cambiar contraseña'));
    for (
      var attempt = 0;
      attempt < 20 && find.byType(ClinicHomeScreen).evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.byType(ClinicHomeScreen), findsOneWidget);
    expect(find.text('Registrar mi empresa'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
