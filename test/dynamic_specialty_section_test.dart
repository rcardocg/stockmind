import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/widgets/especialidad_sections.dart';

void main() {
  testWidgets('renders and validates fields from the consultation template', (
    tester,
  ) async {
    final key = GlobalKey<FormState>();
    final values = <String, dynamic>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: key,
            child: DynamicSpecialtySection(
              definition: const {
                'fields': [
                  {
                    'key': 'priority',
                    'label': 'Prioridad',
                    'type': 'select',
                    'required': true,
                    'options': ['Alta', 'Baja'],
                  },
                  {'key': 'score', 'label': 'Puntaje', 'type': 'number'},
                ],
              },
              values: values,
              onChanged: (field, value) => values[field] = value,
            ),
          ),
        ),
      ),
    );

    expect(key.currentState!.validate(), isFalse);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alta').last);
    await tester.enterText(find.widgetWithText(TextFormField, 'Puntaje'), '12');
    expect(key.currentState!.validate(), isTrue);
    expect(values, {'priority': 'Alta', 'score': '12'});
  });
}
