import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Borde de los campos: mismo trazo redondeado al enfocar o con error, pero la
/// etiqueta flota dentro de la caja (en reposo los campos no tienen contorno).
class BordeCampo extends OutlineInputBorder {
  const BordeCampo({super.borderSide, super.borderRadius, super.gapPadding});

  @override
  bool get isOutline => false;

  // La etiqueta está dentro de la caja: el trazo se dibuja completo, sin hueco.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);

  @override
  BordeCampo copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => BordeCampo(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
    gapPadding: gapPadding ?? this.gapPadding,
  );
}

/// Tema visual azul para FAVORES USC.
class AppTheme {
  static const Color primaryColor = Color(0xFF111B43);
  static const Color primaryDark = Color(0xFF0D1534);
  static const Color primaryLight = Color(0xFF28365F);
  static const Color accentColor = Color(0xFFFFD981);
  static const Color doradoClaro = Color(0xFFF7E8C4);
  static const Color doradoSuave = Color(0xFFE9CB8B);
  static const Color surfaceColor = Color(0xFFF5F7FA);
  static const Color cardColor = Colors.white;
  static const Color textPrimary = Color(0xFF1E1E1E);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color errorColor = Color(0xFFDC3545);
  static const Color successColor = Color(0xFF28A745);
  static const Color warningColor = Color(0xFFFFC107);

  /// Sombra suave que separa tarjetas sin usar contornos.
  static const sombraSuave = [
    BoxShadow(color: Color(0x0F111B43), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// Sombra de las barras de acciones pegadas abajo.
  static const sombraSuperior = [
    BoxShadow(color: Color(0x0F111B43), blurRadius: 12, offset: Offset(0, -3)),
  ];

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        primary: primaryColor,
        secondary: accentColor,
        surface: surfaceColor,
        error: errorColor,
      ),
      scaffoldBackgroundColor: surfaceColor,
      textTheme: GoogleFonts.interTextTheme().apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide.none,
          backgroundColor: primaryColor.withValues(alpha: 0.07),
        ),
      ),
      chipTheme: const ChipThemeData(
        side: BorderSide.none,
        backgroundColor: Colors.white,
        selectedColor: doradoClaro,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: BordeCampo(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: BordeCampo(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: BordeCampo(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: BordeCampo(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: errorColor),
        ),
        focusedErrorBorder: BordeCampo(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: errorColor, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
    );
  }
}
