import 'package:flutter/material.dart';

/// Design system color palette for the PCOS Companion app.
///
/// Warm, encouraging, and non-judgmental — every color is chosen to
/// feel soft and supportive rather than clinical.
abstract final class AppColors {
  // ───────────────────────── Brand ─────────────────────────
  /// Dusty pink — primary brand color.
  static const Color primary = Color(0xFFE8A0BF);
  static const Color primaryLight = Color(0xFFF3C8DB);
  static const Color primaryDark = Color(0xFFD07AA5);

  /// Sage green — secondary / calming accent.
  static const Color secondary = Color(0xFFB6D7A8);
  static const Color secondaryLight = Color(0xFFD4EAC8);
  static const Color secondaryDark = Color(0xFF8BBF78);

  /// Warm coral — call-to-action / accent.
  static const Color accent = Color(0xFFF4845F);
  static const Color accentLight = Color(0xFFF9AC92);
  static const Color accentDark = Color(0xFFE06240);

  // ───────────────────── Backgrounds ───────────────────────
  /// Off-white background for light mode.
  static const Color background = Color(0xFFFFF8F0);

  /// Deep charcoal background for dark mode.
  static const Color backgroundDark = Color(0xFF1A1A2E);

  /// Card / sheet surface — light mode.
  static const Color surface = Colors.white;

  /// Card / sheet surface — dark mode.
  static const Color surfaceDark = Color(0xFF252540);

  /// Subtle card shadow colour.
  static const Color cardShadow = Color(0x1A9E9E9E); // ~10 % grey

  // ──────────────────── Text – Light ───────────────────────
  static const Color textPrimary = Color(0xFF2D2D3A);
  static const Color textSecondary = Color(0xFF6B6B80);
  static const Color textHint = Color(0xFF9E9EB0);

  // ──────────────────── Text – Dark ────────────────────────
  static const Color textPrimaryDark = Color(0xFFF0F0F5);
  static const Color textSecondaryDark = Color(0xFFB0B0C0);
  static const Color textHintDark = Color(0xFF78788A);

  /// Pure white for text on dark / coloured surfaces.
  static const Color textLight = Colors.white;

  // ───────────────────── Semantic ──────────────────────────
  static const Color success = Color(0xFF4CAF50);
  static const Color successLight = Color(0xFFE8F5E9);
  static const Color warning = Color(0xFFFFC107);
  static const Color warningLight = Color(0xFFFFF8E1);
  static const Color error = Color(0xFFE53935);
  static const Color errorLight = Color(0xFFFFEBEE);
  static const Color info = Color(0xFF42A5F5);
  static const Color infoLight = Color(0xFFE3F2FD);

  // ──────────────── Cycle-phase colours ────────────────────
  /// Menstrual phase — soft red.
  static const Color phaseMenstrual = Color(0xFFE57373);

  /// Follicular phase — light blue.
  static const Color phaseFollicular = Color(0xFF81D4FA);

  /// Ovulatory phase — lavender.
  static const Color phaseOvulatory = Color(0xFFCE93D8);

  /// Luteal phase — warm yellow.
  static const Color phaseLuteal = Color(0xFFFFD54F);

  // ──────────────────── Misc / Util ────────────────────────
  static const Color divider = Color(0xFFE8E8F0);
  static const Color dividerDark = Color(0xFF3A3A50);
  static const Color shimmerBase = Color(0xFFE0E0E0);
  static const Color shimmerHighlight = Color(0xFFF5F5F5);
  static const Color disabled = Color(0xFFBDBDC7);

  /// Convenience: returns the right text-primary for the given brightness.
  static Color textPrimaryFor(Brightness brightness) =>
      brightness == Brightness.light ? textPrimary : textPrimaryDark;

  /// Convenience: returns the right text-secondary for the given brightness.
  static Color textSecondaryFor(Brightness brightness) =>
      brightness == Brightness.light ? textSecondary : textSecondaryDark;
}
