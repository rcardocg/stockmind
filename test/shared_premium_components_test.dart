import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/core/widgets/custom_button.dart';
import 'package:stockmind/models/appointment_model.dart';
import 'package:stockmind/widgets/appointment_card.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('Shared controls scale and preserve callbacks: dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      AppointmentCard(
                        appointment: Appointment(
                          id: 'test',
                          patientId: 'patient',
                          especialidadId: 'specialty',
                          fechaCita: DateTime(2026, 10, 30),
                          horaCita: '10:00',
                        ),
                        patientName: 'Paciente de prueba con nombre extenso',
                        especialidadNombre: 'Medicina interna',
                        onCancelar: () => calls++,
                        onRegistrarTriaje: () => calls++,
                        onIniciarConsulta: () => calls++,
                      ),
                      CustomButton(
                        text:
                            'Acción con una etiqueta extensa y texto ampliado',
                        onPressed: () => calls++,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final label in ['Cancelar', 'Llegó / Triaje', 'Atender Consulta']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }
      await tester.ensureVisible(find.byType(CustomButton));
      await tester.tap(find.byType(CustomButton));
      expect(calls, 4);
      expect(tester.takeException(), isNull);
    });
  }
}
