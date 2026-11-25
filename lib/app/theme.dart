import 'package:flutter/material.dart';

import '../core/models/ticket_status.dart';

/// A status colour pair: [fg] is the strong colour (text and dot), [bg] the soft background.
typedef StatusColor = ({Color fg, Color bg});

/// Colours of the app, ported from docs/islah-blueprint.html:
/// page tokens (`:root` and the dark block), status colours (`.s-*`) and
/// the phone primary `--pp`. Use `context.colors`, never raw colours.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.primary,
    required this.action,
    required this.whatsapp,
    required this.statusColors,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color ink;
  final Color muted;
  final Color line;

  /// `--accent`: links and highlights.
  final Color accent;
  final Color accentSoft;

  /// `--pp`: app bars, selected chips, the phone's primary text.
  final Color primary;

  /// `--pa`: the phone's filled action buttons (`.btn.pri`) and FAB.
  final Color action;

  /// WhatsApp green of the contact buttons (`.btn.wa`).
  final Color whatsapp;

  final Map<DisplayStatus, StatusColor> statusColors;

  /// Strong and soft colour of a display status.
  StatusColor status(DisplayStatus s) => statusColors[s]!;

  static const AppColors light = AppColors(
    bg: Color(0xFFF1F2F5),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE9ECF1),
    ink: Color(0xFF131A26),
    muted: Color(0xFF667085),
    line: Color(0xFFE3E6EC),
    accent: Color(0xFFE8590C),
    accentSoft: Color(0xFFFDE7DA),
    primary: Color(0xFF12263F),
    action: Color(0xFFE8590C),
    whatsapp: Color(0xFF16A34A),
    statusColors: _lightStatuses,
  );

  /// The prototype defines no dark variant of the status colours, so each
  /// strong colour is lightened for the text and used at 20% for the background.
  static final AppColors dark = AppColors(
    bg: const Color(0xFF0F141C),
    surface: const Color(0xFF18202B),
    surface2: const Color(0xFF212B38),
    ink: const Color(0xFFE8ECF2),
    muted: const Color(0xFF98A2B3),
    line: const Color(0xFF2A3442),
    accent: const Color(0xFFFF8A4C),
    accentSoft: const Color(0xFF3B2417),
    primary: const Color(0xFF12263F),
    action: const Color(0xFFE8590C),
    whatsapp: const Color(0xFF16A34A),
    statusColors: {
      for (final e in _lightStatuses.entries)
        e.key: (
          fg: Color.lerp(e.value.fg, const Color(0xFFFFFFFF), 0.35)!,
          bg: e.value.fg.withValues(alpha: 0.2),
        ),
    },
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? ink,
    Color? muted,
    Color? line,
    Color? accent,
    Color? accentSoft,
    Color? primary,
    Color? action,
    Color? whatsapp,
    Map<DisplayStatus, StatusColor>? statusColors,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      primary: primary ?? this.primary,
      action: action ?? this.action,
      whatsapp: whatsapp ?? this.whatsapp,
      statusColors: statusColors ?? this.statusColors,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      action: Color.lerp(action, other.action, t)!,
      whatsapp: Color.lerp(whatsapp, other.whatsapp, t)!,
      statusColors: {
        for (final s in DisplayStatus.values)
          s: (
            fg: Color.lerp(status(s).fg, other.status(s).fg, t)!,
            bg: Color.lerp(status(s).bg, other.status(s).bg, t)!,
          ),
      },
    );
  }
}

/// Light status colours (`.s-*` in the prototype). `cancelled` reuses `notRepaired`.
const Map<DisplayStatus, StatusColor> _lightStatuses = {
  DisplayStatus.received: (fg: Color(0xFF1D4ED8), bg: Color(0xFFDBEAFE)),
  DisplayStatus.atSoficlef: (fg: Color(0xFF6D28D9), bg: Color(0xFFEDE9FE)),
  DisplayStatus.missing: (fg: Color(0xFFB91C1C), bg: Color(0xFFFEE2E2)),
  DisplayStatus.ready: (fg: Color(0xFF15803D), bg: Color(0xFFDCFCE7)),
  DisplayStatus.exchange: (fg: Color(0xFF0369A1), bg: Color(0xFFE0F2FE)),
  DisplayStatus.notRepaired: (fg: Color(0xFF57534E), bg: Color(0xFFE7E5E4)),
  DisplayStatus.hg: (fg: Color(0xFFA16207), bg: Color(0xFFFEF3C7)),
  DisplayStatus.avoir: (fg: Color(0xFFBE185D), bg: Color(0xFFFCE7F3)),
  DisplayStatus.toResend: (fg: Color(0xFFC2410C), bg: Color(0xFFFFEDD5)),
  DisplayStatus.delivered: (fg: Color(0xFF0F766E), bg: Color(0xFFCCFBF1)),
  DisplayStatus.cancelled: (fg: Color(0xFF57534E), bg: Color(0xFFE7E5E4)),
};

extension AppColorsX on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

/// Material 3 themes built from [AppColors] and the prototype's `.app` rules.
abstract final class AppTheme {
  /// Headings (`--fd`).
  static const String heading = 'Alexandria';

  /// Body text (`--fb`).
  static const String body = 'IBM Plex Sans Arabic';

  /// References, numbers and phones (`--fm`). Always used through `RefText`.
  static const String mono = 'IBM Plex Mono';

  // The font files are not bundled yet: these system fonts are used instead.
  static const List<String> headingFallback = [
    'IBM Plex Sans Arabic',
    'Noto Sans Arabic',
    'Roboto',
    'sans-serif',
  ];
  static const List<String> bodyFallback = [
    'Noto Sans Arabic',
    'Roboto',
    'Segoe UI',
    'sans-serif',
  ];
  static const List<String> monoFallback = [
    'Roboto Mono',
    'Courier New',
    'monospace',
  ];

  static const Color _error = Color(0xFFDC2626);

  static ThemeData light() => _build(AppColors.light, Brightness.light);

  static ThemeData dark() => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme =
        (brightness == Brightness.dark ? ColorScheme.dark : ColorScheme.light)(
          primary: c.primary,
          onPrimary: Colors.white,
          secondary: c.accent,
          onSecondary: Colors.white,
          error: _error,
          onError: Colors.white,
          surface: c.surface,
          onSurface: c.ink,
          onSurfaceVariant: c.muted,
          surfaceContainerHighest: c.surface2,
          outline: c.line,
          outlineVariant: c.line,
        );
    final radius13 = BorderRadius.circular(13);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      fontFamily: body,
      fontFamilyFallback: bodyFallback,
      textTheme: _textTheme(c, brightness),
      dividerColor: c.line,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 50,
        titleTextStyle: const TextStyle(
          fontFamily: heading,
          fontFamilyFallback: headingFallback,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 11,
          vertical: 9,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: c.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: _error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: _error, width: 1.5),
        ),
        labelStyle: TextStyle(
          color: c.muted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: TextStyle(color: c.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.action,
          foregroundColor: Colors.white,
          disabledBackgroundColor: c.action.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(borderRadius: radius13),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.ink,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          side: BorderSide(color: c.line),
          shape: RoundedRectangleBorder(borderRadius: radius13),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.muted,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
    );
  }

  static TextTheme _textTheme(AppColors c, Brightness brightness) {
    final base = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final t = base.apply(
      fontFamily: body,
      fontFamilyFallback: bodyFallback,
      bodyColor: c.ink,
      displayColor: c.ink,
    );
    TextStyle head(TextStyle? s, double size, FontWeight w) => s!.copyWith(
      fontFamily: heading,
      fontFamilyFallback: headingFallback,
      fontSize: size,
      fontWeight: w,
      height: 1.3,
    );
    return t.copyWith(
      headlineLarge: head(t.headlineLarge, 28, FontWeight.w800),
      headlineMedium: head(t.headlineMedium, 24, FontWeight.w800),
      headlineSmall: head(t.headlineSmall, 20, FontWeight.w800),
      titleLarge: head(t.titleLarge, 19, FontWeight.w700),
      titleMedium: head(t.titleMedium, 17, FontWeight.w600),
      titleSmall: head(t.titleSmall, 14.5, FontWeight.w600),
      bodyLarge: t.bodyLarge!.copyWith(fontSize: 16, height: 1.55),
      bodyMedium: t.bodyMedium!.copyWith(fontSize: 14.5, height: 1.55),
      bodySmall: t.bodySmall!.copyWith(
        fontSize: 12.5,
        height: 1.5,
        color: c.muted,
      ),
      labelLarge: t.labelLarge!.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
