import 'package:material_ui/material_ui.dart';

/// LeDark palette: near-black surfaces, one blood-red accent.
abstract final class Palette {
  static const bg = Color(0xFF09080B);
  static const surface = Color(0xFF131116);
  static const raised = Color(0xFF1B1820);
  static const line = Color(0xFF2A2630);
  static const text = Color(0xFFF2EDF4);
  static const muted = Color(0xFF9C95A5);
  static const faint = Color(0xFF6A6372);
  static const blood = Color(0xFFE5383B);
  static const bloodDeep = Color(0xFF7A0C17);

  /// Colour for a maturity level 1-10: calm grey to blood red.
  static Color level(int v) {
    if (v <= 3) return const Color(0xFF6F8F7A);
    if (v <= 5) return const Color(0xFFD9A441);
    if (v <= 7) return const Color(0xFFE8703A);
    return blood;
  }
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: Palette.blood,
    onPrimary: Colors.white,
    secondary: Palette.blood,
    surface: Palette.bg,
    onSurface: Palette.text,
    surfaceContainerLowest: Palette.bg,
    surfaceContainerLow: Palette.surface,
    surfaceContainer: Palette.surface,
    surfaceContainerHigh: Palette.raised,
    surfaceContainerHighest: Palette.raised,
    onSurfaceVariant: Palette.muted,
    outline: Palette.line,
    outlineVariant: Palette.line,
    error: Color(0xFFFF6B6B),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: Brightness.dark,
  );
  final t = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: Palette.bg,
    splashFactory: InkSparkle.splashFactory,
    textTheme: t.copyWith(
      displaySmall: t.displaySmall?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: -1.2,
        height: 1.0,
      ),
      headlineMedium: t.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineSmall: t.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      titleLarge: t.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      labelSmall: t.labelSmall?.copyWith(
        letterSpacing: 1.4,
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.surface,
      indicatorColor: Palette.blood.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStatePropertyAll(
        t.labelSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? Palette.blood
              : Palette.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.blood,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Palette.raised,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 16,
          letterSpacing: 0.2,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.text,
        side: const BorderSide(color: Palette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Palette.surface,
      selectedColor: Palette.blood.withValues(alpha: 0.2),
      side: const BorderSide(color: Palette.line),
      labelStyle: const TextStyle(
        color: Palette.text,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      checkmarkColor: Palette.blood,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Palette.blood,
      inactiveTrackColor: Palette.line,
      thumbColor: Palette.text,
      overlayColor: Color(0x22E5383B),
      showValueIndicator: ShowValueIndicator.onDrag,
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? Palette.blood : Palette.raised,
      ),
      thumbColor: const WidgetStatePropertyAll(Palette.text),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dividerTheme: const DividerThemeData(
      color: Palette.line,
      space: 1,
      thickness: 1,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Palette.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.raised,
      contentTextStyle: TextStyle(color: Palette.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      hintStyle: const TextStyle(color: Palette.faint),
    ),
  );
}
