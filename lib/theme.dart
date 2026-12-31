import 'package:flutter/material.dart';

import 'app_state.dart';

/// The one place for shape, spacing and component styles, so every screen matches.
/// Colours live in [Palette] and follow light/dark.
class Dim {
  static const page = 20.0; // side margin of every screen
  static const pagePadding = EdgeInsets.fromLTRB(page, 8, page, 24); // scrolling content of every screen
  static const gap = 12.0; // between cards
  static const section = 24.0; // between groups
  static const card = 18.0; // card corner
  static const button = 14.0; // button and field corner
}

ThemeData buildTheme() {
  final dark = Palette.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF1D5FD1),
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: Palette.blue,
        onPrimary: dark ? const Color(0xFF0B1B33) : Colors.white,
        secondaryContainer: Palette.tint,
        onSecondaryContainer: Palette.text,
        surface: Palette.bg,
        onSurface: Palette.text,
        onSurfaceVariant: Palette.muted,
        outlineVariant: Palette.line,
        surfaceContainerLow: Palette.raised, // bottom sheets
        surfaceContainerHigh: Palette.raised, // dialogs
        surfaceTint: Colors.transparent,
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Dim.button));
  OutlineInputBorder field(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Dim.button),
    borderSide: BorderSide(color: c, width: w),
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: Palette.bg);
  // Start from the theme's own styles so the phone's font (and its Sinhala and Tamil) is kept.
  final label = base.textTheme.labelLarge!;
  final body = base.textTheme.bodyMedium!;

  return base.copyWith(
    dividerTheme: DividerThemeData(color: Palette.line, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.bg,
      foregroundColor: Palette.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      // The title starts on the same line as the cards, and the last icon ends on it.
      titleSpacing: Dim.page,
      actionsPadding: const EdgeInsets.only(right: 8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.action,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: shape,
        textStyle: label.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: shape,
        side: BorderSide(color: Palette.edge),
        textStyle: label.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.card,
      border: field(Palette.edge, 1),
      enabledBorder: field(Palette.edge, 1),
      focusedBorder: field(Palette.blue, 2),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      horizontalTitleGap: 12,
      minLeadingWidth: 40,
      iconColor: Palette.muted,
      titleTextStyle: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.text),
      subtitleTextStyle: body.copyWith(fontSize: 14, height: 1.4, color: Palette.muted),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: shape),
  );
}
