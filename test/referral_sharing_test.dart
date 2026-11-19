import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/models/appointment_model.dart';
import 'package:stockmind/models/patient_model.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/repositories/referral_repository.dart';
import 'package:stockmind/screens/clinic/referrals_screen.dart';
import 'package:stockmind/screens/clinic/consulta_form_screen.dart';
import 'package:stockmind/widgets/consulta_card.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

const _context = OrganizationContext(
  empresaId: 'hospital',
  sucursalId: 'destination',
  tipo: 'hospital',
  rol: 'medico',
  administrador: false,
);

Map<String, dynamic> _row({bool incoming = true, String state = 'pendiente'}) =>
    {
      'consulta_id': 'source-consultation',
      'paciente_id': 'patient',
      'paciente_nombre': 'Paciente referido',
      'numero_expediente': 'PX-1',
      'recibida': incoming,
      'estado': state,
      'origen': {
        'medico': 'origen@hospital.test',
        'clinica': 'Clínica de origen',
        'especialidad': 'General',
        'fecha_consulta': '2026-10-30',
      },
      'destino': {
        'medico_email': 'receptor@hospital.test',
        'sucursal_nombre': 'Destino',
        'especialidad_nombre': 'Pediatría',
        'motivo': 'Valorar paciente',
        'fecha_propuesta': DateTime.now()
            .add(const Duration(days: 10))
            .toIso8601String()
            .split('T')
            .first,
        'hora_propuesta': '10:00:00',
      },
      'resumen': {
        'diagnostico': 'Diagnóstico de origen',
        'tratamiento': 'Tratamiento previo',
      },
    };

Map<String, dynamic> _record() => {
  'paciente': {
    'id': 'patient',
    'numero_expediente': 'PX-1',
    'nombre': 'Paciente referido',
  },
  'contacto': {'nombre': 'Familiar', 'telefono': '1234'},
  'puede_atender': true,
  'cita_traspaso': {
    'id': 'appointment',
    'paciente_id': 'patient',
    'especialidad_id': 'peds',
    'fecha_cita': '2026-11-20',
    'hora_cita': '10:00:00',
    'estado': 'pendiente',
  },
  'contexto_previo': {
    'motivo': 'Valorar paciente',
    'hallazgos': 'Hallazgos previos',
    'indicaciones': 'Indicaciones previas',
    'origen': {
      'medico': 'origen@hospital.test',
      'clinica': 'Clínica de origen',
    },
  },
  'consultas': [
    {
      'autor': 'origen@hospital.test',
      'clinica': 'Clínica de origen',
      'especialidad': 'General',
      'consulta': {
        'id': 'source-consultation',
        'paciente_id': 'patient',
        'especialidad_id': 'general',
        'tipo_consulta': 'cita',
        'fecha_consulta': '2026-10-30',
        'diagnostico': 'Historial original',
        'plantilla_id': 'historical',
        'plantilla_version': 2,
        'plantilla_snapshot': {
          'fields': [
            {'key': 'old', 'label': 'Campo histórico', 'type': 'text'},
          ],
        },
        'datos_adicionales': {'old': 'Respuesta histórica'},
      },
    },
  ],
};

class _Referrals extends ReferralRepository {
  List<Map<String, dynamic>> rows = [_row()];
  bool fail = false, failOccupation = false, canAttend = true;
  List<Map<String, dynamic>> occupied = [];
  int cancellations = 0, contexts = 0;
  bool failContext = false;
  final slots = <Map<String, String?>>[];
  int reads = 0, records = 0;
  final responses = <bool>[];
  Completer<void>? pending;
  @override
  Future<List<Map<String, dynamic>>> inbox() async {
    reads++;
    if (fail) throw StateError('Sin autorización');
    return rows;
  }

  @override
  Future<Map<String, dynamic>> respond(
    String consultationId,
    bool accept, {
    String? date,
    String? time,
  }) async {
    slots.add({'date': date, 'time': time});
    expect(consultationId, 'source-consultation');
    responses.add(accept);
    if (pending != null) await pending!.future;
    if (fail) throw StateError('La referencia ya fue respondida');
    rows = [_row(state: accept ? 'aceptada' : 'rechazada')];
    return {
      'estado': accept ? 'aceptada' : 'rechazada',
      'cita_id': 'appointment',
    };
  }

  @override
  Future<Map<String, dynamic>> occupation(
    String consultationId,
    String date,
  ) async {
    if (failOccupation) throw StateError('No disponible');
    return {'ocupaciones': occupied};
  }

  @override
  Future<Map<String, dynamic>?> contextForAppointment(
    String appointmentId,
  ) async {
    contexts++;
    if (failContext) throw StateError('No se pudo leer la consulta previa');
    return _record()['contexto_previo'] as Map<String, dynamic>;
  }

  @override
  Future<void> cancel(String consultationId) async {
    cancellations++;
    rows = [_row(incoming: false, state: 'cancelada')];
  }

  @override
  Future<Map<String, dynamic>> record(String patientId) async {
    expect(patientId, 'patient');
    records++;
    if (fail) throw StateError('Acceso revocado');
    return {..._record(), 'puede_atender': canAttend};
  }
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Referrals repo, {
  bool dev = false,
  Widget? home,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      referralRepositoryProvider.overrideWithValue(repo),
      organizationContextProvider.overrideWith((ref) => _context),
      developmentRoleProvider.overrideWith(
        (ref) => dev ? UserRole.CLINIC : null,
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home ?? const ReferralsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _respond(WidgetTester tester, bool accept) async {
  final button = find.text(accept ? 'Aceptar' : 'Rechazar');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(accept ? 'Confirmar traspaso' : 'Rechazar traspaso'),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Pendiente muestra origen y resumen; aceptar habilita el expediente',
    (tester) async {
      final repo = _Referrals();
      await _open(tester, repo);
      expect(find.textContaining('origen@hospital.test'), findsOneWidget);
      expect(find.text('Abrir expediente'), findsNothing);
      await _respond(tester, true);
      expect(repo.responses, [true]);
      expect(repo.slots.single['time'], '10:00:00');
      expect(find.text('Abrir expediente'), findsOneWidget);
      expect(find.text('Aceptar'), findsNothing);
      await tester.tap(find.text('Abrir expediente'));
      await tester.pumpAndSettle();
      expect(find.text('Expediente por traspaso'), findsOneWidget);
      expect(find.textContaining('Familiar'), findsOneWidget);
      expect(find.byType(ConsultaCard), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      await tester.ensureVisible(find.byType(ConsultaCard));
      await tester.tap(find.textContaining('Consulta ·'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Respuesta histórica'), findsOneWidget);
    },
  );

  testWidgets('Rechazar no habilita expediente ni cambia la consulta', (
    tester,
  ) async {
    final repo = _Referrals();
    await _open(tester, repo);
    await _respond(tester, false);
    expect(repo.responses, [false]);
    expect(find.text('Recibida · rechazada'), findsOneWidget);
    expect(find.text('Abrir expediente'), findsNothing);
    expect(repo.records, 0);
  });

  testWidgets(
    'Cancelar confirmación y referencias enviadas no permiten responder',
    (tester) async {
      final repo = _Referrals();
      final container = await _open(tester, repo);
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      expect(repo.responses, isEmpty);
      repo.rows = [_row(incoming: false)];
      container.invalidate(referralsProvider);
      await tester.pumpAndSettle();
      expect(find.text('Aceptar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
    },
  );

  testWidgets('Error conserva el pendiente y permite actualizar', (
    tester,
  ) async {
    final repo = _Referrals();
    final container = await _open(tester, repo);
    repo.fail = true;
    await _respond(tester, true);
    expect(
      find.textContaining('No se pudo completar el traspaso:'),
      findsOneWidget,
    );
    expect(find.text('Aceptar'), findsOneWidget);
    container.invalidate(referralsProvider);
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudieron cargar'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(find.text('Aceptar'), findsOneWidget);
  });

  testWidgets(
    'Contexto nuevo descarta el resultado tardío y el expediente anterior',
    (tester) async {
      final repo = _Referrals();
      final container = await _open(tester, repo);
      repo.pending = Completer<void>();
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar traspaso'));
      await tester.pump();
      repo.rows = [];
      container
          .read(organizationContextProvider.notifier)
          .state = const OrganizationContext(
        empresaId: 'other',
        sucursalId: 'other-clinic',
        tipo: 'hospital',
        rol: 'medico',
        administrador: false,
      );
      await tester.pumpAndSettle();
      repo.pending!.complete();
      await tester.pumpAndSettle();
      expect(
        find.text('Traspaso aceptado: asignación y cita confirmadas.'),
        findsNothing,
      );
      expect(find.text('Abrir expediente'), findsNothing);
      expect(
        find.text('Sin solicitudes de traspaso recibidas ni enviadas.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Desarrollo no consulta referencias ni expedientes remotos', (
    tester,
  ) async {
    final repo = _Referrals();
    final container = await _open(tester, repo, dev: true);
    expect(repo.reads, 0);
    expect(find.text('Aceptar'), findsNothing);
    await expectLater(
      container.read(referredRecordProvider('patient').future),
      throwsStateError,
    );
    expect(repo.records, 0);
  });

  testWidgets('Expediente revocado muestra error y reintento', (tester) async {
    final repo = _Referrals()..fail = true;
    await _open(
      tester,
      repo,
      home: const ReferredRecordScreen(patientId: 'patient'),
    );
    expect(find.textContaining('Acceso revocado'), findsOneWidget);
    expect(find.text('Registrar mi atención'), findsNothing);
    repo.fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar mi atención'), findsOneWidget);
  });

  testWidgets('Buzón estrecho con texto al 200% conserva las acciones', (
    tester,
  ) async {
    await _open(tester, _Referrals(), scale: 2);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Aceptar'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Rechazar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'El solicitante puede cancelar una pendiente sin habilitar expediente',
    (tester) async {
      final repo = _Referrals()..rows = [_row(incoming: false)];
      await _open(tester, repo);
      await tester.ensureVisible(find.text('Cancelar solicitud'));
      await tester.tap(find.text('Cancelar solicitud'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancelar solicitud'));
      await tester.pumpAndSettle();
      expect(repo.cancellations, 1);
      expect(find.text('Enviada · cancelada'), findsOneWidget);
      expect(find.text('Abrir expediente'), findsNothing);
    },
  );

  testWidgets('Ocupación fallida y hora ocupada bloquean la aceptación', (
    tester,
  ) async {
    final repo = _Referrals()..failOccupation = true;
    await _open(tester, repo);
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Confirmar traspaso');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(
      find.textContaining('No se pudo comprobar la agenda'),
      findsOneWidget,
    );
    repo.failOccupation = false;
    repo.occupied = [
      {'hora_cita': '10:00:00'},
    ];
    await tester.tap(find.text('Actualizar ocupación'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(find.textContaining('El inicio está ocupado'), findsOneWidget);
    await tester.tap(find.text('Hora: 10:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '11');
    await tester.enterText(fields.at(1), '00');
    if (find.text('AM').evaluate().isNotEmpty) {
      await tester.tap(find.text('AM'));
    }
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(repo.slots.single['time'], '11:00:00');
  });

  testWidgets(
    'El origen tiene lectura del historial y no inicia la cita del receptor',
    (tester) async {
      await _open(
        tester,
        _Referrals()..canAttend = false,
        home: const ReferredRecordScreen(patientId: 'patient'),
      );
      expect(find.text('Registrar mi atención'), findsNothing);
      expect(
        find.textContaining('La atención corresponde al médico responsable'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'La nueva atención recibe la cita y contexto previo sin copiar respuestas',
    (tester) async {
      await _open(
        tester,
        _Referrals(),
        home: const ReferredRecordScreen(patientId: 'patient'),
      );
      await tester.tap(find.text('Registrar mi atención'));
      await tester.pumpAndSettle();
      final params = tester
          .widget<ConsultaFormScreen>(find.byType(ConsultaFormScreen))
          .params;
      expect(params.citaOrigen!.id, 'appointment');
      expect(params.especialidadIdInicial, 'peds');
      expect(params.bloquearEspecialidad, isTrue);
      expect(params.consultaOriginal, isNull);
      expect(params.contextoPrevio!['hallazgos'], 'Hallazgos previos');
      expect(
        find.textContaining('Contexto de la consulta previa'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Desde la agenda se recupera el contexto previo y se puede reintentar',
    (tester) async {
      final repo = _Referrals()..failContext = true;
      await _open(
        tester,
        repo,
        home: ConsultaFormScreen(
          params: ConsultaFormParams(
            patient: Patient(
              id: 'patient',
              numeroExpediente: 'PX',
              nombre: 'Paciente',
            ),
            citaOrigen: Appointment(
              id: 'appointment',
              patientId: 'patient',
              especialidadId: 'peds',
              fechaCita: DateTime(2026, 11, 20),
              horaCita: '10:00',
            ),
          ),
        ),
      );
      expect(repo.contexts, 1);
      expect(
        find.textContaining('No se pudo cargar el contexto de la cita'),
        findsOneWidget,
      );
      repo.failContext = false;
      await tester.tap(find.text('Reintentar contexto previo'));
      await tester.pumpAndSettle();
      expect(repo.contexts, 2);
      expect(
        find.textContaining('Hallazgos: Hallazgos previos'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test('Las RPC envían contexto y nunca una identidad receptora elegida por el cliente', () async {
    final requests = <String, Map<String, dynamic>>{};
    OrganizationRepository.current = _context;
    await Supabase.initialize(
      url: 'https://sharing.test',
      publishableKey: 'test-public',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient((request) async {
        final name = request.url.path.split('/').last;
        requests[name] = jsonDecode(request.body) as Map<String, dynamic>;
        final Object response = switch (name) {
          'ocupacion_traspaso' => {'ocupaciones': []},
          'contexto_cita_traspaso' => _record()['contexto_previo'],
          'cancelar_traspaso' => {'estado': 'cancelada'},
          'referencias_medico' => [_row()],
          'expediente_referido' => _record(),
          'responder_referencia' => {'estado': 'aceptada'},
          _ => throw StateError('Unexpected request: ${request.url}'),
        };
        return http.Response(
          jsonEncode(response),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    try {
      final repository = ReferralRepository();
      expect((await repository.inbox()).single['estado'], 'pendiente');
      await repository.respond(
        'source-consultation',
        true,
        date: '2026-11-20',
        time: '11:00:00',
      );
      await repository.occupation('source-consultation', '2026-11-20');
      await repository.cancel('source-consultation');
      expect(
        (await repository.contextForAppointment('appointment'))!['hallazgos'],
        'Hallazgos previos',
      );
      expect((await repository.record('patient'))['paciente']['id'], 'patient');
      for (final params in requests.values) {
        expect(params['p_empresa_id'], 'hospital');
        expect(params['p_sucursal_id'], 'destination');
        expect(params.containsKey('p_medico_id'), isFalse);
      }
      expect(requests['responder_referencia']!['p_aceptar'], true);
      expect(requests['responder_referencia']!['p_hora'], '11:00:00');
      expect(requests['ocupacion_traspaso']!['p_fecha'], '2026-11-20');
      expect(requests['expediente_referido']!['p_paciente_id'], 'patient');
    } finally {
      OrganizationRepository.current = null;
      await Supabase.instance.dispose();
    }
  });
}
