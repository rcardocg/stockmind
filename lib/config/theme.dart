/// ═════════════════════════════════════════════
/// FILE: theme.dart
/// PURPOSE: Archivo único y centralizado de temas, estilos, colores y componentes visuales de StockMind
/// STATUS: READY
/// NEXT PHASE: Añadir soporte para Dark Mode dinámico y temas personalizados por clínica en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

// ╔════════════════════════╗
// ║ CONFIG / THEME         ║
// ╚════════════════════════╝

/// Configuración única de estilos de la aplicación StockMind.
/// Toda la definición visual (colores, inputs, botones, tarjetas) se encuentra centralizada aquí.
/// Cambiar un color de marca desde este archivo actualiza toda la aplicación.
class AppTheme {
  AppTheme._();

  // Etiquetas QR: contraste y margen blanco para facilitar la lectura física.
  static const double qrDialogWidth = 360;
  static const double qrImageSize = 240;
  static const double qrCameraHeight = 280;
  static const EdgeInsets qrPadding = EdgeInsets.all(16);
  static const Color qrBackground = Colors.white;
  static const QrEyeStyle qrEyeStyle = QrEyeStyle(
    eyeShape: QrEyeShape.square,
    color: Colors.black,
  );
  static const QrDataModuleStyle qrModuleStyle = QrDataModuleStyle(
    dataModuleShape: QrDataModuleShape.square,
    color: Colors.black,
  );
  static const TextStyle qrErrorText = TextStyle(
    color: textPrimary,
    height: 1.5,
  );

  // Medidas compartidas para paneles y acciones de navegación.
  static const double contentMaxWidth = 1440;
  static const EdgeInsets pagePadding = EdgeInsets.all(16);
  static const EdgeInsets sectionPadding = EdgeInsets.all(16);
  static const TextStyle sectionTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );
  static const TextStyle supportingText = TextStyle(
    fontSize: 14,
    height: 1.5,
    color: textSecondary,
  );
  static const TextStyle roleLabel = TextStyle(
    fontSize: 12,
    color: textSecondary,
  );

  // ─────────────────────────────────────────
  // COLORES DE MARCA (BRAND)
  // ─────────────────────────────────────────
  /// Azul StockMind: color principal para acciones, botones, elementos seleccionados e interactivos.
  static const Color primary = Color(0xFF2563EB);

  /// Cian/Turquesa StockMind: acentos, estados activos secundarios, elementos tecnológicos y gradientes.
  static const Color secondary = Color(0xFF06CFE8);

  /// Morado StockMind: identidad / inteligencia asistida (IA). Acento, no dominante.
  static const Color brandPurple = Color(0xFF9B4DE8);

  // ─────────────────────────────────────────
  // ESTADOS (STATUS)
  // ─────────────────────────────────────────
  /// Estado satisfactorio / completado (verde suave).
  static const Color success = Color(0xFF22C55E);

  /// Advertencia / pendiente (ámbar).
  static const Color warning = Color(0xFFF59E0B);

  /// Error, riesgo o acción destructiva (rojo/coral).
  static const Color error = Color(0xFFF45B69);

  /// Estado pendiente (ámbar) en contextos de agenda.
  static const Color pending = Color(0xFFF59E0B);

  /// Información: azul/cian derivado de la paleta principal.
  static const Color info = Color(0xFF06CFE8);

  // ─────────────────────────────────────────
  // SUPERFICIES Y FONDOS
  // ─────────────────────────────────────────
  /// Fondo principal de la aplicación (blanco frío / gris muy claro).
  static const Color background = Color(0xFFF7F9FC);

  /// Superficie para tarjetas, modales y barras.
  static const Color surface = Colors.white;

  /// Elementos secundarios (gris muy claro azulado).
  static const Color surfaceSecondary = Color(0xFFF1F5F9);

  // ─────────────────────────────────────────
  // BORDES Y DIVISORES
  // ─────────────────────────────────────────
  /// Bordes sutiles de tarjetas y separadores (gris azulado claro).
  static const Color borderSubtle = Color(0xFFE2E8F0);

  /// Bordes de campos de texto en reposo.
  static const Color borderInput = Color(0xFFCBD5E1);

  // ─────────────────────────────────────────
  // TEXTO
  // ─────────────────────────────────────────
  /// Texto principal de alto contraste (azul/gris muy oscuro).
  static const Color textPrimary = Color(0xFF172033);

  /// Texto secundario / subtítulos (gris azulado).
  static const Color textSecondary = Color(0xFF64748B);

  /// Texto atenuado / placeholders.
  static const Color textMuted = Color(0xFF94A3B8);

  /// Etiquetas de formularios.
  static const Color textLabel = Color(0xFF334155);

  // ─────────────────────────────────────────
  // VERSIONES SUAVES / TINTAS PARA BACKGROUNDS DE ESTADO
  // ─────────────────────────────────────────
  /// Tinta clara del azul de marca (fondos de acento).
  static const Color primarySoft = Color(0xFFE8F0FE);

  /// Tinta clara del cian de marca.
  static const Color secondarySoft = Color(0xFFE4F9FD);

  /// Tinta clara del morado de marca.
  static const Color purpleSoft = Color(0xFFF2E9FC);

  /// Tinta clara del verde de éxito (fondos de estado).
  static const Color successSoft = Color(0xFFE6F8EE);

  /// Tinta clara del ámbar de advertencia (fondos de estado).
  static const Color warningSoft = Color(0xFFFDF1DC);

  /// Tinta clara del rojo/coral de error (fondos de estado).
  static const Color errorSoft = Color(0xFFFCE7EB);

  // ─────────────────────────────────────────
  // GRADIENTES
  // ─────────────────────────────────────────
  /// Gradiente característico StockMind: Azul → Cian.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Gradiente de identidad / IA: Azul → Morado.
  static const LinearGradient brandGradient = LinearGradient(
    colors: [primary, brandPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Fondo tenue para pantallas de autenticación (azul → cian muy claros).
  static const LinearGradient authBackgroundGradient = LinearGradient(
    colors: [Color(0xFFEAF1FE), Color(0xFFE6FAFD)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─────────────────────────────────────────
  // TEMA PRINCIPAL (LIGHT THEME)
  // ─────────────────────────────────────────
  /// Genera la configuración completa de ThemeData para la aplicación.
  // Clinical Premium: semantic roles for new/adapted surfaces. Legacy constants
  // remain stable until their consumers are migrated in the following phases.
  static const double spaceXS = 4,
      spaceSM = 8,
      spaceMD = 16,
      spaceLG = 24,
      spaceXL = 32;
  static const double radiusSM = 10, radiusMD = 16, radiusLG = 24;
  static const double formMaxWidth = 760;
  static const Duration motionDuration = Duration(milliseconds: 160);

  /// Semantic presentation roles; legacy constants remain available to screens
  /// awaiting their explicitly authorized migration.
  static ({
    Color primary,
    Color primarySoft,
    Color secondary,
    Color secondarySoft,
    Color brandPurple,
    Color info,
    Color success,
    Color successSoft,
    Color warning,
    Color warningSoft,
    Color pending,
    Color error,
    Color errorSoft,
    Color background,
    Color surface,
    Color surfaceSecondary,
    Color borderSubtle,
    Color textPrimary,
    Color textSecondary,
    Color textMuted,
    Color textLabel,
  })
  colors(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return (
      primary: scheme.primary,
      primarySoft: scheme.primaryContainer,
      secondary: dark ? const Color(0xFF67DDE9) : const Color(0xFF006874),
      secondarySoft: dark ? const Color(0xFF00363D) : const Color(0xFFD5F7FA),
      brandPurple: dark ? const Color(0xFFD2B5FF) : const Color(0xFF7139A8),
      info: dark ? const Color(0xFF67DDE9) : const Color(0xFF006874),
      success: dark ? const Color(0xFF83D9A1) : const Color(0xFF17643A),
      successSoft: dark ? const Color(0xFF123D2B) : const Color(0xFFE3F5E9),
      warning: dark ? const Color(0xFFF1CB82) : const Color(0xFF795000),
      warningSoft: dark ? const Color(0xFF403115) : const Color(0xFFFFF0CF),
      pending: dark ? const Color(0xFFF1CB82) : const Color(0xFF795000),
      error: scheme.error,
      errorSoft: scheme.errorContainer,
      background: Theme.of(context).scaffoldBackgroundColor,
      surface: scheme.surface,
      surfaceSecondary: scheme.surfaceContainerLow,
      borderSubtle: scheme.outlineVariant,
      textPrimary: scheme.onSurface,
      textSecondary: scheme.onSurfaceVariant,
      textMuted: scheme.onSurfaceVariant,
      textLabel: scheme.onSurface,
    );
  }

  /// Typography roles retain existing sizes while following the active theme.
  static ({
    TextStyle sectionTitle,
    TextStyle supportingText,
    TextStyle roleLabel,
    TextStyle qrErrorText,
  })
  styles(BuildContext context) => (
    sectionTitle: sectionTitle.copyWith(color: colors(context).textPrimary),
    supportingText: supportingText.copyWith(
      color: colors(context).textSecondary,
    ),
    roleLabel: roleLabel.copyWith(color: colors(context).textSecondary),
    qrErrorText: qrErrorText.copyWith(color: colors(context).error),
  );

  static LinearGradient authGradient(BuildContext context) {
    final c = colors(context);
    final dark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    if (dark) return LinearGradient(colors: [c.background, c.background]);
    return LinearGradient(
      colors: [c.background, c.primarySoft],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  /// Bento surfaces retain the same semantic palette in every theme.
  static BoxDecoration bentoDecoration(
    BuildContext context, {
    bool accent = false,
  }) {
    final palette = colors(context);
    final dark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    return BoxDecoration(
      color: palette.surface,
      gradient: accent && !dark
          ? LinearGradient(
              colors: [
                palette.primarySoft,
                palette.surface,
                palette.secondarySoft,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      borderRadius: BorderRadius.circular(radiusLG),
      border: Border.all(color: palette.borderSubtle),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.035),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  static TextStyle bentoMetricStyle(BuildContext context) =>
      Theme.of(context).textTheme.headlineLarge!
          .copyWith(fontWeight: FontWeight.w600, letterSpacing: -1);

  static ThemeData lightTheme() => _premium(Brightness.light);
  static ThemeData darkTheme() => _premium(Brightness.dark);

  static ThemeData _premium(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
          primary: dark ? const Color(0xFF93B4FF) : primary,
          surface: dark ? const Color(0xFF1C1C1E) : surface,
        ).copyWith(
          primaryContainer: dark ? null : primarySoft,
          surfaceContainerLowest: dark ? const Color(0xFF0F0F0F) : Colors.white,
          surfaceContainerLow: dark
              ? const Color(0xFF242424)
              : const Color(0xFFF1F5FB),
          surfaceContainer: dark
              ? const Color(0xFF2C2C2C)
              : const Color(0xFFEAF0F8),
          onSurface: dark ? const Color(0xFFEAEAEA) : textPrimary,
          onSurfaceVariant: dark ? const Color(0xFFAAAAAA) : textSecondary,
          outline: dark ? const Color(0xFF5C5C5E) : const Color(0xFF6F8098),
          outlineVariant: dark ? const Color(0xFF3A3A3C) : borderSubtle,
        );
    final base = dark
        ? ThemeData(useMaterial3: true, colorScheme: scheme)
        : _legacyLightTheme();
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusMD),
      side: BorderSide(color: scheme.outlineVariant),
    );
    final text = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF0F0F0F) : background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 1,
        shadowColor: scheme.shadow.withValues(alpha: dark ? 0.16 : 0.06),
        shape: shape,
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: spaceMD,
          vertical: 14,
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSM),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSM),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSM),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSM),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSM),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(48, 48),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: scheme.primary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(48, 48),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        shape: shape,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      ),
      popupMenuTheme: PopupMenuThemeData(color: scheme.surface, shape: shape),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: text.bodyLarge,
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(scheme.surface),
        ),
      ),
      datePickerTheme: DatePickerThemeData(backgroundColor: scheme.surface),
      timePickerTheme: TimePickerThemeData(backgroundColor: scheme.surface),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(spaceSM),
        ),
        textStyle: TextStyle(color: scheme.onInverseSurface),
      ),
    );
  }

  static ThemeData _legacyLightTheme() {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          primary: primary,
          secondary: secondary,
          surface: surface,
          error: error,
        ).copyWith(
          tertiary: brandPurple,
          onPrimary: Colors.white,
          onSecondary: const Color(0xFF08314A),
          onTertiary: Colors.white,
          onSurface: textPrimary,
          onError: Colors.white,
          errorContainer: errorSoft,
          onErrorContainer: error,
          outline: borderSubtle,
          outlineVariant: borderInput,
        );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: colorScheme,
      // Estilo de AppBar
      appBarTheme: const AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: surface,
        foregroundColor: textPrimary,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
      ),

      // Estilo de Tarjetas (Cards)
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderSubtle),
        ),
      ),

      // Estilo de Diálogos
      dialogTheme: const DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),

      // Estilo de Campos de Texto (Input Decoration)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        prefixIconColor: textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderInput),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: borderInput),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: error, width: 1.6),
        ),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: primary, fontSize: 14),
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
      ),

      // Estilo de Botones Principales (Elevated Button)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      // Estilo de Botones de Relleno (Filled Button)
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      // Estilo de Botones Secundarios (Outlined Button)
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: const BorderSide(color: primary),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      // Estilo de Botones de Texto (Text Button)
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),

      // Estilo de Botón Flotante (FAB)
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 1,
      ),

      // Estilo de Barra Inferior de Navegación
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),

      // Estilo de Pestañas (Tabs)
      tabBarTheme: const TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: textSecondary,
        indicatorColor: primary,
      ),

      // Divisores y separadores
      dividerTheme: const DividerThemeData(color: borderSubtle, thickness: 1),

      // Indicadores de progreso / carga
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: primary),

      // SnackBars
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textPrimary,
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
    );
  }
}
