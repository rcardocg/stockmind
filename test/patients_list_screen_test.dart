import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/appointment_model.dart';
import 'package:stockmind/models/patient_model.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/providers/appointment_provider.dart';
import 'package:stockmind/providers/especialidad_provider.dart';
import 'package:stockmind/providers/patient_provider.dart';
import 'package:stockmind/repositories/organization_repository.dart';
import 'package:stockmind/screens/clinic/patients_list_screen.dart';
import 'package:stockmind/widgets/patient_card.dart';
import 'package:stockmind/widgets/application_scaffold.dart';

class _Patients extends PatientNotifier {
  _Patients(this.patients);
  final List<Patient> patients;
  int refreshes = 0;
  bool fail = false;

  @override
  Future<List<Patient>> build() async => patients;

  @override
  Future<void> refresh() async {
    refreshes++;
    state = const AsyncLoading();
    await Future<void>.delayed(Duration.zero);
    state = fail
        ? AsyncError('Error de prueba', StackTrace.current)
        : AsyncData(patients);
  }
}

class _Appointments extends AppointmentNotifier {
  @override
  Future<List<Appointment>> build() async => [];
}

final _ana = Patient(
  id: 'ana',
  numeroExpediente: 'EXP-123',
  nombre: 'Ana López',
  email: 'ana@example.test',
  telefono: '5555-1234',
);
final _luis = Patient(
  id: 'luis',
  numeroExpediente: 'EXP-456',
  nombre: 'Luis Pérez',
);

Future<void> _open(
  WidgetTester tester,
  _Patients patients, {
  Size size = const Size(1440, 900),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        patientsProvider.overrideWith(() => patients),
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
        theme: AppTheme.lightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const PatientsListScreen(),
        routes: {
          RouteNames.ADD_PATIENT: (_) =>
              const Scaffold(body: Text('Registro de paciente')),
          RouteNames.PATIENT_DETAIL: (context) {
            expect(ModalRoute.of(context)!.settings.arguments, same(_ana));
            return const Scaffold(body: Text('Expediente abierto'));
          },
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

bool _focusInside(Type type) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = context.widget.runtimeType == type;
  context.visitAncestorElements((element) {
    found = found || element.widget.runtimeType == type;
    return !found;
  });
  return found;
}

void main() {
  testWidgets('Busca por los tres campos y distingue cero coincidencias', (
    tester,
  ) async {
    await _open(tester, _Patients([_ana, _luis]));
    expect(find.text('2 pacientes'), findsOneWidget);
    for (final query in ['ANA', 'EXP-123', 'ana@example.test']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.text('1 de 2 pacientes'), findsOneWidget);
      expect(find.byType(PatientCard), findsOneWidget);
    }
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text ??
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
      'ana@example.test',
    );
    expect(find.text('1 de 2 pacientes'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sin coincidencias');
    await tester.pumpAndSettle();
    expect(find.text('0 de 2 pacientes'), findsOneWidget);
    expect(
      find.text('No hay pacientes que coincidan con la búsqueda.'),
      findsOneWidget,
    );
    expect(
      find.text('Sin pacientes registrados en este directorio.'),
      findsNothing,
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.byType(PatientCard), findsNWidgets(2));
  });

  testWidgets('Directorio vacío permite actualizar por botón y gesto', (
    tester,
  ) async {
    final patients = _Patients([]);
    await _open(tester, patients);
    expect(find.text('0 pacientes'), findsOneWidget);
    expect(
      find.text('Sin pacientes registrados en este directorio.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(patients.refreshes, 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(patients.refreshes, 2);
    patients.fail = true;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Error al cargar pacientes:'), findsOneWidget);
    patients.fail = false;
    await tester.tap(find.text('Actualizar'));
    await tester.pumpAndSettle();
    expect(find.text('0 pacientes'), findsOneWidget);
  });

  testWidgets('Tab y Shift+Tab recorren búsqueda y acciones; Enter registra', (
    tester,
  ) async {
    final patients = _Patients([_ana]);
    await _open(tester, patients);
    await tester.tap(find.byType(TextField));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_focusInside(OutlinedButton), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(patients.refreshes, 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(_focusInside(TextField), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_focusInside(FilledButton), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Registro de paciente'), findsOneWidget);
  });

  testWidgets('Un clic en la tarjeta conserva la apertura del expediente', (
    tester,
  ) async {
    await _open(tester, _Patients([_ana]));
    await tester.tap(find.byType(PatientCard));
    await tester.pumpAndSettle();
    expect(find.text('Expediente abierto'), findsOneWidget);
  });

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    testWidgets(
      'Tarjeta abre el expediente con ${key.keyLabel} y tiene semántica',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(tester, _Patients([_ana]));
        await tester.tap(find.byType(TextField));
        for (var i = 0; i < 12 && !_focusInside(ListTile); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.pumpAndSettle();
        expect(_focusInside(ListTile), isTrue);
        final node = tester.getSemantics(find.byType(ListTile));
        expect(node.hintOverrides?.onTapHint, 'Abrir expediente');
        expect(node.getSemanticsData().label, contains('Ana López'));
        semantics.dispose();
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Expediente abierto'), findsOneWidget);
      },
    );
  }

  for (final size in [
    const Size(1440, 900),
    const Size(700, 800),
    const Size(360, 800),
    const Size(320, 640),
  ]) {
    testWidgets('Distribución sin desbordamientos $size, texto 200%', (
      tester,
    ) async {
      await _open(tester, _Patients([_ana, _luis]), size: size, scale: 2);
      expect(tester.takeException(), isNull);
      if (size.width >= 1024) {
        final headerRect = tester.getRect(find.byType(ApplicationHeader));
        for (final label in ['Hospital', 'Clínica']) {
          expect(
            headerRect.contains(tester.getRect(find.text(label)).bottomRight),
            isTrue,
          );
        }
      } else {
        final appBarRect = tester.getRect(find.byType(AppBar));
        expect(
          appBarRect.contains(
            tester.getRect(find.text('Hospital · Clínica')).bottomRight,
          ),
          isTrue,
        );
      }
      final scroll = tester.getSize(find.byType(CustomScrollView));
      expect(scroll.width, lessThanOrEqualTo(AppTheme.contentMaxWidth));
      await tester.scrollUntilVisible(
        find.text('Luis Pérez'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Nuevo Paciente'),
        -200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nuevo Paciente'));
      await tester.pumpAndSettle();
      expect(find.text('Registro de paciente'), findsOneWidget);
    });
  }
}
