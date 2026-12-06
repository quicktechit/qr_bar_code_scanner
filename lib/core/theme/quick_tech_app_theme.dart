import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand colours taken from the HTML prototype (emerald -> indigo gradient).
class AppColors {
  AppColors._();

  static const emerald = Color(0xFF10B981);
  static const teal = Color(0xFF14B8A6);
  static const indigo = Color(0xFF4F46E5);
  static const violet = Color(0xFF6366F1);
  static const amber = Color(0xFFF59E0B);
  static const rose = Color(0xFFE11D48);

  static const darkBg = Color(0xFF0B1120);
  static const darkSurface = Color(0xFF1E293B);
  static const lightBg = Color(0xFFF8FAFC);

  static const brandGradient = LinearGradient(
    colors: [emerald, indigo],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const scanGradient = LinearGradient(
    colors: [emerald, teal, indigo],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final base = ThemeData(brightness: b, useMaterial3: true);
    final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
      // Crisp Bangla rendering, same as the prototype.
      fontFamilyFallback: [GoogleFonts.notoSansBengali().fontFamily!],
      bodyColor: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
      displayColor: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
    );

    return base.copyWith(
      scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.emerald,
        brightness: b,
        primary: AppColors.emerald,
        secondary: AppColors.indigo,
      ),
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Convenience getters so widgets stay readable (mirrors Tailwind dark: classes).
extension ThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardColor => isDark ? const Color(0xFF1E293B).withValues(alpha:0.75) : Colors.white;
  Color get chipColor => isDark ? const Color(0xFF0F172A).withValues(alpha:0.6) : const Color(0xFFF1F5F9);
  Color get borderColor => isDark ? const Color(0xFF334155).withValues(alpha:0.6) : const Color(0xFFE2E8F0);
  Color get muted => isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get sheetColor => isDark ? const Color(0xFF111827) : Colors.white;
}
