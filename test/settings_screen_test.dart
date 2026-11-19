import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/config/theme_preference.dart';
import 'package:stockmind/models/enums.dart';
import 'package:stockmind/navigation/app_router.dart';
import 'package:stockmind/providers/development_provider.dart';
import 'package:stockmind/screens/settings/settings_screen.dart';
import 'package:stockmind/widgets/custom_app_bar.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await themePreference.load();
  });

  for (final width in [320.0, 390.0, 768.0, 1280.0, 1440.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Settings at $width, dark=$dark, scale=$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const SettingsScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byType(Card).first).width,
            lessThanOrEqualTo(AppTheme.contentMaxWidth),
          );
          for (final label in ['Claro', 'Oscuro', 'Sistema']) {
            await tester.ensureVisible(find.text(label));
            expect(find.text(label), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
          expect(themePreference.mode, ThemeMode.system);
        });
      }
    }
  }

  testWidgets(
    'Existing app bar opens settings, themes persist, back keeps route',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            developmentRoleProvider.overrideWith((ref) => UserRole.CLINIC),
          ],
          child: ListenableBuilder(
            listenable: themePreference,
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme(),
              darkTheme: AppTheme.darkTheme(),
              themeMode: themePreference.mode,
              routes: AppRouter.routes,
              home: const Scaffold(
                appBar: CustomAppBar(title: 'Inicio'),
                body: Text('Contenido existente'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Configuración'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.ensureVisible(find.text('Oscuro'));
      await tester.pumpAndSettle();
      for (final entry in {
        'Oscuro': ThemeMode.dark,
        'Claro': ThemeMode.light,
        'Sistema': ThemeMode.system,
      }.entries) {
        await tester.runAsync(() async {
          await tester.tap(find.text(entry.key));
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();
        expect(themePreference.mode, entry.value);
        expect(
          Theme.of(tester.element(find.byType(Card).first)).brightness,
          entry.value == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        final restored = ThemePreference();
        await restored.load();
        expect(restored.mode, entry.value);
        restored.dispose();
      }
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(Card).first)).brightness,
        Brightness.dark,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Contenido existente'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.dark,
      );
    },
  );
}
