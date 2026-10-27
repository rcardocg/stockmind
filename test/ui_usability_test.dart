/// ═════════════════════════════════════════════
/// FILE: ui_usability_test.dart
/// PURPOSE: Verificar navegación administrativa y encabezados sin servicios externos
/// STATUS: READY
/// NEXT PHASE: Validar flujos completos con autenticación aislada
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/navigation/route_names.dart';
import 'package:stockmind/screens/organization/organization_screen.dart';
import 'package:stockmind/widgets/custom_app_bar.dart';
import 'package:stockmind/providers/development_provider.dart';

void main() {
  testWidgets('El panel administrativo permite abrir almacén en móvil', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          developmentRoleProvider.overrideWith((ref) => UserRole.ADMIN),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const OrganizationScreen(),
          routes: {
            RouteNames.WAREHOUSE_HOME: (_) =>
                const Scaffold(body: Text('Destino almacén')),
          },
        ),
      ),
    );
    expect(find.textContaining('Placeholder'), findsNothing);
    await tester.scrollUntilVisible(find.text('Abrir almacén'), 200);
    await tester.tap(find.text('Abrir almacén'));
    await tester.pumpAndSettle();
    expect(find.text('Destino almacén'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El encabezado admite títulos largos y texto ampliado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: const Scaffold(
              appBar: CustomAppBar(
                title: 'Módulo Clínico Ginecología',
                role: UserRole.CLINIC,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Atención clínica'), findsOneWidget);
    expect(find.byTooltip('Cerrar Sesión'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
