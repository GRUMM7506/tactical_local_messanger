import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─────────────────────────────────────────────────────────────
//  TACTICAL COLOR PALETTE
// ─────────────────────────────────────────────────────────────
class TacticalColors {
  TacticalColors._();

  // Backgrounds
  static const base       = Color(0xFF050A05);   // near-black
  static const surface    = Color(0xFF0A140A);   // dark green surface
  static const panel      = Color(0xFF0D1A0D);   // panel bg
  static const overlay    = Color(0xFF112211);   // card / dialog bg

  // Greens (terminal)
  static const primary    = Color(0xFF00FF41);   // matrix green — primary
  static const primary60  = Color(0x9900FF41);   // 60% alpha
  static const primary30  = Color(0x4D00FF41);   // 30% alpha
  static const dimGreen   = Color(0xFF00CC33);   // dim text green
  static const faintGreen = Color(0xFF1A4D1A);   // very dim borders

  // Accents
  static const amber      = Color(0xFFFFB300);   // warnings / highlights
  static const danger     = Color(0xFFFF3131);   // errors / danger
  static const cyan       = Color(0xFF00FFEA);   // rare accent

  // Text
  static const textPrimary   = Color(0xFF00FF41);
  static const textSecondary = Color(0xFF4DCC5A);
  static const textDim       = Color(0xFF2E7D32);
  static const textMuted     = Color(0xFF1B5E20);
}

// ─────────────────────────────────────────────────────────────
//  TEXT STYLES
// ─────────────────────────────────────────────────────────────
class TacticalText {
  TacticalText._();

  static TextStyle display(double size) => GoogleFonts.vt323(
    fontSize: size,
    color: TacticalColors.primary,
    letterSpacing: 2.0,
  );

  static TextStyle mono(double size, {Color? color}) => GoogleFonts.shareTechMono(
    fontSize: size,
    color: color ?? TacticalColors.textPrimary,
    letterSpacing: 0.5,
  );

  static TextStyle label(double size) => GoogleFonts.shareTechMono(
    fontSize: size,
    color: TacticalColors.textDim,
    letterSpacing: 1.5,
  );
}

// ─────────────────────────────────────────────────────────────
//  THEME DATA
// ─────────────────────────────────────────────────────────────
ThemeData buildTacticalTheme() {
  final base = ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: TacticalColors.base,
    colorScheme: const ColorScheme.dark(
      primary:    TacticalColors.primary,
      secondary:  TacticalColors.amber,
      surface:    TacticalColors.surface,
      error:      TacticalColors.danger,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: TacticalColors.surface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.vt323(
        fontSize: 22,
        color: TacticalColors.primary,
        letterSpacing: 3,
      ),
      iconTheme: const IconThemeData(color: TacticalColors.primary),
    ),
    textTheme: GoogleFonts.shareTechMonoTextTheme(base.textTheme).copyWith(
      bodyLarge:  GoogleFonts.shareTechMono(color: TacticalColors.textPrimary),
      bodyMedium: GoogleFonts.shareTechMono(color: TacticalColors.textSecondary),
      bodySmall:  GoogleFonts.shareTechMono(color: TacticalColors.textDim, fontSize: 11),
    ),
    dividerColor: TacticalColors.faintGreen,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TacticalColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: TacticalColors.faintGreen),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: TacticalColors.faintGreen),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(2),
        borderSide: const BorderSide(color: TacticalColors.primary, width: 1.5),
      ),
      labelStyle: GoogleFonts.shareTechMono(color: TacticalColors.textDim, fontSize: 12),
      hintStyle:  GoogleFonts.shareTechMono(color: TacticalColors.textMuted, fontSize: 13),
      prefixStyle: GoogleFonts.shareTechMono(color: TacticalColors.primary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TacticalColors.faintGreen,
        foregroundColor: TacticalColors.primary,
        side: const BorderSide(color: TacticalColors.primary, width: 1),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        textStyle: GoogleFonts.vt323(fontSize: 18, letterSpacing: 2),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    iconTheme: const IconThemeData(color: TacticalColors.primary, size: 20),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: TacticalColors.faintGreen,
      foregroundColor: TacticalColors.primary,
      elevation: 4,
    ),
    cardTheme: CardThemeData(
      color: TacticalColors.overlay,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: TacticalColors.faintGreen, width: 1),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: TacticalColors.panel,
      contentTextStyle: GoogleFonts.shareTechMono(color: TacticalColors.primary),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: TacticalColors.primary, width: 1),
        borderRadius: BorderRadius.zero,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: TacticalColors.panel,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: TacticalColors.primary, width: 1),
        borderRadius: BorderRadius.zero,
      ),
      titleTextStyle: GoogleFonts.vt323(
        color: TacticalColors.primary, fontSize: 22, letterSpacing: 2,
      ),
      contentTextStyle: GoogleFonts.shareTechMono(
        color: TacticalColors.textSecondary, fontSize: 13,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: TacticalColors.surface,
      selectedItemColor: TacticalColors.primary,
      unselectedItemColor: TacticalColors.textMuted,
      selectedLabelStyle: GoogleFonts.shareTechMono(fontSize: 10),
      unselectedLabelStyle: GoogleFonts.shareTechMono(fontSize: 10),
      elevation: 0,
    ),
  );
}