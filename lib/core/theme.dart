import 'package:flutter/material.dart';

/// Paleta del diseño Hatch: papel crema, tinta negra y cuatro pasteles.
/// Solo el menta se usa como relleno de botones; celeste, rosa y durazno son
/// decorativos (puntos de confeti, acentos de ilustración).
abstract final class AppColors {
  static const cream = Color(0xFFF5F4F0);
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF000000);
  static const charcoal = Color(0xFF222222);
  static const fog = Color(0xFFDDDFE2);
  static const mint = Color(0xFF99FFCC);
  static const plum = Color(0xFF160042);
  static const sky = Color(0xFF7BBBFF);
  static const bubblegum = Color(0xFFFF99CC);
  static const peach = Color(0xFFFFCC99);
}

/// Familias tipográficas (se incluyen como archivos en assets/fonts, así que
/// la app no necesita internet para mostrarlas).
/// DM Serif Display sustituye a Recoleta e Inter a Lota Grotes Que Alt, que
/// son las fuentes del diseño original pero tienen licencia comercial.
abstract final class AppFonts {
  static const serif = 'DMSerifDisplay';
  static const sans = 'Inter';
}

abstract final class AppText {
  /// Titulares. El diseño pide la serif solo desde 24 px: por debajo, Inter.
  static TextStyle serif(double size, {double height = 1.15}) {
    assert(size >= 24, 'La serif del diseño no se usa por debajo de 24 px.');
    return TextStyle(
      fontFamily: AppFonts.serif,
      fontSize: size,
      height: height,
      letterSpacing: size * -0.028,
      color: AppColors.ink,
    );
  }

  static const _sans = TextStyle(fontFamily: AppFonts.sans, color: AppColors.ink);

  static TextStyle get body =>
      _sans.copyWith(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400);
  static TextStyle get caption =>
      _sans.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w400);
  static TextStyle get label =>
      _sans.copyWith(fontSize: 16, fontWeight: FontWeight.w700);
  static TextStyle get labelSmall =>
      _sans.copyWith(fontSize: 14, fontWeight: FontWeight.w700);
}

abstract final class AppTheme {
  static const _radius12 = BorderRadius.all(Radius.circular(12));
  static const _radius16 = BorderRadius.all(Radius.circular(16));
  static const _line = BorderSide(color: AppColors.ink);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.mint,
      onPrimary: AppColors.ink,
      secondary: AppColors.sky,
      onSecondary: AppColors.ink,
      tertiary: AppColors.bubblegum,
      onTertiary: AppColors.ink,
      error: Color(0xFFB3261E),
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.ink,
      outline: AppColors.ink,
      outlineVariant: AppColors.fog,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(brightness: Brightness.light).textTheme;
    final textTheme = base
        .apply(
          fontFamily: AppFonts.sans,
          bodyColor: AppColors.ink,
          displayColor: AppColors.ink,
        )
        .copyWith(
          headlineLarge: AppText.serif(48, height: 1.1),
          headlineMedium: AppText.serif(32, height: 1.2),
          headlineSmall: AppText.serif(24, height: 1.3),
          titleLarge: AppText.serif(24, height: 1.3),
          titleMedium: AppText.label,
          titleSmall: AppText.labelSmall,
          bodyLarge: AppText.body.copyWith(fontSize: 18),
          bodyMedium: AppText.body,
          bodySmall: AppText.caption,
          labelLarge: AppText.label,
          labelMedium: AppText.labelSmall,
        );

    const buttonShape = RoundedRectangleBorder(borderRadius: _radius12);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    const buttonMinSize = Size(0, 48);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      fontFamily: AppFonts.sans,
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: AppText.serif(24, height: 1.3),
      ),

      // Botón principal: relleno menta, texto y borde negros, radio 12.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.mint,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.fog,
          disabledForegroundColor: const Color(0x66000000),
          elevation: 0,
          padding: buttonPadding,
          minimumSize: buttonMinSize,
          shape: buttonShape,
          side: _line,
          textStyle: AppText.label,
        ),
      ),
      // Botón secundario: contorno negro, sin relleno. Va a la derecha del menta.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          disabledForegroundColor: const Color(0x66000000),
          padding: buttonPadding,
          minimumSize: buttonMinSize,
          shape: buttonShape,
          side: _line,
          textStyle: AppText.label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          disabledForegroundColor: const Color(0x66000000),
          shape: buttonShape,
          textStyle: AppText.labelSmall,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.ink,
          disabledForegroundColor: const Color(0x66000000),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.mint,
        foregroundColor: AppColors.ink,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        disabledElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: _radius12,
          side: _line,
        ),
        extendedTextStyle: AppText.label,
      ),

      // Tarjetas: blancas, borde negro de 1 px, radio 16 y nunca sombra.
      cardTheme: const CardThemeData(
        color: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: _radius16, side: _line),
      ),

      // Chips (filtros): píldora con borde negro; seleccionado, relleno menta.
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.white,
        selectedColor: AppColors.mint,
        disabledColor: AppColors.fog,
        surfaceTintColor: Colors.transparent,
        side: _line,
        shape: const StadiumBorder(),
        labelStyle: AppText.labelSmall,
        elevation: 0,
        pressElevation: 0,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.mint
                : AppColors.white,
          ),
          foregroundColor: const WidgetStatePropertyAll(AppColors.ink),
          side: const WidgetStatePropertyAll(_line),
          shape: const WidgetStatePropertyAll(buttonShape),
          elevation: const WidgetStatePropertyAll(0),
          textStyle: WidgetStatePropertyAll(AppText.labelSmall),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: const OutlineInputBorder(borderRadius: _radius12, borderSide: _line),
        enabledBorder:
            const OutlineInputBorder(borderRadius: _radius12, borderSide: _line),
        focusedBorder: const OutlineInputBorder(
          borderRadius: _radius12,
          borderSide: BorderSide(color: AppColors.ink, width: 2),
        ),
        disabledBorder: const OutlineInputBorder(
          borderRadius: _radius12,
          borderSide: BorderSide(color: AppColors.fog),
        ),
        labelStyle: AppText.body.copyWith(color: AppColors.charcoal),
        floatingLabelStyle: AppText.labelSmall,
        helperStyle: AppText.caption.copyWith(color: AppColors.charcoal),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: _radius16, side: _line),
        titleTextStyle: AppText.serif(24, height: 1.3),
        contentTextStyle: AppText.body,
      ),

      // Aviso emergente en Plum Ink (el diseño lo reserva para superficies
      // oscuras) con el botón de acción en menta.
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.plum,
        contentTextStyle: AppText.body.copyWith(color: AppColors.white),
        actionTextColor: AppColors.mint,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: _radius12),
      ),

      // Barra inferior: crema, indicador menta con borde negro. El borde
      // superior lo pone quien la usa.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: AppColors.mint,
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: _radius12,
          side: _line,
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(AppText.labelSmall),
        iconTheme: const WidgetStatePropertyAll(
          IconThemeData(color: AppColors.ink),
        ),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: _radius12, side: _line),
        textStyle: AppText.body,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.ink,
        linearTrackColor: AppColors.fog,
        circularTrackColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.fog, space: 1),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.ink,
        selectionColor: Color(0x8099FFCC),
        selectionHandleColor: AppColors.ink,
      ),
    );
  }
}