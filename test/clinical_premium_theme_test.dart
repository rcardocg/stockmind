import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/config/theme_preference.dart';

void main() {
  test(
    'Preference survives a new controller and invalid values use system',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = ThemePreference();
      await first.load();
      expect(first.mode, ThemeMode.system);
      expect(await first.select(ThemeMode.dark), isTrue);
      final restored = ThemePreference();
      await restored.load();
      expect(restored.mode, ThemeMode.dark);
      await restored.select(ThemeMode.system);
      final system = ThemePreference();
      await system.load();
      expect(system.mode, ThemeMode.system);
      await (await SharedPreferences.getInstance()).setString(
        ThemePreference.storageKey,
        'obsolete',
      );
      await system.load();
      expect(system.mode, ThemeMode.system);
      first.dispose();
      restored.dispose();
      system.dispose();
    },
  );
  testWidgets(
    'System mode follows platform brightness without a saved override',
    (tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: ThemeMode.system,
          home: const Scaffold(body: Card(child: Text('Sistema'))),
        ),
      );
      expect(
        Theme.of(tester.element(find.byType(Card))).brightness,
        Brightness.light,
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(Card))).brightness,
        Brightness.dark,
      );
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'Material controls, focus and scaled text in ${dark ? 'dark' : 'light'}',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: Scaffold(
                  body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const ThemeModeSelector(),
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('StockMind Clinical Premium'),
                        ),
                      ),
                      const TextField(
                        decoration: InputDecoration(labelText: 'Paciente'),
                      ),
                      FilledButton(
                        onPressed: () {},
                        child: const Text('Continuar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          Theme.of(tester.element(find.byType(Card))).brightness,
          dark ? Brightness.dark : Brightness.light,
        );
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Oscuro'));
        await tester.pumpAndSettle();
        expect(themePreference.mode, ThemeMode.dark);
        expect(find.text('Sistema'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(find.text('Claro'), findsOneWidget);
      },
    );
  }
}
