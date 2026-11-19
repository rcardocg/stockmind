import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/features/auth/presentation/screens/login_screen.dart'
    as legacy;
import 'package:stockmind/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:stockmind/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:stockmind/models/appointment_model.dart';
import 'package:stockmind/models/consulta_model.dart';
import 'package:stockmind/models/contacto_emergencia_model.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/models/patient_model.dart';
import 'package:stockmind/providers/app_providers.dart';
import 'package:stockmind/providers/appointment_provider.dart';
import 'package:stockmind/providers/consulta_provider.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/providers/especialidad_provider.dart';
import 'package:stockmind/providers/inventory_flow_provider.dart';
import 'package:stockmind/providers/patient_provider.dart';
import 'package:stockmind/repositories/patient_repository.dart';
import 'package:stockmind/screens/auth/login_screen.dart';
import 'package:stockmind/screens/auth/temporary_password_screen.dart';
import 'package:stockmind/screens/clinic/emergency_screen.dart';
import 'package:stockmind/screens/clinic/patient_detail_screen.dart';
import 'package:stockmind/screens/organization/organization_screen.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/auth_storage.dart';

class _Patients extends PatientNotifier {
  @override
  Future<List<Patient>> build() async => [];
}

class _Appointments extends AppointmentNotifier {
  @override
  Future<List<Appointment>> build() async => [];
}

class _Consultations extends ConsultaNotifier {
  @override
  Future<List<Consulta>> build(String arg) async => [];
}

class _PatientRepository extends PatientRepository {
  @override
  Future<ContactoEmergencia?> getContactoEmergencia(String pacienteId) async =>
      null;
}

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://presentation.test',
      publishableKey: 'presentation-test',
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient(
        (request) async =>
            throw StateError('Unexpected request: ${request.url}'),
      ),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());
  for (final width in [320.0, 800.0, 1440.0]) {
    for (final dark in [false, true]) {
      testWidgets('Remaining modules width=$width dark=$dark', (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final screens = <Widget>[
          const LoginScreen(),
          TemporaryPasswordScreen(onChanged: () {}),
          const OrganizationScreen(),
          const WarehouseHomeScreen(),
          const EmergencyScreen(),
          PatientDetailScreen(
            patient: Patient(
              id: 'test',
              numeroExpediente: 'TEST-1',
              nombre: 'Paciente de prueba',
            ),
          ),
          const legacy.LoginScreen(),
          const ForgotPasswordScreen(),
          const DashboardScreen(),
        ];
        for (final screen in screens) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                developmentRoleProvider.overrideWith((ref) => UserRole.ADMIN),
                patientsProvider.overrideWith(_Patients.new),
                appointmentsProvider.overrideWith(_Appointments.new),
                consultasProvider.overrideWith(_Consultations.new),
                patientRepositoryProvider.overrideWith(
                  (ref) => _PatientRepository(),
                ),
                especialidadesProvider.overrideWith((ref) async => []),
                inventoryConsultationOnlyProvider.overrideWith((ref) => false),
                inventoryFlowRowsProvider.overrideWith(
                  (ref, table) async => [],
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
          expect(
            tester.takeException(),
            isNull,
            reason: screen.runtimeType.toString(),
          );
          if (screen is PatientDetailScreen) {
            await tester.tap(find.text('Editar Datos'));
            await tester.pumpAndSettle();
            expect(find.text('Guardar Cambios'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'Patient editing');
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }
}
