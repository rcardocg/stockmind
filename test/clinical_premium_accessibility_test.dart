import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stockmind/config/theme.dart';
import 'package:stockmind/config/theme_preference.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance(), second = b.computeLuminance();
  return first > second
      ? (first + 0.05) / (second + 0.05)
      : (second + 0.05) / (first + 0.05);
}

void main() {
  for (final dark in [false, true]) {
    testWidgets('Text, status and focus contrast: dark=$dark', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
          home: Builder(
            builder: (context) {
              final colors = AppTheme.colors(context);
              final scheme = Theme.of(context).colorScheme;
              final pairs = {
                'body': (colors.textPrimary, colors.surface),
                'supporting': (colors.textSecondary, colors.surface),
                'success': (colors.success, colors.successSoft),
                'warning': (colors.warning, colors.warningSoft),
                'primary tag': (colors.primary, colors.primarySoft),
                'error': (colors.error, colors.errorSoft),
                'primary button': (scheme.onPrimary, scheme.primary),
                'danger button': (scheme.onError, scheme.error),
                'selected theme': (
                  scheme.onPrimaryContainer,
                  scheme.primaryContainer,
                ),
              };
              for (final entry in pairs.entries) {
                expect(
                  _contrast(entry.value.$1, entry.value.$2),
                  greaterThanOrEqualTo(4.5),
                  reason: entry.key,
                );
              }
              expect(
                _contrast(scheme.primary, scheme.surfaceContainerLowest),
                greaterThanOrEqualTo(3),
              );
              expect(
                _contrast(scheme.outline, scheme.surfaceContainerLowest),
                greaterThanOrEqualTo(3),
              );
              return const Scaffold(body: TextField());
            },
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(find.byType(TextField)));
      expect(
        (theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder)
            .borderSide
            .width,
        greaterThanOrEqualTo(2),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Appearance supports Tab, Shift+Tab and Enter', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await themePreference.load();
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        home: const Scaffold(body: ThemeModeSelector()),
      ),
    );
    TextButton button(String label) => tester.widget<TextButton>(
      find.ancestor(of: find.text(label), matching: find.byType(TextButton)),
    );
    bool focused(String label) =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextButton>() ==
        button(label);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focused('Claro'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focused('Oscuro'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(themePreference.mode, ThemeMode.dark);
    expect(
      tester.getSemantics(find.text('Oscuro')).getSemanticsData().label,
      contains('Oscuro'),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(focused('Claro'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(themePreference.mode, ThemeMode.light);
    semantics.dispose();
  });
}
