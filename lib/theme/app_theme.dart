import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The global colour mood of the app.
///
/// [neutral] keeps the Lamsa gold identity. Selecting "Hommes" or "Femmes" in
/// the audience filter switches every screen to the matching blue/pink mood.
enum AppGenderTheme { neutral, men, women }

/// Premium palette shared by every screen.
///
/// Light: deep ink / soft tinted surfaces / accent.
/// Dark: near-black tinted surfaces with the same accent.
///
/// The accent is stored in the historical `gold` slot so every existing
/// `palette.gold` reference follows the active gender theme automatically;
/// new code should prefer the semantic [accent] / [accentDeep] / [onAccent]
/// getters.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.inkSoft,
    required this.muted,
    required this.border,
    required this.beige,
    required this.beigeSoft,
    required this.gold,
    required this.goldDeep,
    required this.success,
    required this.warning,
    required this.danger,
    required this.onGold,
    required this.shadow,
    required this.isDark,
    this.gender = AppGenderTheme.neutral,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color inkSoft;
  final Color muted;
  final Color border;
  final Color beige;
  final Color beigeSoft;
  final Color gold;
  final Color goldDeep;
  final Color success;
  final Color warning;
  final Color danger;
  final Color onGold;
  final Color shadow;
  final bool isDark;
  final AppGenderTheme gender;

  /// Semantic aliases for the active theme accent.
  Color get accent => gold;
  Color get accentDeep => goldDeep;
  Color get onAccent => onGold;
  bool get isNeutral => gender == AppGenderTheme.neutral;

  /// Primary action fill: the signature ink in the neutral mood, the blue/pink
  /// accent in a gender mood.
  Color get action => isNeutral ? ink : accent;
  Color get onAction =>
      isNeutral ? (isDark ? background : Colors.white) : onAccent;

  static const lightPalette = AppPalette(
    background: Color(0xFFFAF9F6),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF3EFE8),
    ink: Color(0xFF151515),
    inkSoft: Color(0xFF35312B),
    muted: Color(0xFF6F6A61),
    border: Color(0xFFE8E2D8),
    beige: Color(0xFFD8C3A5),
    beigeSoft: Color(0xFFEFE6D8),
    gold: Color(0xFFB8934A),
    goldDeep: Color(0xFF8C6B2F),
    success: Color(0xFF2F7D5A),
    warning: Color(0xFFB7791F),
    danger: Color(0xFFB24A4A),
    onGold: Color(0xFF151515),
    shadow: Color(0x1A151515),
    isDark: false,
    gender: AppGenderTheme.neutral,
  );

  static const darkPalette = AppPalette(
    background: Color(0xFF0F0F0F),
    surface: Color(0xFF1A1917),
    surfaceAlt: Color(0xFF24221F),
    ink: Color(0xFFF7F3EC),
    inkSoft: Color(0xFFE7E0D5),
    muted: Color(0xFFA9A29A),
    border: Color(0xFF322F2A),
    beige: Color(0xFFD8C3A5),
    beigeSoft: Color(0xFF2B2722),
    gold: Color(0xFFD4B36A),
    goldDeep: Color(0xFFE0C58A),
    success: Color(0xFF7BC59A),
    warning: Color(0xFFE0B15C),
    danger: Color(0xFFE08A8A),
    onGold: Color(0xFF151515),
    shadow: Color(0x66000000),
    isDark: true,
    gender: AppGenderTheme.neutral,
  );

  /// Elegant blue mood for the men's universe.
  static const menLightPalette = AppPalette(
    background: Color(0xFFF6F9FC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFECF2F9),
    ink: Color(0xFF14202B),
    inkSoft: Color(0xFF2E3D4C),
    muted: Color(0xFF617285),
    border: Color(0xFFDDE6F0),
    beige: Color(0xFFC9DAED),
    beigeSoft: Color(0xFFEAF1F9),
    gold: Color(0xFF3E6B9F),
    goldDeep: Color(0xFF2C517C),
    success: Color(0xFF2F7D5A),
    warning: Color(0xFFB7791F),
    danger: Color(0xFFB24A4A),
    onGold: Color(0xFFFFFFFF),
    shadow: Color(0x1A14202B),
    isDark: false,
    gender: AppGenderTheme.men,
  );

  static const menDarkPalette = AppPalette(
    background: Color(0xFF0C1117),
    surface: Color(0xFF141C25),
    surfaceAlt: Color(0xFF1C2733),
    ink: Color(0xFFF2F7FC),
    inkSoft: Color(0xFFDCE7F1),
    muted: Color(0xFF93A5B7),
    border: Color(0xFF263445),
    beige: Color(0xFF35506F),
    beigeSoft: Color(0xFF182430),
    gold: Color(0xFF86B0DD),
    goldDeep: Color(0xFFA9CBEE),
    success: Color(0xFF7BC59A),
    warning: Color(0xFFE0B15C),
    danger: Color(0xFFE08A8A),
    onGold: Color(0xFF0C1825),
    shadow: Color(0x66000000),
    isDark: true,
    gender: AppGenderTheme.men,
  );

  /// Elegant rose mood for the women's universe.
  static const womenLightPalette = AppPalette(
    background: Color(0xFFFCF8FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF9EEF3),
    ink: Color(0xFF24161C),
    inkSoft: Color(0xFF46303A),
    muted: Color(0xFF7E6470),
    border: Color(0xFFEFDDE5),
    beige: Color(0xFFE8C9D6),
    beigeSoft: Color(0xFFFAECF2),
    // A deeper rose keeps white action text at ~4.7:1 contrast.
    gold: Color(0xFFB0576F),
    goldDeep: Color(0xFF8E3F55),
    success: Color(0xFF2F7D5A),
    warning: Color(0xFFB7791F),
    danger: Color(0xFFB24A4A),
    onGold: Color(0xFFFFFFFF),
    shadow: Color(0x1A24161C),
    isDark: false,
    gender: AppGenderTheme.women,
  );

  static const womenDarkPalette = AppPalette(
    background: Color(0xFF130D10),
    surface: Color(0xFF1E1419),
    surfaceAlt: Color(0xFF291C23),
    ink: Color(0xFFFBF3F6),
    inkSoft: Color(0xFFEEDDE5),
    muted: Color(0xFFB49AA5),
    border: Color(0xFF3A2831),
    beige: Color(0xFF6B4050),
    beigeSoft: Color(0xFF251720),
    gold: Color(0xFFE3A8BC),
    goldDeep: Color(0xFFF0C4D3),
    success: Color(0xFF7BC59A),
    warning: Color(0xFFE0B15C),
    danger: Color(0xFFE08A8A),
    onGold: Color(0xFF2A1019),
    shadow: Color(0x66000000),
    isDark: true,
    gender: AppGenderTheme.women,
  );

  static AppPalette lightFor(AppGenderTheme gender) => switch (gender) {
    AppGenderTheme.neutral => lightPalette,
    AppGenderTheme.men => menLightPalette,
    AppGenderTheme.women => womenLightPalette,
  };

  static AppPalette darkFor(AppGenderTheme gender) => switch (gender) {
    AppGenderTheme.neutral => darkPalette,
    AppGenderTheme.men => menDarkPalette,
    AppGenderTheme.women => womenDarkPalette,
  };

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? lightPalette;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? ink,
    Color? inkSoft,
    Color? muted,
    Color? border,
    Color? beige,
    Color? beigeSoft,
    Color? gold,
    Color? goldDeep,
    Color? success,
    Color? warning,
    Color? danger,
    Color? onGold,
    Color? shadow,
    bool? isDark,
    AppGenderTheme? gender,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      beige: beige ?? this.beige,
      beigeSoft: beigeSoft ?? this.beigeSoft,
      gold: gold ?? this.gold,
      goldDeep: goldDeep ?? this.goldDeep,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      onGold: onGold ?? this.onGold,
      shadow: shadow ?? this.shadow,
      isDark: isDark ?? this.isDark,
      gender: gender ?? this.gender,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      muted: mix(muted, other.muted),
      border: mix(border, other.border),
      beige: mix(beige, other.beige),
      beigeSoft: mix(beigeSoft, other.beigeSoft),
      gold: mix(gold, other.gold),
      goldDeep: mix(goldDeep, other.goldDeep),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      onGold: mix(onGold, other.onGold),
      shadow: mix(shadow, other.shadow),
      isDark: t < 0.5 ? isDark : other.isDark,
      gender: t < 0.5 ? gender : other.gender,
    );
  }
}

/// Legacy aliases kept so screens not yet migrated adopt the new brand.
abstract final class AppColors {
  static const background = Color(0xFFFAF9F6);
  static const ink = Color(0xFF151515);
  static const inkSoft = Color(0xFF35312B);
  static const lavender = Color(0xFFB8934A); // gold accent
  static const lavenderLight = Color(0xFFD8C3A5);
  static const lavenderTint = Color(0xFFEFE6D8);
  static const surface = Color(0xFFFAF9F6);
  static const muted = Color(0xFF6F6A61);
  static const border = Color(0xFFE8E2D8);
  static const white = Color(0xFFFFFFFF);
  static const beige = Color(0xFFD8C3A5);
  static const gold = Color(0xFFB8934A);
  static const success = Color(0xFF2F7D5A);
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFB24A4A);
}

abstract final class AppTheme {
  static ThemeData get light => lightFor(AppGenderTheme.neutral);
  static ThemeData get dark => darkFor(AppGenderTheme.neutral);

  static ThemeData lightFor(AppGenderTheme gender) =>
      _build(AppPalette.lightFor(gender));

  static ThemeData darkFor(AppGenderTheme gender) =>
      _build(AppPalette.darkFor(gender));

  static ThemeData _build(AppPalette palette) {
    final brightness = palette.isDark ? Brightness.dark : Brightness.light;
    // In a men/women mood the accent becomes the primary action colour. The
    // neutral mood keeps the signature black buttons.
    final themedAccent = !palette.isNeutral;
    final primary = themedAccent
        ? palette.accent
        : (palette.isDark ? palette.beige : palette.ink);
    final onPrimary = themedAccent
        ? palette.onAccent
        : (palette.isDark ? palette.ink : Colors.white);
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    final TextTheme body = GoogleFonts.manropeTextTheme(base.textTheme);
    // App-first display face: a modern geometric sans for headings and titles.
    // The serif stays reserved for the Lamsa wordmark in `AppLogo`.
    final TextTheme display = GoogleFonts.plusJakartaSansTextTheme(
      base.textTheme,
    );

    final TextTheme textTheme = body.copyWith(
      displayLarge: display.displayLarge?.copyWith(
        color: palette.ink,
        fontSize: 44,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.6,
        height: 1.03,
      ),
      displayMedium: display.displayMedium?.copyWith(
        color: palette.ink,
        fontSize: 36,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        height: 1.06,
      ),
      headlineLarge: display.headlineLarge?.copyWith(
        color: palette.ink,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        height: 1.12,
      ),
      headlineMedium: display.headlineMedium?.copyWith(
        color: palette.ink,
        fontSize: 25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.16,
      ),
      headlineSmall: display.headlineSmall?.copyWith(
        color: palette.ink,
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.2,
      ),
      titleLarge: display.titleLarge?.copyWith(
        color: palette.ink,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      titleMedium: display.titleMedium?.copyWith(
        color: palette.ink,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleSmall: display.titleSmall?.copyWith(
        color: palette.ink,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: body.bodyLarge?.copyWith(
        color: palette.ink,
        fontSize: 15,
        height: 1.5,
      ),
      bodyMedium: body.bodyMedium?.copyWith(
        color: palette.muted,
        fontSize: 13.5,
        height: 1.5,
      ),
      bodySmall: body.bodySmall?.copyWith(
        color: palette.muted,
        fontSize: 12,
        height: 1.45,
      ),
      labelLarge: body.labelLarge?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelMedium: body.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      labelSmall: body.labelSmall?.copyWith(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );

    final scheme =
        ColorScheme.fromSeed(
          seedColor: palette.gold,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          secondary: palette.beige,
          onSecondary: palette.ink,
          tertiary: palette.accent,
          onTertiary: palette.onAccent,
          surface: palette.surface,
          onSurface: palette.ink,
          surfaceContainerHighest: palette.surfaceAlt,
          outline: palette.border,
          error: palette.danger,
          onError: Colors.white,
        );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: palette.border),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: palette.background,
      cardColor: palette.surface,
      dividerColor: palette.border,
      shadowColor: palette.shadow,
      fontFamily: GoogleFonts.manrope().fontFamily,
      textTheme: textTheme,
      extensions: [palette],
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.ink,
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: TextStyle(color: palette.muted, fontSize: 14),
        hintStyle: TextStyle(color: palette.muted, fontSize: 14),
        prefixIconColor: palette.goldDeep,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.gold, width: 1.4),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: palette.danger, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.action,
          foregroundColor: palette.onAction,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.1,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.gold,
          foregroundColor: palette.onGold,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          side: BorderSide(color: palette.border),
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.goldDeep,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceAlt,
        selectedColor: palette.action,
        labelStyle: TextStyle(
          color: palette.ink,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.onAction,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      iconTheme: IconThemeData(color: palette.ink),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
        contentTextStyle: TextStyle(
          color: palette.isDark ? palette.background : Colors.white,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.gold),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          palette.muted.withValues(alpha: 0.35),
        ),
        trackColor: const WidgetStatePropertyAll(Colors.transparent),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(3),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.ink,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: palette.shadow,
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        textStyle: TextStyle(
          color: palette.isDark ? palette.background : Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        waitDuration: const Duration(milliseconds: 500),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: palette.muted,
        textColor: palette.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        minVerticalPadding: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onAccent
              : palette.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.border,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.border,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(palette.onAccent),
        side: BorderSide(color: palette.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.muted,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.accent,
        inactiveTrackColor: palette.beigeSoft,
        thumbColor: palette.accent,
        overlayColor: palette.accent.withValues(alpha: 0.12),
        valueIndicatorColor: palette.accent,
        valueIndicatorTextStyle: TextStyle(
          color: palette.onAccent,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: palette.ink),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
