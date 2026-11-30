import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typographic scale for the PCOS Companion app.
///
/// Headings use **Nunito Sans** for a warm, friendly feel.
/// Body / labels / captions use **Inter** for clean readability.
abstract final class AppTextStyles {
  // ═══════════════════════ Headings ════════════════════════
  /// 32 px · ExtraBold
  static TextStyle h1 = GoogleFonts.nunitoSans(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.25,
    color: AppColors.textPrimary,
  );

  /// 26 px · Bold
  static TextStyle h2 = GoogleFonts.nunitoSans(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 1.3,
    color: AppColors.textPrimary,
  );

  /// 22 px · SemiBold
  static TextStyle h3 = GoogleFonts.nunitoSans(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.35,
    color: AppColors.textPrimary,
  );

  /// 18 px · SemiBold
  static TextStyle h4 = GoogleFonts.nunitoSans(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  // ════════════════════════ Body ═══════════════════════════
  /// 16 px · Regular
  static TextStyle bodyLarge = GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.1,
    height: 1.55,
    color: AppColors.textPrimary,
  );

  /// 14 px · Regular
  static TextStyle bodyMedium = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.15,
    height: 1.5,
    color: AppColors.textPrimary,
  );

  /// 12 px · Regular
  static TextStyle bodySmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    height: 1.5,
    color: AppColors.textSecondary,
  );

  // ═══════════════════════ Labels ══════════════════════════
  /// 14 px · Medium — buttons, tabs, chips
  static TextStyle labelLarge = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.4,
    height: 1.4,
    color: AppColors.textPrimary,
  );

  /// 12 px · Medium
  static TextStyle labelSmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.5,
    height: 1.4,
    color: AppColors.textSecondary,
  );

  // ══════════════════════ Caption ══════════════════════════
  /// 11 px · Regular — timestamps, footnotes
  static TextStyle caption = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.3,
    height: 1.45,
    color: AppColors.textHint,
  );

  // ═══════════════════ Dark-mode helpers ═══════════════════
  /// Returns the given [style] re-coloured for dark backgrounds.
  static TextStyle dark(TextStyle style) {
    final color = style.color;
    if (color == AppColors.textPrimary) {
      return style.copyWith(color: AppColors.textPrimaryDark);
    } else if (color == AppColors.textSecondary) {
      return style.copyWith(color: AppColors.textSecondaryDark);
    } else if (color == AppColors.textHint) {
      return style.copyWith(color: AppColors.textHintDark);
    }
    return style.copyWith(color: AppColors.textPrimaryDark);
  }
}
