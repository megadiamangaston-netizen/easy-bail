// lib/constants/theme_colors.dart

import 'package:flutter/material.dart';

/// Système centralisé de tokens de couleur pour l'application eBail Intelligent
/// Permet une gestion cohérente des couleurs à travers tous les thèmes

class ThemeColors {
  // === COULEURS PRIMAIRES ===

  // Violet (Bailleur)
  static const Color violetPrimary = Color(0xFF4A00E0);
  static const Color violetSecondary = Color(0xFF8A2BE2);
  static const Color violetAccent = Color(0xFFBA55D3);

  // Bleu (Locataire)
  static const Color bluePrimary = Color(0xFF0078FD);
  static const Color blueSecondary = Color(0xFF00C6FF);
  static const Color blueAccent = Color(0xFF1E90FF);

  // === COULEURS SECONDAIRES ===

  // Orange
  static const Color orangePrimary = Color(0xFFFF8C00);
  static const Color orangeSecondary = Color(0xFFFFA500);
  static const Color orangeAccent = Color(0xFFFFD700);

  // Vert
  static const Color greenPrimary = Color(0xFF2ECC71);
  static const Color greenSecondary = Color(0xFF27AE60);
  static const Color greenAccent = Color(0xFF2ECC71);

  // Jaune
  static const Color yellowPrimary = Color(0xFFFFD700);
  static const Color yellowSecondary = Color(0xFFFFED4E);
  static const Color yellowAccent = Color(0xFFFFF176);

  // === COULEURS NEUTRES ===

  // Fonds clairs
  static const Color lightBackground = Color(0xFFF5F5F5);
  static const Color lightSurface = Colors.white;
  static const Color lightCard = Colors.white;

  // Fonds sombres
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkCard = Color(0xFF1E1E1E);

  // === COULEURS DE TEXTE ===

  // Texte clair
  static const Color lightTextPrimary = Color(0xFF212121);
  static const Color lightTextSecondary = Color(0xFF757575);
  static const Color lightTextHint = Color(0xFFBDBDBD);

  // Texte sombre
  static const Color darkTextPrimary = Colors.white;
  static const Color darkTextSecondary = Color(0xFFB3B3B3);
  static const Color darkTextHint = Color(0xFF757575);

  // === COULEURS DE SURFACE ===

  // Navigation
  static const Color navBarLight = Colors.white;
  static const Color navBarDark = Color(0xFF1E1E1E);

  // Cards et composants
  static const Color cardBorderLight = Color(0xFFE0E0E0);
  static const Color cardBorderDark = Color(0xFF333333);

  // === COULEURS D'ÉTAT ===

  // Succès
  static const Color success = Color(0xFF4CAF50);
  static const Color successLight = Color(0xFF81C784);

  // Erreur
  static const Color error = Color(0xFFF44336);
  static const Color errorLight = Color(0xFFEF5350);

  // Avertissement
  static const Color warning = Color(0xFFFF9800);
  static const Color warningLight = Color(0xFFFFB74D);

  // Information
  static const Color info = Color(0xFF2196F3);
  static const Color infoLight = Color(0xFF64B5F6);

  // === UTILITAIRES ===

  /// Calcule automatiquement la couleur de contraste pour un fond donné
  static Color getContrastColor(Color backgroundColor) {
    // Calcul de la luminance selon la formule WCAG
    final double luminance = backgroundColor.computeLuminance();
    return luminance > 0.5 ? Colors.black : Colors.white;
  }

  /// Vérifie si une couleur est considérée comme sombre
  static bool isDarkColor(Color color) {
    return color.computeLuminance() < 0.5;
  }

  /// Ajuste l'opacité d'une couleur
  static Color withOpacity(Color color, double opacity) {
    return color.withOpacity(opacity);
  }
}