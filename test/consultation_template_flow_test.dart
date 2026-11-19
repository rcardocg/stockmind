import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/models/consulta_model.dart';
import 'package:stockmind/models/especialidad_model.dart';
import 'package:stockmind/models/patient_model.dart';
import 'package:stockmind/providers/app_providers.dart';
import 'package:stockmind/providers/especialidad_provider.dart';
import 'package:stockmind/repositories/consulta_repository.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/clinic/consulta_form_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

class _RecordingConsultations extends ConsultaRepository {
  Consulta? saved;
  @override
  Future<List<Consulta>> getConsultas(String patientId) async => [];
  @override
  Future<void> updateConsulta(Consulta consulta) async {
    saved = consulta;
  }

  @override
  Future<Consulta> addConsulta(
    Consulta consulta, {
    String? citaOrigenId,
  }) async {
    saved = consulta;
    return consulta;
  }
}

void main() {
  var templateRequests = 0;
  var rejectTemplate = false;
  late _RecordingConsultations repository;

  setUp(() async {
    repository = _RecordingConsultations();
    templateRequests = 0;
    rejectTemplate = false;
    OrganizationRepository.current = const OrganizationContext(
      empresaId: 'company',
      sucursalId: 'branch',
      tipo: 'hospital',
      rol: 'medico',
      administrador: false,
      consultaOnly: true,
    );
    await Supabase.initialize(
      url: 'https://clinical-forms.test',
      publishableKey: 'public-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        final endpoint = request.url.path.split('/').last;
        if (endpoint == 'directorio_referencias' ||
            endpoint == 'ocupacion_receptor') {
          final params = jsonDecode(request.body) as Map<String, dynamic>;
          expect(params['p_empresa_id'], 'company');
          expect(params['p_sucursal_origen_id'], 'branch');
          final result = endpoint == 'directorio_referencias'
              ? {
                  'clinicas': [
                    {'id': 'north', 'nombre': 'Norte'},
                  ],
                  'especialidades': [
                    {'id': 'peds', 'nombre': 'Pediatría'},
                  ],
                  'medicos': [
                    {
                      'id': 'receiver',
                      'email': 'receiver@hospital.test',
                      'sucursal_id': 'north',
                      'especialidad_id': 'peds',
                    },
                  ],
                }
              : {'disponibilidad': 'sin_confirmar', 'ocupaciones': []};
          if (endpoint == 'ocupacion_receptor') {
            expect(params['p_medico_id'], 'receiver');
            expect(params['p_especialidad_id'], 'peds');
            expect(params['p_sucursal_destino_id'], 'north');
          }
          return http.Response(
            jsonEncode(result),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }
        expect(request.url.path.split('/').last, 'plantilla_clinica');
        templateRequests++;
        return http.Response(
          jsonEncode(
            rejectTemplate
                ? {'code': '42501', 'message': 'No autorizado'}
                : {
                    'id': 'new-template',
                    'version': 3,
                    'definicion': {'fields': []},
                  },
          ),
          rejectTemplate ? 403 : 200,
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

  Future<void> open(WidgetTester tester, {Consulta? original}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          especialidadesProvider.overrideWith(
            (ref) async => [
              Especialidad(id: 'specialty', nombre: 'Ginecología'),
            ],
          ),
          consultaRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ConsultaFormScreen(
                      params: ConsultaFormParams(
                        patient: Patient(
                          id: 'patient',
                          numeroExpediente: 'PX1',
                          nombre: 'Paciente',
                        ),
                        consultaOriginal: original,
                        especialidadIdInicial: 'specialty',
                      ),
                    ),
                  ),
                ),
                child: const Text('Abrir consulta'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir consulta'));
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find
          .descendant(
            of: find.byType(Form).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  for (final withSnapshot in [true, false]) {
    testWidgets(
      'editing preserves historical template metadata, snapshot: $withSnapshot',
      (tester) async {
        final original = Consulta(
          id: 'consultation',
          pacienteId: 'patient',
          especialidadId: 'specialty',
          tipoConsulta: 'cita',
          fechaConsulta: DateTime(2026, 10, 20),
          quejaPrincipal: 'Motivo',
          diagnostico: 'Diagnóstico',
          tratamiento: 'Indicaciones',
          plantillaId: withSnapshot ? 'historical-template' : null,
          plantillaVersion: withSnapshot ? 2 : null,
          plantillaSnapshot: withSnapshot
              ? {
                  'fields': [
                    {
                      'key': 'historic',
                      'label': 'Campo histórico',
                      'type': 'text',
                    },
                  ],
                }
              : null,
          datosAdicionales: {'historic': 'Respuesta original'},
        );
        await open(tester, original: original);
        expect(templateRequests, 0);
        final specialty = tester.widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>).first,
        );
        expect(specialty.onChanged, isNull);
        await show(tester, find.textContaining('Guardar Cambios'));
        await tester.tap(find.textContaining('Guardar Cambios'));
        await tester.pumpAndSettle();
        expect(repository.saved, isNotNull);
        expect(repository.saved!.plantillaId, original.plantillaId);
        expect(repository.saved!.plantillaVersion, original.plantillaVersion);
        expect(
          repository.saved!.datosAdicionales!['historic'],
          'Respuesta original',
        );
        expect(templateRequests, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'empty published gynecology template does not restore removed fields',
    (tester) async {
      await open(tester);
      expect(templateRequests, 1);
      final list = tester.widget<ListView>(find.byType(ListView).first);
      final children =
          (list.childrenDelegate as SliverChildListDelegate).children;
      expect(
        children.whereType<ExpansionTile>().any(
          (tile) =>
              (tile.title as Text).data?.contains('Variables de Ginecología') ==
              true,
        ),
        isFalse,
      );
      for (final label in [
        'Motivo de consulta / Queja principal *',
        'Diagnóstico clínico *',
        'Tratamiento e indicaciones médicas *',
      ]) {
        final field = find.widgetWithText(TextFormField, label);
        await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await show(tester, field);
        await tester.enterText(field, 'Texto de prueba');
      }
      await show(tester, find.text('Finalizar y Registrar Atención'));
      await tester.tap(find.text('Finalizar y Registrar Atención'));
      await tester.pumpAndSettle();
      expect(repository.saved!.plantillaId, 'new-template');
      expect(repository.saved!.plantillaVersion, 3);
      expect(repository.saved!.datosAdicionales, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'new reference uses the receiver agenda instead of the origin specialty catalog',
    (tester) async {
      await open(tester);
      for (final label in [
        'Motivo de consulta / Queja principal *',
        'Diagnóstico clínico *',
        'Tratamiento e indicaciones médicas *',
      ]) {
        final field = find.widgetWithText(TextFormField, label);
        await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await show(tester, field);
        await tester.enterText(field, 'Texto de prueba');
      }
      await show(tester, find.text('Derivación'));
      await tester.tap(find.text('Derivación'));
      await tester.pumpAndSettle();
      for (final entry in {
        'Clínica / área receptora': 'Norte',
        'Especialidad receptora': 'Pediatría',
        'Médico receptor': 'receiver@hospital.test',
      }.entries) {
        final dropdown = find.byWidgetPredicate(
          (w) =>
              w is DropdownButtonFormField<String> &&
              w.decoration.labelText == entry.key,
        );
        await show(tester, dropdown);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text(entry.value).last);
        await tester.pumpAndSettle();
      }
      final reason = find.widgetWithText(
        TextFormField,
        'Motivo de referencia *',
      );
      await show(tester, reason);
      await tester.enterText(reason, 'Valoración pediátrica');
      final proposed = find.text('Proponer hora * (sin confirmar)');
      await show(tester, proposed);
      await tester.tap(proposed);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final timeFields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(timeFields.at(0), '11');
      await tester.enterText(timeFields.at(1), '00');
      if (find.text('AM').evaluate().isNotEmpty) {
        await tester.tap(find.text('AM'));
      }
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await show(tester, find.text('Finalizar y Registrar Atención'));
      await tester.tap(find.text('Finalizar y Registrar Atención'));
      await tester.pumpAndSettle();
      expect(repository.saved!.derivadoAEspecialidadId, 'peds');
      expect(
        repository.saved!.referenciaDestino!['hora_propuesta'],
        '11:00:00',
      );
      expect(
        repository.saved!.referenciaDestino!['medico_usuario_id'],
        'receiver',
      );
      expect(
        repository.saved!.referenciaDestino!['motivo'],
        'Valoración pediátrica',
      );
      expect(
        repository.saved!.toJson()['referencia_destino'],
        repository.saved!.referenciaDestino,
      );
    },
  );

  testWidgets('failed template loading blocks saving and allows a retry', (
    tester,
  ) async {
    rejectTemplate = true;
    await open(tester);
    await show(tester, find.text('Finalizar y Registrar Atención'));
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
      isNull,
    );
    expect(repository.saved, isNull);
    // Scroll back to the error and retry after server authorization recovers.
    await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await show(tester, find.text('Reintentar cargar formulario'));
    rejectTemplate = false;
    await tester.tap(find.text('Reintentar cargar formulario'));
    await tester.pumpAndSettle();
    expect(templateRequests, 2);
    expect(find.text('Reintentar cargar formulario'), findsNothing);
  });
}
