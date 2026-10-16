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
  static const double contentMaxWidth = 1120;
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
  static ThemeData lightTheme() {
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
