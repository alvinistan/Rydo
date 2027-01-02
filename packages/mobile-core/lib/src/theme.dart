import 'package:material_ui/material_ui.dart';

/// The same colours as packages/design-system/src/styles.css.
abstract final class AppColors {
  static const navy = Color(0xFF12233F);
  static const blue = Color(0xFF2563EB);
  static const green = Color(0xFF16A36A);
  static const orange = Color(0xFFF59E0B);
  static const blueText = Color(0xFF1D4ED8);
  static const greenText = Color(0xFF0B6B45);
  static const orangeText = Color(0xFF92500A);
  static const danger = Color(0xFFB42318);

  /// The states of a seat in a shared car: ash grey, apple green and yellow.
  static const seatFree = Color(0xFFB2BEB5);
  static const seatBooked = Color(0xFF8DB600);
  static const seatPending = Color(0xFFFFD60A);

  static const canvas = Color(0xFFF5F7FB);
  static const line = Color(0xFFD8DFEA);
  static const muted = Color(0xFF51607A);
}

ThemeData marketplaceTheme() {
  const fonts = ['packages/mobile_core/Noto Sans Tamil', 'packages/mobile_core/Noto Sans Sinhala'];
  const button = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(64, 52)),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
  );
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
      primary: AppColors.blue,
      onSurface: AppColors.navy,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.canvas,
    fontFamily: 'packages/mobile_core/Inter',
    fontFamilyFallback: fonts,
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
    filledButtonTheme: const FilledButtonThemeData(style: button),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: button),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      errorMaxLines: 3,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: AppColors.line),
      ),
    ),
  );
}
