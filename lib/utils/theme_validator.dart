// lib/utils/theme_validator.dart

import 'package:flutter/material.dart';
import '../models/theme_models.dart';

/// Utilitaire de validation pour les thèmes
/// Garantit la cohérence et la validité des combinaisons thème-rôle

class ThemeValidator {
  /// Thèmes disponibles par rôle
  static const Map<UserRole, List<ThemeType>> _availableThemesByRole = {
    UserRole.bailleur: [
      ThemeType.violet,
      ThemeType.dark,
      ThemeType.orange,
      ThemeType.green,
      ThemeType.purpleGreen,
      ThemeType.purpleBlue,
    ],
    UserRole.locataire: [
      ThemeType.blue,
      ThemeType.dark,
      ThemeType.violet,
      ThemeType.orange,
      ThemeType.green,
      ThemeType.greenBlue,
      ThemeType.yellowOrange,
      ThemeType.greenYellow,
    ],
  };

  /// Thèmes par défaut par rôle
  static const Map<UserRole, ThemeType> _defaultThemes = {
    UserRole.bailleur: ThemeType.violet,
    UserRole.locataire: ThemeType.blue,
  };

  /// Valide si une combinaison thème-rôle est autorisée
  static bool isValidThemeCombination(ThemeType themeType, UserRole userRole) {
    final availableThemes = _availableThemesByRole[userRole];
    return availableThemes?.contains(themeType) ?? false;
  }

  /// Valide si un thème est disponible pour un rôle
  static bool isThemeAvailableForRole(ThemeType themeType, UserRole userRole) {
    return isValidThemeCombination(themeType, userRole);
  }

  /// Obtient le thème par défaut pour un rôle
  static ThemeType getDefaultThemeForRole(UserRole userRole) {
    return _defaultThemes[userRole] ?? ThemeType.blue;
  }

  /// Obtient tous les thèmes disponibles pour un rôle
  static List<ThemeType> getAvailableThemesForRole(UserRole userRole) {
    return _availableThemesByRole[userRole] ?? [];
  }

  /// Valide les propriétés d'une définition de thème
  static List<String> validateThemeDefinition(AppThemeDefinition theme) {
    final errors = <String>[];

    // Validation des couleurs
    if (theme.primaryColor == Colors.transparent) {
      errors.add('La couleur primaire ne peut pas être transparente');
    }

    if (theme.onPrimaryColor == Colors.transparent) {
      errors.add('La couleur onPrimary ne peut pas être transparente');
    }

    // Validation du contraste pour l'accessibilité
    if (!_hasGoodContrast(theme.primaryColor, theme.onPrimaryColor)) {
      errors.add('Contraste insuffisant entre primaryColor et onPrimaryColor');
    }

    if (!_hasGoodContrast(theme.surfaceColor, theme.onSurfaceColor)) {
      errors.add('Contraste insuffisant entre surfaceColor et onSurfaceColor');
    }

    // Validation du nom
    if (theme.name.isEmpty) {
      errors.add('Le nom du thème ne peut pas être vide');
    }

    if (theme.name.length > 50) {
      errors.add('Le nom du thème ne peut pas dépasser 50 caractères');
    }

    return errors;
  }

  /// Vérifie si deux couleurs ont un contraste suffisant (WCAG AA)
  static bool _hasGoodContrast(Color color1, Color color2) {
    final luminance1 = color1.computeLuminance();
    final luminance2 = color2.computeLuminance();

    final brighter = luminance1 > luminance2 ? luminance1 : luminance2;
    final darker = luminance1 > luminance2 ? luminance2 : luminance1;

    final contrast = (brighter + 0.05) / (darker + 0.05);

    // Seuil WCAG AA pour le texte normal
    return contrast >= 4.5;
  }

  /// Valide une liste de thèmes pour un rôle
  static ValidationResult validateThemeList(
    List<ThemeType> themes,
    UserRole role,
  ) {
    final errors = <String>[];
    final warnings = <String>[];

    if (themes.isEmpty) {
      errors.add('La liste des thèmes ne peut pas être vide');
      return ValidationResult(errors: errors, warnings: warnings);
    }

    // Vérifier qu'il y a au moins un thème par défaut
    final hasDefaultTheme = themes.contains(getDefaultThemeForRole(role));
    if (!hasDefaultTheme) {
      warnings.add('Aucun thème par défaut trouvé pour le rôle $role');
    }

    // Vérifier les thèmes invalides
    for (final theme in themes) {
      if (!isValidThemeCombination(theme, role)) {
        errors.add('Le thème $theme n\'est pas valide pour le rôle $role');
      }
    }

    // Vérifier les doublons
    final uniqueThemes = themes.toSet();
    if (uniqueThemes.length != themes.length) {
      errors.add('La liste contient des thèmes en double');
    }

    return ValidationResult(errors: errors, warnings: warnings);
  }

  /// Valide une configuration de thème
  static ValidationResult validateThemeConfig(ThemeConfig config) {
    final errors = <String>[];
    final warnings = <String>[];

    if (!isValidThemeCombination(config.type, config.role)) {
      errors.add(
        'La combinaison thème ${config.type} et rôle ${config.role} n\'est pas valide',
      );
    }

    if (config.displayName.isEmpty) {
      errors.add('Le nom d\'affichage ne peut pas être vide');
    }

    return ValidationResult(errors: errors, warnings: warnings);
  }
}

/// Résultat de validation
class ValidationResult {
  final List<String> errors;
  final List<String> warnings;

  const ValidationResult({
    required this.errors,
    required this.warnings,
  });

  bool get isValid => errors.isEmpty;
  bool get hasWarnings => warnings.isNotEmpty;
  bool get hasErrors => errors.isNotEmpty;

  @override
  String toString() {
    final buffer = StringBuffer();

    if (hasErrors) {
      buffer.writeln('Erreurs:');
      for (final error in errors) {
        buffer.writeln('  - $error');
      }
    }

    if (hasWarnings) {
      buffer.writeln('Avertissements:');
      for (final warning in warnings) {
        buffer.writeln('  - $warning');
      }
    }

    return buffer.toString();
  }
}