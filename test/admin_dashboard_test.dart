/// FILE: admin_dashboard_test.dart
/// PURPOSE: Resumen real, estados y adaptación visual del panel administrativo.
/// STATUS: READY
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/screens/organization/organization_screen.dart';
import 'package:stockmind/screens/organization/organization_overview.dart';
import 'package:stockmind/widgets/warehouse_bento.dart';

void main() {
  for (final size in const [
    Size(1440, 900),
    Size(1280, 800),
    Size(768, 1024),
    Size(390, 844),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('Organization $size dark=$dark', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              developmentRoleProvider.overrideWith((ref) => UserRole.ADMIN),
            ],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
              home: const OrganizationScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(OrganizationOverview), findsOneWidget);
        expect(
          tester
              .widgetList<WarehouseMetricCard>(find.byType(WarehouseMetricCard))
              .every((card) => card.value == null),
          isTrue,
        );
        await tester.ensureVisible(find.text('Atender como médico'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<ListTile>(
                find.widgetWithText(ListTile, 'Atender como médico'),
              )
              .onTap,
          isNull,
        );
      });
    }
  }

  Future<void> overview(
    WidgetTester tester, {
    List<Map<String, dynamic>> sites = const [],
    List<Map<String, dynamic>> members = const [],
    bool available = true,
    bool loading = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: OrganizationOverview(
              sites: sites,
              members: members,
              available: available,
              loading: loading,
            ),
          ),
        ),
      ),
    );
  }

  List<int?> values(WidgetTester tester) => tester
      .widgetList<WarehouseMetricCard>(find.byType(WarehouseMetricCard))
      .map((card) => card.value)
      .toList();

  testWidgets(
    'Counts loaded records and distinct visible people, without trends',
    (tester) async {
      await overview(
        tester,
        sites: [
          {'tipo_sede': 'clinica'},
          {'tipo_sede': 'bodega'},
          {'tipo_sede': 'clinica'},
        ],
        members: [
          {'usuario_id': 'one'},
          {'usuario_id': 'one'},
          {'usuario_id': 'two'},
        ],
      );
      expect(values(tester), [2, 2, 1]);
      expect(find.textContaining('lista parcial'), findsOneWidget);
    },
  );

  testWidgets('Empty, unavailable, loading and missing classification differ', (
    tester,
  ) async {
    await overview(tester);
    expect(values(tester), [0, 0, 0]);
    await overview(tester, available: false);
    expect(values(tester), [null, null, null]);
    await overview(tester, available: false, loading: true);
    expect(find.byType(CircularProgressIndicator), findsNWidgets(3));
    await overview(tester, sites: [{}]);
    expect(values(tester), [null, 0, null]);
    expect(find.textContaining('tipo no disponible'), findsOneWidget);
  });
}
