import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local presentation preference; independent of accounts and clinical data.
class ThemePreference extends ChangeNotifier {
  ThemeMode mode = ThemeMode.system;
  SharedPreferences? _storage;
  Future<void> _writes = Future.value();
  static const storageKey = 'stockmind.presentation.theme';

  Future<void> load() async {
    try {
      _storage = await SharedPreferences.getInstance();
      final saved = _storage!.getString(storageKey);
      mode =
          ThemeMode.values.where((value) => value.name == saved).firstOrNull ??
          ThemeMode.system;
    } catch (_) {
      mode = ThemeMode.system;
    }
  }

  Future<bool> select(ThemeMode value) async {
    _writes = _writes.catchError((Object _) {}).then((_) async {
      _storage ??= await SharedPreferences.getInstance();
      if (!await _storage!.setString(storageKey, value.name)) {
        throw StateError('No se pudo guardar el tema');
      }
      mode = value;
      notifyListeners();
    });
    try {
      await _writes;
      return true;
    } catch (_) {
      return false;
    }
  }
}

final themePreference = ThemePreference();

Future<void> _selectTheme(BuildContext context, ThemeMode mode) async {
  final saved = await themePreference.select(mode);
  if (!saved && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('No se pudo guardar la apariencia. Intenta nuevamente.'),
      ),
    );
  }
}

/// Compact access to the same preference used by the Appearance section.
class ThemeModeMenu extends StatelessWidget {
  const ThemeModeMenu({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: themePreference,
    builder: (context, _) => PopupMenuButton<ThemeMode>(
      tooltip: 'Tema de apariencia',
      icon: Icon(switch (themePreference.mode) {
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
        ThemeMode.system => Icons.brightness_auto_outlined,
      }),
      onSelected: (mode) => _selectTheme(context, mode),
      itemBuilder: (context) => [
        for (final entry in const {
          ThemeMode.light: 'Claro',
          ThemeMode.dark: 'Oscuro',
          ThemeMode.system: 'Sistema',
        }.entries)
          CheckedPopupMenuItem(
            value: entry.key,
            checked: themePreference.mode == entry.key,
            child: Text(entry.value),
          ),
      ],
    ),
  );
}

class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: themePreference,
    builder: (context, _) => Semantics(
      label: 'Tema de apariencia',
      container: true,
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          children: [
            for (final entry in const {
              ThemeMode.light: 'Claro',
              ThemeMode.dark: 'Oscuro',
              ThemeMode.system: 'Sistema',
            }.entries)
              SizedBox(
                width:
                    constraints.maxWidth <
                        280 * MediaQuery.textScalerOf(context).scale(14) / 14
                    ? constraints.maxWidth
                    : constraints.maxWidth / 3,
                child: TextButton(
                  onPressed: () => _selectTheme(context, entry.key),
                  style: TextButton.styleFrom(
                    foregroundColor: themePreference.mode == entry.key
                        ? Theme.of(context).colorScheme.onPrimaryContainer
                        : null,
                    backgroundColor: themePreference.mode == entry.key
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                  ),
                  child: Semantics(
                    selected: themePreference.mode == entry.key,
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        fontWeight: themePreference.mode == entry.key
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
