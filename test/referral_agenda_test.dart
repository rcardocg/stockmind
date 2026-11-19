import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/repositories/appointment_repository.dart';
import 'package:stockmind/widgets/referral_agenda_section.dart';
import 'package:stockmind/models/consulta_model.dart';
import 'package:stockmind/widgets/consulta_card.dart';

class _Agenda extends AppointmentRepository {
  bool fail = false;
  Completer<Map<String, dynamic>>? pending;
  final requests = <Map<String, String>>[];
  List<Map<String, dynamic>> occupation = [];
  @override
  Future<Map<String, dynamic>> getReferralDirectory() async => {
    'clinicas': [
      {'id': 'north', 'nombre': 'Norte'},
      {'id': 'south', 'nombre': 'Sur'},
    ],
    'especialidades': [
      {'id': 'peds', 'nombre': 'Pediatría'},
      {'id': 'gyn', 'nombre': 'Ginecología'},
    ],
    'medicos': [
      {
        'id': 'receiver',
        'email': 'receiver@hospital.test',
        'sucursal_id': 'north',
        'especialidad_id': 'peds',
      },
      {
        'id': 'other',
        'email': 'other@hospital.test',
        'sucursal_id': 'south',
        'especialidad_id': 'gyn',
      },
    ],
  };
  @override
  Future<Map<String, dynamic>> getReceiverOccupation({
    required String clinicId,
    required String specialtyId,
    required String doctorId,
    required String date,
  }) async {
    requests.add({
      'clinic': clinicId,
      'specialty': specialtyId,
      'doctor': doctorId,
      'date': date,
    });
    if (fail) throw StateError('Agenda no autorizada');
    if (pending != null) return pending!.future;
    return {'disponibilidad': 'sin_confirmar', 'ocupaciones': occupation};
  }
}

void main() {
  late _Agenda repo;
  Map<String, dynamic>? selected;
  late GlobalKey<FormState> form;
  setUp(() {
    repo = _Agenda();
    selected = null;
    form = GlobalKey<FormState>();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Form(
              key: form,
              child: ReferralAgendaSection(
                repository: repo,
                onChanged: (value) => selected = value,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label, String option) async {
    final dropdown = find.byWidgetPredicate(
      (w) =>
          w is DropdownButtonFormField<String> &&
          w.decoration.labelText == label,
    );
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(option).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> receiver(WidgetTester tester) async {
    await choose(tester, 'Clínica / área receptora', 'Norte');
    await choose(tester, 'Especialidad receptora', 'Pediatría');
    await choose(tester, 'Médico receptor', 'receiver@hospital.test');
    await tester.pumpAndSettle();
  }

  Future<void> reason(WidgetTester tester) async {
    final field = find.widgetWithText(TextFormField, 'Motivo de referencia *');
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Valoración pediátrica');
    await tester.pump();
  }

  testWidgets(
    'empty occupation stays unconfirmed and does not invent free slots',
    (tester) async {
      await open(tester);
      expect(form.currentState!.validate(), isFalse);
      await receiver(tester);
      await reason(tester);
      expect(form.currentState!.validate(), isTrue);
      expect(find.text('Disponibilidad sin confirmar'), findsOneWidget);
      expect(
        find.text('Sin citas activas registradas para esta fecha.'),
        findsOneWidget,
      );
      expect(selected!['sucursal_id'], 'north');
      expect(selected!['especialidad_id'], 'peds');
      expect(selected!['medico_usuario_id'], 'receiver');
      expect(selected!['hora_propuesta'], isNull);
      expect(selected!['motivo'], 'Valoración pediátrica');
      expect(repo.requests.single['doctor'], 'receiver');
      expect(find.textContaining('Disponible a las'), findsNothing);
    },
  );

  testWidgets('a receiver change clears the checked agenda and destination', (
    tester,
  ) async {
    await open(tester);
    await receiver(tester);
    await reason(tester);
    expect(selected, isNotNull);
    await choose(tester, 'Clínica / área receptora', 'Sur');
    expect(selected, isNull);
    expect(find.text('Disponibilidad sin confirmar'), findsNothing);
    expect(form.currentState!.validate(), isFalse);
    await choose(tester, 'Especialidad receptora', 'Ginecología');
    await choose(tester, 'Médico receptor', 'other@hospital.test');
    await tester.pumpAndSettle();
    expect(selected!['medico_usuario_id'], 'other');
    expect(selected!['especialidad_id'], 'gyn');
  });

  testWidgets(
    'a failed lookup cannot be used as an empty agenda and can retry',
    (tester) async {
      repo.fail = true;
      await open(tester);
      await receiver(tester);
      await reason(tester);
      expect(selected, isNull);
      expect(form.currentState!.validate(), isFalse);
      expect(find.textContaining('Agenda no autorizada'), findsOneWidget);
      expect(
        find.text('Sin citas activas registradas para esta fecha.'),
        findsNothing,
      );
      repo.fail = false;
      await tester.ensureVisible(find.text('Actualizar ocupación'));
      await tester.tap(find.text('Actualizar ocupación'));
      await tester.pumpAndSettle();
      expect(selected, isNotNull);
    },
  );

  testWidgets(
    'late occupation responses from a different receiver are ignored',
    (tester) async {
      repo.pending = Completer<Map<String, dynamic>>();
      await open(tester);
      await choose(tester, 'Clínica / área receptora', 'Norte');
      await choose(tester, 'Especialidad receptora', 'Pediatría');
      await choose(tester, 'Médico receptor', 'receiver@hospital.test');
      await choose(tester, 'Clínica / área receptora', 'Sur');
      repo.pending!.complete({
        'disponibilidad': 'sin_confirmar',
        'ocupaciones': [],
      });
      await tester.pumpAndSettle();
      expect(selected, isNull);
      expect(find.text('Disponibilidad sin confirmar'), findsNothing);
      expect(form.currentState!.validate(), isFalse);
    },
  );

  testWidgets(
    'occupied starts are listed without patient data or made-up end times',
    (tester) async {
      repo.occupation = [
        {'hora_cita': '09:00:00', 'estado': 'pendiente'},
      ];
      await open(tester);
      await receiver(tester);
      expect(
        find.text('Inicio ocupado: 09:00:00 · pendiente · fin desconocido'),
        findsOneWidget,
      );
      expect(find.text('Disponibilidad sin confirmar'), findsOneWidget);
      expect(find.textContaining('09:30'), findsNothing);
    },
  );
  testWidgets('a proposed occupied start blocks saving until it is removed', (
    tester,
  ) async {
    repo.occupation = [
      {'hora_cita': '09:00:00', 'estado': 'pendiente'},
    ];
    await open(tester);
    await receiver(tester);
    await reason(tester);
    final propose = find.text('Proponer hora (opcional, sin confirmar)');
    await tester.ensureVisible(propose);
    await tester.tap(propose);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final inputs = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(inputs.at(0), '9');
    await tester.enterText(inputs.at(1), '00');
    if (find.text('AM').evaluate().isNotEmpty) {
      await tester.tap(find.text('AM'));
    }
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(form.currentState!.validate(), isFalse);
    expect(
      find.textContaining('La hora de inicio ya está ocupada'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Quitar hora propuesta'));
    await tester.tap(find.text('Quitar hora propuesta'));
    await tester.pumpAndSettle();
    expect(selected, isNotNull);
    expect(form.currentState!.validate(), isTrue);
  });
  testWidgets(
    'saved reference keeps its destination and unconfirmed state in history',
    (tester) async {
      final original = Consulta.fromJson({
        'id': 'consultation',
        'paciente_id': 'patient',
        'especialidad_id': 'gyn',
        'fecha_consulta': '2026-10-20T10:00:00Z',
        'resultado': 'derivacion',
        'derivado_a_especialidad_id': 'peds',
        'referencia_destino': {
          'sucursal_nombre': 'Norte',
          'especialidad_nombre': 'Pediatría',
          'medico_email': 'receiver@hospital.test',
          'fecha_propuesta': '2026-11-10',
          'hora_propuesta': null,
          'motivo': 'Valoración pediátrica',
          'disponibilidad': 'sin_confirmar',
        },
      });
      final copy = original.copyWith(observaciones: 'Nota posterior');
      expect(copy.referenciaDestino, original.referenciaDestino);
      expect(copy.toJson()['referencia_destino'], original.referenciaDestino);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ConsultaCard(consulta: copy)),
          ),
        ),
      );
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('REFERENCIA ORIGINAL AL ENVIAR'), findsOneWidget);
      expect(find.text('receiver@hospital.test'), findsOneWidget);
      expect(find.text('Valoración pediátrica'), findsOneWidget);
      expect(
        find.text(
          'Disponibilidad sin confirmar. El estado actual y la cita del traspaso se consultan en el buzón.',
        ),
        findsOneWidget,
      );
    },
  );
}
