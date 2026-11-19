import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// Use the existing Supabase transport dependency to reject remote calls in this test.
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stockmind/main.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/models/especialidad_tipo.dart';
import 'package:stockmind/models/inventory_item_model.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/providers/app_providers.dart';
import 'package:stockmind/providers/auth_provider.dart';
import 'package:stockmind/screens/warehouse/register_product_screen.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/providers/inventory_flow_provider.dart';
import 'package:stockmind/screens/organization/organization_screen.dart';
import 'package:stockmind/screens/auth/login_screen.dart';
import 'package:stockmind/screens/clinic/clinic_home_screen.dart';
import 'package:stockmind/screens/warehouse/inventory_flow_screen.dart';
import 'package:stockmind/screens/warehouse/inventory_qr_screen.dart';
import 'package:stockmind/screens/warehouse/warehouse_home_screen.dart';

import 'support/auth_storage.dart';

import 'package:stockmind/repositories/simple_warehouse_repository.dart';
import 'package:stockmind/repositories/organization_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final requests = <String>[];
  setUp(() async {
    requests.clear();
    await Supabase.initialize(
      url: 'https://stockmind-test.local',
      publishableKey: 'public-test-only',
      httpClient: MockClient((request) async {
        requests.add(request.url.path);
        throw StateError('Development access must not call Supabase');
      }),
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: MemoryAuthStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });
  tearDown(() async {
    await Supabase.instance.dispose();
  });

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty)
      await tester.scrollUntilVisible(
        finder,
        250,
        scrollable: find.byType(Scrollable).last,
      );
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Accesos reales del router: ADMIN → warehouse → proceso; CLINIC y especialidades',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      for (final role in ['ADMIN', 'WAREHOUSE', 'CLINIC'])
        expect(find.text('Entrar como $role'), findsOneWidget);
      await tapVisible(tester, find.text('Entrar como ADMIN'));
      expect(find.byType(OrganizationScreen), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('shell-nav-warehouse')),
      );
      expect(find.byType(WarehouseHomeScreen), findsOneWidget);
      await tapVisible(tester, find.text('Recibir productos'));
      expect(find.byType(InventoryFlowScreen), findsOneWidget);
      await tapVisible(tester, find.text('Recibir productos'));
      expect(find.text('Recepción en borrador'), findsOneWidget);
      await tapVisible(tester, find.text('Volver'));
      for (final tab in [
        'Existencias',
        'Traslados',
        'Historial',
        'Reposición',
      ]) {
        await tapVisible(tester, find.text(tab));
        expect(tester.takeException(), isNull);
      }
      await tapVisible(tester, find.text('Cambiar perfil'));
      await tapVisible(tester, find.text('Entrar como WAREHOUSE'));
      expect(find.byType(WarehouseHomeScreen), findsOneWidget);
      await tapVisible(tester, find.text('Registrar producto'));
      expect(find.byType(RegisterProductScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(RegisterProductScreen))).pop();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Etiquetas QR'));
      expect(find.byType(InventoryQrScreen), findsOneWidget);
      expect(
        find.text('No se pudo cargar la configuración QR. Reintentar'),
        findsNothing,
      );
      await tapVisible(tester, find.text('Cambiar perfil'));
      await tapVisible(tester, find.text('Entrar como CLINIC'));
      expect(find.byType(ClinicHomeScreen), findsOneWidget);
      await tapVisible(tester, find.text('Cambiar perfil'));
      await tapVisible(tester, find.text('Módulo Clínico Ginecología'));
      expect(
        tester
            .widget<ClinicHomeScreen>(find.byType(ClinicHomeScreen))
            .scopeInicial,
        ClinicScope.ginecologia,
      );
      await tapVisible(tester, find.text('Cambiar perfil'));
      await tapVisible(tester, find.text('Módulo Clínico Emergencia'));
      expect(
        tester
            .widget<ClinicHomeScreen>(find.byType(ClinicHomeScreen))
            .scopeInicial,
        ClinicScope.emergencia,
      );
      expect(Supabase.instance.client.auth.currentSession, isNull);
      expect(requests, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Formulario largo accesible con barra del sistema y teclado en móvil pequeño',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Entrar como WAREHOUSE'));
      await tapVisible(tester, find.text('Registrar producto'));
      final save = find.widgetWithText(FilledButton, 'Guardar producto');
      await tester.scrollUntilVisible(
        save,
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(tester.element(save));
      await tester.pumpAndSettle();
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(606));
      expect(save.hitTestable(), findsOneWidget);

      await tapVisible(
        tester,
        find.text('Opciones de almacenamiento y reposición'),
      );
      final lastField = find.widgetWithText(
        TextField,
        'Criticidad clínica (1 a 5)',
      );
      await tester.ensureVisible(lastField);
      await tester.tap(lastField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      tester.view.padding = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.ensureVisible(lastField);
      await tester.pumpAndSettle();
      expect(tester.getRect(lastField).bottom, lessThanOrEqualTo(380));
      await tester.enterText(lastField, '3');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(380));
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(requests, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Registro y diálogo de recepción permiten acceder a controles con teclado',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Crear una cuenta'));
      final password = find.byType(TextField).last;
      await tester.ensureVisible(password);
      await tester.tap(password);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      tester.view.padding = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.ensureVisible(password);
      await tester.pumpAndSettle();
      expect(tester.getRect(password).bottom, lessThanOrEqualTo(400));
      final register = find.widgetWithText(ElevatedButton, 'Registrarme');
      await tester.ensureVisible(register);
      await tester.pumpAndSettle();
      expect(tester.getRect(register).bottom, lessThanOrEqualTo(400));
      expect(register.hitTestable(), findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.viewInsets = const FakeViewPadding();
      tester.view.padding = const FakeViewPadding(bottom: 34);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Entrar como WAREHOUSE'));
      await tapVisible(tester, find.text('Recibir productos'));
      await tapVisible(tester, find.text('Recibir productos'));
      final reason = find.widgetWithText(
        TextField,
        'Motivo de ingreso (obligatorio sin pedido)',
      );
      await tester.ensureVisible(reason);
      await tester.tap(reason);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      tester.view.padding = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.ensureVisible(reason);
      await tester.pumpAndSettle();
      expect(tester.getRect(reason).bottom, lessThanOrEqualTo(400));
      final save = find.widgetWithText(FilledButton, 'Guardar borrador');
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(400));
      expect(save.hitTestable(), findsOneWidget);
      await tapVisible(tester, find.text('Volver'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(requests, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Sin elegir un perfil temporal las rutas siguen exigiendo sesión',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: StockMindApp()));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(LoginScreen)))
          .pushNamed(RouteNames.WAREHOUSE_HOME);
      await tester.pumpAndSettle();
      expect(find.byType(WarehouseHomeScreen), findsNothing);
      expect(Supabase.instance.client.auth.currentSession, isNull);
      expect(requests, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('El acceso visual no puede escribir ni usar datos remotos', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(developmentRoleProvider.notifier).state = UserRole.WAREHOUSE;
    final service = container.read(supabaseServiceProvider);
    expect(await service.getInventoryItems(), isEmpty);
    expect(
      () =>
          service.insertInventoryItem(InventoryItem(id: 'pending', sku: 'DEV')),
      throwsStateError,
    );
    await expectLater(
      container
          .read(inventoryFlowRepositoryProvider)
          .execute('dev', 'salida', {}),
      throwsStateError,
    );
    expect(requests, isEmpty);
  });
  test(
    'Un comando del almacén sencillo bloquea cambiar a DEV y conserva su ID',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      const request = (
        command: (
          id: 'simple-pending',
          action: 'salida',
          data: <String, dynamic>{},
        ),
        context: OrganizationContext(
          empresaId: 'e',
          sucursalId: 's',
          tipo: 'otro',
          rol: 'inventario',
          administrador: false,
        ),
        user: 'u',
      );
      container.read(pendingSimpleWarehouseProvider.notifier).state = request;
      await expectLater(
        container.read(authProvider.notifier).loginAsDev(UserRole.WAREHOUSE),
        throwsStateError,
      );
      expect(container.read(pendingSimpleWarehouseProvider), request);
      expect(container.read(developmentRoleProvider), isNull);
      expect(requests, isEmpty);
    },
  );

  test('Cambiar a desarrollo conserva comandos reales pendientes; salir descarta solo los de desarrollo', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const command = (
      id: 'pending-real',
      action: 'salida',
      data: <String, dynamic>{},
    );
    container.read(pendingInventoryCommandProvider.notifier).state = command;
    await expectLater(
      container.read(authProvider.notifier).loginAsDev(UserRole.WAREHOUSE),
      throwsStateError,
    );
    expect(container.read(pendingInventoryCommandProvider), command);
    expect(container.read(developmentRoleProvider), isNull);
    container.read(pendingInventoryCommandProvider.notifier).state = null;
    await container.read(authProvider.notifier).loginAsDev(UserRole.WAREHOUSE);
    container.read(pendingInventoryCommandProvider.notifier).state = (
      id: 'pending-dev',
      action: 'salida',
      data: <String, dynamic>{},
    );
    await container.read(authProvider.notifier).logout();
    expect(container.read(pendingInventoryCommandProvider), isNull);
    expect(container.read(developmentRoleProvider), isNull);
    expect(requests, isEmpty);
  });
}
