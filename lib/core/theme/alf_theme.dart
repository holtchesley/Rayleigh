import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'alf_colors.dart';

enum AppThemeMode { system, light, dark, dim }

/// Semantic color slots that map to the ALF palette for a given theme.
class AppPalette {
  const AppPalette({
    required this.background,
    required this.backgroundLight,
    required this.text,
    required this.textLight,
    required this.textVeryLight,
    required this.textInverted,
    required this.link,
    required this.border,
    required this.borderDark,
    required this.icon,
    required this.postCtrl,
    required this.brandText,
    required this.unreadNotifBg,
    required this.unreadNotifBorder,
    required this.replyLine,
    required this.primary500,
    required this.negative500,
    required this.positive500,
  });

  final Color background;
  final Color backgroundLight;
  final Color text;
  final Color textLight;
  final Color textVeryLight;
  final Color textInverted;
  final Color link;
  final Color border;
  final Color borderDark;
  final Color icon;
  final Color postCtrl;
  final Color brandText;
  final Color unreadNotifBg;
  final Color unreadNotifBorder;
  final Color replyLine;
  final Color primary500;
  final Color negative500;
  final Color positive500;
}

const _lightPalette = AppPalette(
  background: AlfColors.lightContrast0,
  backgroundLight: AlfColors.lightContrast25,
  text: AlfColors.black,
  textLight: AlfColors.lightContrast700,
  textVeryLight: AlfColors.lightContrast400,
  textInverted: AlfColors.white,
  link: AlfColors.lightPrimary500,
  border: AlfColors.lightContrast100,
  borderDark: AlfColors.lightContrast200,
  icon: AlfColors.lightContrast500,
  postCtrl: AlfColors.lightContrast500,
  brandText: AlfColors.lightPrimary500,
  unreadNotifBg: AlfColors.lightPrimary25,
  unreadNotifBorder: AlfColors.lightPrimary100,
  replyLine: AlfColors.lightContrast100,
  primary500: AlfColors.lightPrimary500,
  negative500: AlfColors.lightNegative500,
  positive500: AlfColors.lightPositive500,
);

const _darkPalette = AppPalette(
  background: AlfColors.darkContrast0,
  backgroundLight: AlfColors.darkContrast25,
  text: AlfColors.white,
  textLight: AlfColors.darkContrast600,
  textVeryLight: AlfColors.darkContrast400,
  textInverted: AlfColors.black,
  link: AlfColors.darkPrimary500,
  border: AlfColors.darkContrast100,
  borderDark: AlfColors.darkContrast200,
  icon: AlfColors.darkContrast500,
  postCtrl: AlfColors.darkContrast500,
  brandText: AlfColors.darkPrimary500,
  unreadNotifBg: AlfColors.darkPrimary25,
  unreadNotifBorder: AlfColors.darkPrimary100,
  replyLine: AlfColors.darkContrast200,
  primary500: AlfColors.darkPrimary500,
  negative500: AlfColors.darkNegative500,
  positive500: AlfColors.lightPositive500,
);

const _dimPalette = AppPalette(
  background: AlfColors.dimContrast0,
  backgroundLight: AlfColors.dimContrast25,
  text: AlfColors.white,
  textLight: AlfColors.dimContrast700,
  textVeryLight: AlfColors.dimContrast400,
  textInverted: AlfColors.black,
  link: AlfColors.dimPrimary500,
  border: AlfColors.dimContrast100,
  borderDark: AlfColors.dimContrast200,
  icon: AlfColors.dimContrast500,
  postCtrl: AlfColors.dimContrast500,
  brandText: AlfColors.dimPrimary500,
  unreadNotifBg: AlfColors.dimPrimary25,
  unreadNotifBorder: AlfColors.dimPrimary100,
  replyLine: AlfColors.dimContrast200,
  primary500: AlfColors.dimPrimary500,
  negative500: AlfColors.dimNegative500,
  positive500: AlfColors.lightPositive500,
);

AppPalette paletteFor(AppThemeMode mode) {
  return switch (mode) {
    AppThemeMode.system => _lightPalette, // Caller should resolve system first.
    AppThemeMode.light => _lightPalette,
    AppThemeMode.dark => _darkPalette,
    AppThemeMode.dim => _dimPalette,
  };
}

/// Resolve system theme to an effective theme mode.
AppThemeMode resolveThemeMode(AppThemeMode mode, Brightness platformBrightness) {
  if (mode != AppThemeMode.system) return mode;
  return platformBrightness == Brightness.dark
      ? AppThemeMode.dark
      : AppThemeMode.light;
}

ThemeData buildTheme(AppThemeMode mode) {
  final palette = paletteFor(mode);
  final brightness =
      mode == AppThemeMode.light || mode == AppThemeMode.system
          ? Brightness.light
          : Brightness.dark;

  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: palette.background,
    textTheme: GoogleFonts.interTextTheme(
      brightness == Brightness.light
          ? ThemeData.light().textTheme
          : ThemeData.dark().textTheme,
    ),
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: palette.primary500,
      onPrimary: AlfColors.white,
      secondary: palette.link,
      onSecondary: AlfColors.white,
      error: palette.negative500,
      onError: AlfColors.white,
      surface: palette.background,
      onSurface: palette.text,
      outline: palette.border,
      outlineVariant: palette.borderDark,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.text,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: palette.background,
      selectedItemColor: palette.text,
      unselectedItemColor: palette.icon,
    ),
    dividerTheme: DividerThemeData(
      color: palette.border,
      thickness: 1,
      space: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.primary500,
        foregroundColor: AlfColors.white,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: palette.primary500),
      ),
      filled: true,
      fillColor: palette.backgroundLight,
    ),
  );
}

/// InheritedWidget to expose the full ALF palette down the tree.
class AppPaletteProvider extends InheritedWidget {
  const AppPaletteProvider({
    super.key,
    required this.palette,
    required super.child,
  });

  final AppPalette palette;

  static AppPalette of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppPaletteProvider>()!
        .palette;
  }

  @override
  bool updateShouldNotify(AppPaletteProvider oldWidget) {
    return palette != oldWidget.palette;
  }
}
