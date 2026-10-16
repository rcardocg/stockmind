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
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/screens/organization/staff_agenda_screen.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  const userId = '00000000-0000-4000-8000-000000000001';
  const companyId = '00000000-0000-4000-8000-000000000010';
  const branchId = '00000000-0000-4000-8000-000000000011';
  String? role;
  bool temporary = false;
  bool multipleBranches = false;
  bool suspended = false;
  final calls = <Uri>[];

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
    temporary = false;
    multipleBranches = false;
    suspended = false;
    calls.clear();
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
                      if (multipleBranches)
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
                      if (multipleBranches)
                        '00000000-0000-4000-8000-000000000012',
                    ])
                      {
                        'empresa_id': companyId,
                        'sucursal_id': id,
                        'usuario_id': userId,
                        'rol': role == 'admin'
                            ? 'administrador_sucursal'
                            : role,
                        'is_active': true,
                      },
                  ],
          };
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
        case 'secretaria':
        case 'administrador_sucursal':
          expect(find.byType(StaffAgendaScreen), findsOneWidget);
          expect(
            calls.any((uri) => uri.path.endsWith('/agenda_clinica')),
            isTrue,
          );
        case 'admin':
          expect(find.text('Panel Administrador'), findsOneWidget);
          expect(find.text('Crear sucursal'), findsOneWidget);
        case 'lector':
          expect(find.text('Mi organización'), findsOneWidget);
          expect(find.byType(ClinicHomeScreen), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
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
