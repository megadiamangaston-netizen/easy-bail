// lib/utils/theme_utils.dart

import 'package:flutter/material.dart';
import '../constants/theme_colors.dart';
import '../models/theme_models.dart';
import '../utils/theme_validator.dart';

/// Utilitaires pour la gestion et la manipulation des thèmes

class ThemeUtils {
  /// Obtient le nom d'affichage d'un thème selon le rôle
  static String getThemeDisplayName(ThemeType type, UserRole role) {
    switch (type) {
      case ThemeType.violet:
        return role == UserRole.bailleur
            ? 'Violet (Défaut)'
            : 'Violet Bailleur';
      case ThemeType.blue:
        return 'Bleu (Défaut)';
      case ThemeType.orange:
        return 'Orange';
      case ThemeType.green:
        return 'Vert';
      case ThemeType.dark:
        return 'Sombre';
      case ThemeType.greenBlue:
        return 'Vert-Bleu';
      case ThemeType.yellowOrange:
        return 'Jaune-Orange';
      case ThemeType.greenYellow:
        return 'Vert-Jaune';
      case ThemeType.purpleGreen:
        return 'Violet-Vert';
      case ThemeType.purpleBlue:
        return 'Violet-Bleu';
    }
  }

  /// Obtient l'icône associée à un thème
  static IconData getThemeIcon(ThemeType type) {
    switch (type) {
      case ThemeType.violet:
        return Icons.auto_awesome;
      case ThemeType.blue:
        return Icons.water_drop;
      case ThemeType.orange:
        return Icons.wb_sunny;
      case ThemeType.green:
        return Icons.eco;
      case ThemeType.dark:
        return Icons.dark_mode;
      case ThemeType.greenBlue:
        return Icons.waves;
      case ThemeType.yellowOrange:
        return Icons.wb_sunny_outlined;
      case ThemeType.greenYellow:
        return Icons.nature;
      case ThemeType.purpleGreen:
        return Icons.spa;
      case ThemeType.purpleBlue:
        return Icons.blur_on;
    }
  }

  /// Obtient la catégorie d'un thème
  static String getThemeCategory(ThemeType type) {
    switch (type) {
      case ThemeType.dark:
        return 'Neutre';
      case ThemeType.violet:
      case ThemeType.blue:
        return 'Primaire';
      case ThemeType.orange:
      case ThemeType.green:
        return 'Secondaire';
      case ThemeType.greenBlue:
      case ThemeType.yellowOrange:
      case ThemeType.greenYellow:
      case ThemeType.purpleGreen:
      case ThemeType.purpleBlue:
        return 'Combiné';
    }
  }

  /// Calcule la couleur de contraste optimale pour un fond
  static Color getOptimalContrastColor(Color backgroundColor) {
    return ThemeColors.getContrastColor(backgroundColor);
  }

  /// Vérifie si une couleur est adaptée pour le texte sur un fond donné
  static bool hasGoodContrast(Color textColor, Color backgroundColor) {
    final contrast = calculateContrastRatio(textColor, backgroundColor);
    return contrast >= 4.5; // WCAG AA standard
  }

  /// Calcule le ratio de contraste entre deux couleurs
  static double calculateContrastRatio(Color color1, Color color2) {
    final lum1 = color1.computeLuminance();
    final lum2 = color2.computeLuminance();

    final brighter = lum1 > lum2 ? lum1 : lum2;
    final darker = lum1 > lum2 ? lum2 : lum1;

    return (brighter + 0.05) / (darker + 0.05);
  }

  /// Ajuste automatiquement la luminosité d'une couleur
  static Color adjustBrightness(Color color, double factor) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness * factor).clamp(0.0, 1.0)).toColor();
  }

  /// Crée une variante plus claire d'une couleur
  static Color lighten(Color color, double amount) {
    return adjustBrightness(color, 1 + amount);
  }

  /// Crée une variante plus sombre d'une couleur
  static Color darken(Color color, double amount) {
    return adjustBrightness(color, 1 - amount);
  }

  /// Génère une palette de couleurs à partir d'une couleur primaire
  static ColorPalette generatePalette(Color primaryColor) {
    return ColorPalette(
      primary: primaryColor,
      secondary: adjustBrightness(primaryColor, 0.8),
      accent: adjustBrightness(primaryColor, 1.2),
      light: lighten(primaryColor, 0.3),
      dark: darken(primaryColor, 0.3),
    );
  }

  /// Obtient les métadonnées complètes d'un thème
  static ThemeMetadata getThemeMetadata(ThemeType type, UserRole role) {
    return ThemeMetadata(
      displayName: getThemeDisplayName(type, role),
      description: _getThemeDescription(type, role),
      icon: getThemeIcon(type),
      category: getThemeCategory(type),
    );
  }

  /// Obtient la description d'un thème
  static String _getThemeDescription(ThemeType type, UserRole role) {
    switch (type) {
      case ThemeType.violet:
        return role == UserRole.bailleur
            ? 'Thème professionnel violet, parfait pour les bailleurs'
            : 'Thème violet élégant avec dégradés subtils';
      case ThemeType.blue:
        return 'Thème bleu rafraîchissant, idéal pour les locataires';
      case ThemeType.orange:
        return 'Thème orange énergique et chaleureux';
      case ThemeType.green:
        return 'Thème vert naturel et apaisant';
      case ThemeType.dark:
        return 'Thème sombre élégant, facile sur les yeux';
      case ThemeType.greenBlue:
        return 'Combinaison harmonieuse de vert et bleu';
      case ThemeType.yellowOrange:
        return 'Mélange ensoleillé de jaune et orange';
      case ThemeType.greenYellow:
        return 'Association fraîche de vert et jaune';
      case ThemeType.purpleGreen:
        return 'Fusion moderne de violet et vert';
      case ThemeType.purpleBlue:
        return 'Mélange sophistiqué de violet et bleu';
    }
  }

  /// Trie les thèmes par popularité/recommandation
  static List<ThemeType> sortThemesByPriority(
    List<ThemeType> themes,
    UserRole role,
  ) {
    final defaultTheme = ThemeValidator.getDefaultThemeForRole(role);

    // Créer une copie de la liste pour éviter les erreurs de modification de liste non modifiable
    final sortedThemes = List<ThemeType>.from(themes);

    sortedThemes.sort((a, b) {
      // Le thème par défaut en premier
      if (a == defaultTheme) return -1;
      if (b == defaultTheme) return 1;

      // Puis par catégorie
      final categoryA = getThemeCategory(a);
      final categoryB = getThemeCategory(b);

      if (categoryA != categoryB) {
        const categoryOrder = ['Primaire', 'Secondaire', 'Combiné', 'Neutre'];
        final indexA = categoryOrder.indexOf(categoryA);
        final indexB = categoryOrder.indexOf(categoryB);
        return indexA.compareTo(indexB);
      }

      // Enfin par ordre alphabétique
      return getThemeDisplayName(a, role).compareTo(getThemeDisplayName(b, role));
    });

    return sortedThemes;
  }

  /// Valide l'accessibilité d'un thème
  static AccessibilityReport checkAccessibility(AppThemeDefinition theme) {
    final issues = <AccessibilityIssue>[];

    // Vérifier le contraste du texte principal
    if (!hasGoodContrast(theme.onPrimaryColor, theme.primaryColor)) {
      issues.add(AccessibilityIssue(
        severity: IssueSeverity.error,
        message: 'Contraste insuffisant pour le texte sur le bouton principal',
        suggestion: 'Augmentez le contraste entre onPrimaryColor et primaryColor',
      ));
    }

    // Vérifier le contraste du texte secondaire
    if (!hasGoodContrast(theme.onSurfaceColor, theme.surfaceColor)) {
      issues.add(AccessibilityIssue(
        severity: IssueSeverity.warning,
        message: 'Contraste faible pour le texte secondaire',
        suggestion: 'Envisagez d\'améliorer le contraste du texte secondaire',
      ));
    }

    return AccessibilityReport(
      isAccessible: issues.where((issue) => issue.severity == IssueSeverity.error).isEmpty,
      issues: issues,
    );
  }
}

/// Palette de couleurs générée automatiquement
class ColorPalette {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color light;
  final Color dark;

  const ColorPalette({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.light,
    required this.dark,
  });
}

/// Rapport d'accessibilité
class AccessibilityReport {
  final bool isAccessible;
  final List<AccessibilityIssue> issues;

  const AccessibilityReport({
    required this.isAccessible,
    required this.issues,
  });
}

/// Problème d'accessibilité
class AccessibilityIssue {
  final IssueSeverity severity;
  final String message;
  final String suggestion;

  const AccessibilityIssue({
    required this.severity,
    required this.message,
    required this.suggestion,
  });
}

/// Sévérité d'un problème d'accessibilité
enum IssueSeverity {
  error,
  warning,
  info,
}