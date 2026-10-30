import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/screens/organization/organization_forms_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

void main() {
  final publications = <Map<String, dynamic>>[];
  final renames = <Map<String, dynamic>>[];
  final activations = <Map<String, dynamic>>[];
  var doctorCatalog = false;
  var reject = false;
  var installed = true;
  const definition = {
    'fields': [
      {'key': 'previous', 'label': 'Campo previo', 'type': 'text'},
    ],
  };

  setUp(() async {
    publications.clear();
    renames.clear();
    activations.clear();
    doctorCatalog = false;
    reject = false;
    installed = true;
    await Supabase.initialize(
      url: 'https://forms.test',
      publishableKey: 'public-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        final Object result;
        switch (request.url.path.split('/').last) {
          case 'catalogo_formularios':
            expect(jsonDecode(request.body), {
              'p_empresa_id': 'company',
              'p_sucursal_id': 'branch',
            });
            result = {
              'formularios_editables': installed,
              'gestion_hospital': installed,
              'sucursal': {
                'nombre': 'Central',
                'plantillas_consulta': {'specialty': 'original'},
              },
              'especialidades': [
                {
                  'id': 'specialty',
                  'nombre': 'General',
                  'plantilla_base_id': 'original',
                },
                if (!doctorCatalog)
                  {
                    'id': 'other',
                    'nombre': 'Otra',
                    'plantilla_base_id': 'pediatrics',
                  },
              ],
              'plantillas': [
                {
                  'id': 'original',
                  'nombre': 'General',
                  'version': 1,
                  'definicion': definition,
                },
                {
                  'id': 'alternative',
                  'especialidad_id': 'specialty',
                  'nombre': 'General alternativa',
                  'version': 2,
                  'definicion': {'fields': []},
                },
                {
                  'id': 'pediatrics',
                  'nombre': 'Pediatría',
                  'version': 1,
                  'provisional': true,
                  'definicion': {'fields': []},
                },
              ],
            };
          case 'publicar_formulario':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            publications.add(body);
            if (reject) {
              return http.Response(
                jsonEncode({
                  'code': 'P0001',
                  'message': 'La configuración cambió',
                }),
                400,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            result = {
              'id': 'published-${publications.length}',
              'nombre': 'General',
              'version': publications.length + 1,
              'especialidad_id': body['p_especialidad_id'],
              'definicion': body['p_definicion'],
            };
          case 'renombrar_formulario':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            renames.add(body);
            if (reject) {
              return http.Response(
                jsonEncode({
                  'code': '42501',
                  'message': 'Especialidad no autorizada',
                }),
                403,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            result = {
              'id': 'alternative',
              'nombre': body['p_nombre'],
              'version': 2,
              'especialidad_id': 'specialty',
              'definicion': {'fields': []},
            };
          case 'activar_formulario':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            activations.add(body);
            result = {'specialty': body['p_plantilla_id']};
          default:
            throw StateError('Unexpected request: ${request.url.path}');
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
  tearDown(() => Supabase.instance.dispose());

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OrganizationFormsScreen(
          empresaId: 'company',
          sucursalId: 'branch',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Central'),
      installed ? findsOneWidget : findsNothing,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .join(' | '),
    );
  }

  Future<void> publish(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Publicar nueva versión'));
    await tester.tap(find.text('Publicar nueva versión'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'publishes a new version with company, clinic and expected current template',
    (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Quitar campo'));
      await tester.pumpAndSettle();
      await publish(tester);
      expect(publications.single, {
        'p_empresa_id': 'company',
        'p_sucursal_id': 'branch',
        'p_especialidad_id': 'specialty',
        'p_base_id': 'original',
        'p_actual_id': 'original',
        'p_definicion': {'fields': []},
      });
      expect(
        find.text('Versión 2 publicada. Se utilizará en consultas nuevas.'),
        findsOneWidget,
      );
      await publish(tester);
      expect(publications.last['p_actual_id'], 'published-1');
      expect(publications.last['p_base_id'], 'published-1');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('publication conflict retains the draft for review', (
    tester,
  ) async {
    reject = true;
    await open(tester);
    await tester.tap(find.byTooltip('Quitar campo'));
    await tester.pumpAndSettle();
    await publish(tester);
    expect(find.textContaining('La configuración cambió'), findsOneWidget);
    expect(find.text('Hay cambios sin publicar.'), findsOneWidget);
    expect(find.byTooltip('Quitar campo'), findsNothing);
    expect(find.textContaining('publicada.'), findsNothing);
  });

  testWidgets('changing template asks before discarding a draft', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Quitar campo'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(DropdownButtonFormField<String>).last;
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('General alternativa').last);
    await tester.pumpAndSettle();
    expect(find.text('¿Descartar cambios sin publicar?'), findsOneWidget);
    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    await publish(tester);
    expect(publications.single['p_base_id'], 'original');
    expect(publications.single['p_definicion'], {'fields': []});
  });

  Future<void> selectAlternative(WidgetTester tester) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pediatría'), findsNothing);
    await tester.tap(find.textContaining('General alternativa').last);
    await tester.pumpAndSettle();
  }

  testWidgets('only custom versions can be renamed within the hospital', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Renombrar versión del hospital'), findsNothing);
    await selectAlternative(tester);
    await tester.tap(find.text('Renombrar versión del hospital'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Hospital · General',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(renames.single, {
      'p_empresa_id': 'company',
      'p_sucursal_id': 'branch',
      'p_plantilla_id': 'alternative',
      'p_nombre': 'Hospital · General',
      'p_nombre_anterior': 'General alternativa',
    });
    expect(find.textContaining('Hospital · General'), findsOneWidget);
    expect(publications, isEmpty);
  });

  testWidgets(
    'an existing hospital version can be activated without duplicating it',
    (tester) async {
      await open(tester);
      await selectAlternative(tester);
      await tester.ensureVisible(find.text('Usar esta versión en la clínica'));
      await tester.tap(find.text('Usar esta versión en la clínica'));
      await tester.pumpAndSettle();
      expect(activations.single, {
        'p_empresa_id': 'company',
        'p_sucursal_id': 'branch',
        'p_especialidad_id': 'specialty',
        'p_plantilla_id': 'alternative',
        'p_actual_id': 'original',
      });
      expect(publications, isEmpty);
      expect(
        find.text('Versión activada para consultas nuevas de esta clínica.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('doctor catalog exposes only authorized specialties', (
    tester,
  ) async {
    doctorCatalog = true;
    await open(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    expect(find.text('Otra'), findsNothing);
    expect(find.textContaining('Pediatría'), findsNothing);
  });

  testWidgets(
    'old backend explains the missing operation and does not publish',
    (tester) async {
      installed = false;
      await open(tester);
      expect(find.textContaining('requiere actualizar'), findsOneWidget);
      expect(find.text('Publicar nueva versión'), findsNothing);
      expect(publications, isEmpty);
    },
  );
}
