import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/widgets/consultation_template_editor.dart';
import 'package:stockmind/widgets/especialidad_sections.dart';
import 'package:stockmind/widgets/consulta_card.dart';
import 'package:stockmind/models/consulta_model.dart';

void main() {
  testWidgets('edits a copy, preserves keys, orders and removes fields', (
    tester,
  ) async {
    final original = {
      'fields': [
        {'key': 'weight', 'label': 'Peso', 'type': 'number'},
        {'key': 'notes', 'label': 'Notas', 'type': 'text'},
      ],
    };
    Map<String, dynamic>? edited;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConsultationTemplateEditor(
              definition: original,
              onChanged: (value) => edited = value,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Peso').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del campo'),
      'Peso actual',
    );
    await tester.tap(find.text('Obligatorio'));
    await tester.tap(find.text('Guardar campo'));
    await tester.pumpAndSettle();
    expect((edited!['fields'] as List).first, containsPair('key', 'weight'));
    expect((edited!['fields'] as List).first, containsPair('required', true));
    await tester.tap(find.byTooltip('Bajar campo').first);
    await tester.pumpAndSettle();
    expect((edited!['fields'] as List).first['key'], 'notes');
    await tester.tap(find.byTooltip('Quitar campo').first);
    await tester.pumpAndSettle();
    expect((edited!['fields'] as List).length, 1);
    expect(original['fields']!.first['label'], 'Peso');
    expect(original['fields']!.length, 2);
    await tester.tap(find.text('Agregar campo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre del campo'),
      'Evolución',
    );
    await tester.tap(find.text('Guardar campo'));
    await tester.pumpAndSettle();
    expect((edited!['fields'] as List).last['key'], 'campo_1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a required boolean must be answered and accepts No', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final values = <String, dynamic>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: DynamicSpecialtySection(
              definition: const {
                'fields': [
                  {
                    'key': 'allergy',
                    'label': 'Alergia',
                    'type': 'boolean',
                    'required': true,
                  },
                ],
              },
              values: values,
              onChanged: (key, value) => values[key] = value,
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.tap(find.byType(DropdownButtonFormField<bool>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No').last);
    await tester.pumpAndSettle();
    expect(form.currentState!.validate(), isTrue);
    expect(values['allergy'], false);
  });
  testWidgets(
    'consultation history displays snapshot labels, order and negative answers',
    (tester) async {
      final consultation = Consulta(
        id: 'historic',
        pacienteId: 'patient',
        especialidadId: 'specialty',
        tipoConsulta: 'cita',
        fechaConsulta: DateTime(2026, 10, 20),
        plantillaVersion: 2,
        plantillaSnapshot: {
          'fields': [
            {
              'key': 'confirmed',
              'label': 'Etiqueta histórica',
              'type': 'boolean',
            },
            {'key': 'g', 'label': 'Etiqueta personalizada', 'type': 'text'},
          ],
        },
        datosAdicionales: {'confirmed': false, 'g': 'Respuesta histórica'},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConsultaCard(consulta: consultation),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Etiqueta histórica'), findsOneWidget);
      expect(find.text('No'), findsOneWidget);
      expect(find.textContaining('Etiqueta personalizada'), findsOneWidget);
      expect(find.text('Respuesta histórica'), findsOneWidget);
      expect(
        find.text('Variables de Especialidad (Ginecología)'),
        findsNothing,
      );
      expect(
        tester.getTopLeft(find.textContaining('Etiqueta histórica')).dy,
        lessThan(
          tester.getTopLeft(find.textContaining('Etiqueta personalizada')).dy,
        ),
      );
    },
  );
}
