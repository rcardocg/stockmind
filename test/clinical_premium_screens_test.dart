import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/appointment_model.dart';
import 'package:stockmind/models/patient_model.dart';
import 'package:stockmind/providers/appointment_provider.dart';
import 'package:stockmind/providers/especialidad_provider.dart';
import 'package:stockmind/providers/patient_provider.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/clinic/add_patient_screen.dart';
import 'package:stockmind/screens/clinic/appointments_screen.dart';
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/widgets/clinical_layout.dart';

class _Patients extends PatientNotifier {
  @override
  Future<List<Patient>> build() async => [];
}

class _Appointments extends AppointmentNotifier {
  @override
  Future<List<Appointment>> build() async => [];
}

void main() {
  for (final width in [320.0, 800.0, 1440.0]) {
    for (final dark in [false, true]) {
      testWidgets('Clinical layouts width=$width dark=$dark', (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final screen in [
          const ClinicHomeScreen(),
          const AppointmentsScreen(),
          const AddPatientScreen(),
        ]) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                patientsProvider.overrideWith(_Patients.new),
                appointmentsProvider.overrideWith(_Appointments.new),
                especialidadesProvider.overrideWith((ref) async => []),
                organizationContextProvider.overrideWith(
                  (ref) => const OrganizationContext(
                    empresaId: 'company',
                    sucursalId: 'clinic',
                    tipo: 'hospital',
                    rol: 'medico',
                    administrador: false,
                    empresaNombre: 'Hospital',
                    sucursalNombre: 'Clínica',
                  ),
                ),
              ],
              child: MaterialApp(
                theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(width < 1000 ? 2 : 1),
                  ),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$screen');
          expect(
            tester.getSize(find.byType(ClinicalContent).first).width,
            lessThanOrEqualTo(width),
          );
          if (screen is AppointmentsScreen) {
            final calendar = find.byType(TableCalendar<Appointment>);
            final heading = find.textContaining('Citas del');
            if (width == 1440) {
              expect(
                tester.getTopLeft(heading).dx,
                greaterThan(tester.getTopRight(calendar).dx),
              );
            } else {
              expect(
                tester.getTopLeft(heading).dy,
                greaterThan(tester.getBottomLeft(calendar).dy),
              );
            }
          }
          if (screen is AddPatientScreen) {
            expect(
              tester.state<FormState>(find.byType(Form)).validate(),
              isFalse,
            );
            await tester.pumpAndSettle();
            expect(find.text('Requerido'), findsNWidgets(2));
            await tester.scrollUntilVisible(
              find.text('Guardar Paciente'),
              400,
              scrollable: find
                  .descendant(
                    of: find.byType(Form).first,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );

            expect(tester.takeException(), isNull);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }
}
