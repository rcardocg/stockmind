import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/screens/organization/organization_management_section.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  final registrations = <Map<String, dynamic>>[];
  final clinics = <Map<String, dynamic>>[];
  final catalogRequests = <Map<String, dynamic>>[];
  final configurations = <Map<String, dynamic>>[];
  var configuredTemplate = false;

  setUp(() async {
    registrations.clear();
    clinics.clear();
    catalogRequests.clear();
    configurations.clear();
    configuredTemplate = false;
    await Supabase.initialize(
      url: 'https://staff.test',
      publishableKey: 'public-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        final endpoint = request.url.path.split('/').last;
        if (endpoint == 'perfil_usuario') {
          return http.Response(
            '{"code":"PGRST202","message":"Missing RPC"}',
            404,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        final Object result;
        switch (endpoint) {
          case 'organizacion_operar':
            result = {
              'solo_consulta': true,
              'sucursales': [
                for (final id in [
                  'branch',
                  'north',
                  'warehouse',
                  'inactive',
                  'foreign',
                ])
                  {
                    'id': id,
                    'empresa_id': id == 'foreign' ? 'other-company' : 'company',
                    'nombre': id == 'branch' ? 'Central' : id,
                    'codigo': id,
                    'is_active': id != 'inactive',
                    'tipo_sede': id == 'warehouse' ? 'bodega' : 'clinica',
                  },
              ],
            };
          case 'catalogo_preparacion':
            catalogRequests.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            result = {
              'sucursal': {
                'id': 'branch',
                'nombre': 'Central',
                'preparada': false,
                if (configuredTemplate)
                  'plantillas_consulta': {'specialty': 'custom'},
              },
              'especialidades': [
                {'id': 'specialty', 'nombre': 'Medicina general'},
              ],
              'plantillas': [
                if (configuredTemplate)
                  {
                    'id': 'custom',
                    'codigo': 'personalizada',
                    'nombre': 'Personalizada',
                    'version': 2,
                  },
                {
                  'id': 'template',
                  'codigo': 'general',
                  'nombre': 'General',
                  'version': 1,
                },
              ],
            };
          case 'preparar_sede':
            clinics.add(jsonDecode(request.body) as Map<String, dynamic>);
            result = {'id': 'branch'};
          case 'configurar_especialidad_sede':
            configurations.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            result = {};
          case 'provision-staff':
            registrations.add(jsonDecode(request.body) as Map<String, dynamic>);
            result = {'ok': true};
          default:
            throw StateError('Unexpected request: ${request.url}');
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

  tearDown(() async => Supabase.instance.dispose());

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pump();
    // Exercise the closing route while the next dialog is opening.
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }

  Future<void> waitForRegistration(WidgetTester tester) async {
    // The Functions client encodes and decodes JSON in a real isolate.
    for (var attempt = 0; attempt < 20; attempt++) {
      if (find.text('Personal registrado').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Personal registrado'), findsOneWidget);
  }

  Future<void> fill(WidgetTester tester, String label, String value) async {
    final field = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, value);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrganizationManagementSection(
              empresaId: 'company',
              sucursalId: 'branch',
            ),
          ),
        ),
      ),
    );
    await tap(tester, 'Registrar personal');
    expect(find.text('Seleccionar clínica'), findsOneWidget);
    await tap(tester, 'Central · branch');
    expect(find.text('warehouse · warehouse'), findsNothing);
    expect(find.text('inactive · inactive'), findsNothing);
    expect(find.text('foreign · foreign'), findsNothing);
    await tap(tester, 'north · north');
    await tap(tester, 'Continuar');
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Registrar personal'),
      ),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .join(' | '),
    );
  }

  testWidgets(
    'registers a doctor and reopens staff form without lifecycle errors',
    (tester) async {
      await open(tester);
      await tap(tester, 'Continuar');
      expect(find.text('Requerido'), findsNWidgets(2));
      await fill(tester, 'Correo', ' doctor@example.com ');
      await fill(tester, 'Contraseña temporal', 'password123');
      await tap(tester, 'Continuar');
      await tap(tester, 'Medicina general');
      await tap(tester, 'Continuar');
      expect(find.text('Plantillas de consulta'), findsOneWidget);
      await tap(tester, 'Continuar');
      await waitForRegistration(tester);
      expect(find.text('Datos de la nueva clínica'), findsNothing);
      expect(find.text('Actualizar clínica'), findsNothing);
      expect(registrations.single['email'], 'doctor@example.com');
      expect(registrations.single['temporary_password'], 'password123');
      expect(registrations.single['rol_empresa'], 'miembro');
      expect(registrations.single['asignaciones'], [
        {
          'sucursal_id': 'north',
          'rol': 'medico',
          'especialidades': ['specialty'],
        },
      ]);
      expect(clinics, isEmpty);
      expect(catalogRequests.single['p_sucursal_id'], 'north');

      await tap(tester, 'Sí, agregar personal');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('doctor@example.com'), findsNothing);
      await fill(tester, 'Correo', 'second@example.com');
      await fill(tester, 'Contraseña temporal', 'password456');
      await tap(tester, 'Continuar');
      await tap(tester, 'Medicina general');
      await tap(tester, 'Continuar');
      await tap(tester, 'Continuar');
      await waitForRegistration(tester);
      expect(registrations, hasLength(2));
      expect(clinics, isEmpty);
      expect(
        (registrations.last['asignaciones'] as List).single['sucursal_id'],
        'north',
      );
      await tap(tester, 'No, terminar clínica');
      await tester.pumpAndSettle();
      expect(find.text('Registro de personal completado.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'registering personnel keeps the published clinic template selected',
    (tester) async {
      configuredTemplate = true;
      await open(tester);
      await fill(tester, 'Correo', 'doctor@example.com');
      await fill(tester, 'Contraseña temporal', 'password123');
      await tap(tester, 'Continuar');
      await tap(tester, 'Medicina general');
      await tap(tester, 'Continuar');
      expect(find.text('Personalizada · v2'), findsOneWidget);
      await tap(tester, 'Continuar');
      await waitForRegistration(tester);
      expect(configurations.single['p_plantilla_id'], 'custom');
      await tap(tester, 'No, terminar clínica');
      await tester.pumpAndSettle();
    },
  );

  testWidgets('cancels and reopens the staff form without lifecycle errors', (
    tester,
  ) async {
    await open(tester);
    await fill(tester, 'Correo', 'cancelled@example.com');
    await tap(tester, 'Cancelar');
    await tester.pumpAndSettle();
    await tap(tester, 'Registrar personal');
    await tap(tester, 'Continuar');
    expect(find.text('cancelled@example.com'), findsNothing);
    await tap(tester, 'Cancelar');
    await tester.pumpAndSettle();
    expect(registrations, isEmpty);
    expect(clinics, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creates a clinic separately without asking for staff', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrganizationManagementSection(
              empresaId: 'company',
              sucursalId: 'branch',
            ),
          ),
        ),
      ),
    );
    await tap(tester, 'Registrar nueva clínica');
    expect(find.text('Datos de la nueva clínica'), findsOneWidget);
    for (final label in ['Dirección', 'Departamento', 'Municipio']) {
      await fill(tester, label, 'Prueba $label');
    }
    await tap(tester, 'Continuar');
    await tester.pumpAndSettle();
    expect(clinics.single['p_sucursal_id'], isNull);
    expect(find.text('Clínica registrada correctamente.'), findsOneWidget);
    expect(registrations, isEmpty);
    expect(catalogRequests, isEmpty);
  });
  testWidgets(
    'creates a warehouse with the same site flow and refreshes once',
    (tester) async {
      var refreshes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OrganizationManagementSection(
                empresaId: 'company',
                onChanged: () => refreshes++,
              ),
            ),
          ),
        ),
      );
      await tap(tester, 'Registrar bodega');
      await tap(tester, 'Continuar');
      expect(find.text('Requerido'), findsNWidgets(5));
      expect(clinics, isEmpty);
      for (final label in [
        'Código',
        'Nombre',
        'Dirección',
        'Departamento',
        'Municipio',
      ]) {
        await fill(tester, label, 'Prueba $label');
      }
      await tap(tester, 'Continuar');
      await tester.pumpAndSettle();
      expect(clinics.single['p_empresa_id'], 'company');
      expect(clinics.single['p_sucursal_id'], isNull);
      expect(clinics.single['p_datos']['tipo_sede'], 'bodega');
      expect(refreshes, 1);
      expect(find.text('Bodega registrada correctamente.'), findsOneWidget);
      expect(registrations, isEmpty);
      expect(catalogRequests, isEmpty);
    },
  );
}
