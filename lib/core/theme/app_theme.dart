import 'package:flutter/material.dart';

/// Colours that Material's ColorScheme doesn't cover.
@immutable
class LearnoColors extends ThemeExtension<LearnoColors> {
  const LearnoColors({
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.muted,
    required this.cardBorder,
  });

  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color muted;
  final Color cardBorder;

  static const light = LearnoColors(
    success: Color(0xFF23855A),
    successSoft: Color(0xFFE3F4EA),
    warning: Color(0xFFB7791F),
    warningSoft: Color(0xFFFFF3DC),
    danger: Color(0xFFC6423A),
    dangerSoft: Color(0xFFFCE7E4),
    muted: Color(0xFF6E6A66),
    cardBorder: Color(0xFFEDE5DA),
  );

  static const dark = LearnoColors(
    success: Color(0xFF6FD3A0),
    successSoft: Color(0xFF1C3328),
    warning: Color(0xFFF2C36B),
    warningSoft: Color(0xFF3A2F1A),
    danger: Color(0xFFFF8A80),
    dangerSoft: Color(0xFF3B2220),
    muted: Color(0xFFA9A39C),
    cardBorder: Color(0xFF2E3138),
  );

  @override
  LearnoColors copyWith() => this;

  @override
  LearnoColors lerp(LearnoColors? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

extension LearnoTheme on BuildContext {
  LearnoColors get colors => Theme.of(this).extension<LearnoColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

class AppTheme {
  const AppTheme._();

  static const _primary = Color(0xFFE4572E); // tangerine
  static const _ink = Color(0xFF2B4C7E); // ink blue

  static ThemeData light() => _build(
        Brightness.light,
        ColorScheme.fromSeed(seedColor: _primary).copyWith(
          primary: _primary,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFFFE3D8),
          onPrimaryContainer: const Color(0xFF5A1C08),
          secondary: _ink,
          onSecondary: Colors.white,
          secondaryContainer: const Color(0xFFDDE7F7),
          onSecondaryContainer: const Color(0xFF14284A),
          surface: const Color(0xFFFBF7F1),
          onSurface: const Color(0xFF1F2430),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF6F0E7),
          surfaceContainer: const Color(0xFFF1EADF),
          surfaceContainerHigh: const Color(0xFFECE4D8),
          onSurfaceVariant: const Color(0xFF5E5A55),
          outline: const Color(0xFFD9D0C3),
          outlineVariant: const Color(0xFFEDE5DA),
          error: const Color(0xFFC6423A),
        ),
        LearnoColors.light,
      );

  static ThemeData dark() => _build(
        Brightness.dark,
        ColorScheme.fromSeed(seedColor: _primary, brightness: Brightness.dark)
            .copyWith(
          primary: const Color(0xFFFF8358),
          onPrimary: const Color(0xFF3A1204),
          primaryContainer: const Color(0xFF5C2511),
          onPrimaryContainer: const Color(0xFFFFDBCD),
          secondary: const Color(0xFF9DBBEB),
          onSecondary: const Color(0xFF0F2342),
          secondaryContainer: const Color(0xFF263B5C),
          onSecondaryContainer: const Color(0xFFDDE7F7),
          surface: const Color(0xFF15171C),
          onSurface: const Color(0xFFF1EEE9),
          surfaceContainerLowest: const Color(0xFF1C1F25),
          surfaceContainerLow: const Color(0xFF1E2128),
          surfaceContainer: const Color(0xFF23262E),
          surfaceContainerHigh: const Color(0xFF2A2D35),
          onSurfaceVariant: const Color(0xFFB9B3AC),
          outline: const Color(0xFF3A3D45),
          outlineVariant: const Color(0xFF2E3138),
          error: const Color(0xFFFF8A80),
        ),
        LearnoColors.dark,
      );

  static ThemeData _build(
      Brightness brightness, ColorScheme scheme, LearnoColors colors) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Nunito',
    );
    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: base.textTheme.headlineSmall
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium:
          base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        // base.textTheme has no font sizes yet (Theme.of adds them later), so
        // styles used directly by components need an explicit size.
        titleTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.cardBorder),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: rounded,
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: rounded,
          side: BorderSide(color: scheme.outline),
          textStyle: text.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: colors.cardBorder),
        labelStyle: text.labelLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Nunito',
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
      ),
      dividerTheme: DividerThemeData(color: colors.cardBorder, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
