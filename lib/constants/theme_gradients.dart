// lib/constants/theme_gradients.dart

import 'package:flutter/material.dart';

/// Dégradés officiels de l'application eBail Intelligent
/// Ces dégradés sont utilisés dans la welcome screen et dans tout le système de thèmes

class ThemeGradients {
  // === DÉGRADÉS PRINCIPAUX (issus de la welcome screen) ===

  /// Dégradé violet officiel du bouton Bailleur
  static const LinearGradient bailleurOfficial = LinearGradient(
    colors: [
      Color(0xFF8E2DE2), // Violet clair
      Color(0xFF4A00E0), // Violet foncé
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé bleu officiel du bouton Locataire
  static const LinearGradient locataireOfficial = LinearGradient(
    colors: [
      Color(0xFF0078FD), // Bleu clair
      Color(0xFF00C6FF), // Bleu ciel
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === DÉGRADÉS SECONDAIRES ===

  /// Dégradé orange officiel
  static const LinearGradient orangeOfficial = LinearGradient(
    colors: [
      Color(0xFFFFA500), // Orange
      Color(0xFFFF8C00), // Orange foncé
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé vert officiel
  static const LinearGradient greenOfficial = LinearGradient(
    colors: [
      Color(0xFF32CD32), // Vert lime
      Color(0xFF228B22), // Vert forêt
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === DÉGRADÉS COMBINÉS ===

  /// Dégradé vert-bleu officiel
  static const LinearGradient greenBlueOfficial = LinearGradient(
    colors: [
      Color(0xFF32CD32), // Vert lime
      Color(0xFF0078FD), // Bleu
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé jaune-orange officiel
  static const LinearGradient yellowOrangeOfficial = LinearGradient(
    colors: [
      Color(0xFFFFD700), // Jaune doré
      Color(0xFFFF8C00), // Orange
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé vert-jaune officiel
  static const LinearGradient greenYellowOfficial = LinearGradient(
    colors: [
      Color(0xFF32CD32), // Vert lime
      Color(0xFFFFD700), // Jaune doré
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé violet-vert officiel
  static const LinearGradient purpleGreenOfficial = LinearGradient(
    colors: [
      Color(0xFF8E2DE2), // Violet
      Color(0xFF32CD32), // Vert lime
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé violet-bleu officiel
  static const LinearGradient purpleBlueOfficial = LinearGradient(
    colors: [
      Color(0xFF8E2DE2), // Violet
      Color(0xFF0078FD), // Bleu
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === DÉGRADÉS SPÉCIAUX ===

  /// Dégradé sombre officiel
  static const LinearGradient darkOfficial = LinearGradient(
    colors: [
      Color(0xFF2C2C2C), // Gris foncé
      Color(0xFF1A1A1A), // Noir
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé neutre (gris)
  static const LinearGradient neutralOfficial = LinearGradient(
    colors: [
      Color(0xFFE0E0E0), // Gris clair
      Color(0xFFB0B0B0), // Gris moyen
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === UTILITAIRES ===

  /// Obtient le dégradé officiel pour un type de thème
  static LinearGradient getOfficialGradient(String themeType) {
    switch (themeType.toLowerCase()) {
      case 'violet':
      case 'bailleur':
        return bailleurOfficial;
      case 'bleu':
      case 'locataire':
        return locataireOfficial;
      case 'orange':
        return orangeOfficial;
      case 'vert':
        return greenOfficial;
      case 'vert-bleu':
      case 'greenblue':
        return greenBlueOfficial;
      case 'jaune-orange':
      case 'yelloworange':
        return yellowOrangeOfficial;
      case 'vert-jaune':
      case 'greenyellow':
        return greenYellowOfficial;
      case 'violet-vert':
      case 'purplegreen':
        return purpleGreenOfficial;
      case 'violet-bleu':
      case 'purpleblue':
        return purpleBlueOfficial;
      case 'sombre':
      case 'dark':
        return darkOfficial;
      case 'neutre':
      case 'neutral':
        return neutralOfficial;
      default:
        return locataireOfficial; // Défaut
    }
  }

  /// Liste de tous les dégradés officiels
  static const List<LinearGradient> allOfficialGradients = [
    bailleurOfficial,
    locataireOfficial,
    orangeOfficial,
    greenOfficial,
    greenBlueOfficial,
    yellowOrangeOfficial,
    greenYellowOfficial,
    purpleGreenOfficial,
    purpleBlueOfficial,
    darkOfficial,
    neutralOfficial,
  ];

  /// Noms associés aux dégradés officiels
  static const List<String> gradientNames = [
    'Violet Bailleur',
    'Bleu Locataire',
    'Orange',
    'Vert',
    'Vert-Bleu',
    'Jaune-Orange',
    'Vert-Jaune',
    'Violet-Vert',
    'Violet-Bleu',
    'Sombre',
    'Neutre',
  ];

  /// Crée un dégradé avec des couleurs personnalisées
  static LinearGradient createCustomGradient({
    required Color startColor,
    required Color endColor,
    Alignment begin = Alignment.topLeft,
    Alignment end = Alignment.bottomRight,
  }) {
    return LinearGradient(
      colors: [startColor, endColor],
      begin: begin,
      end: end,
    );
  }

  /// Ajuste la luminosité d'un dégradé
  static LinearGradient adjustBrightness(LinearGradient gradient, double factor) {
    final adjustedColors = gradient.colors.map((color) {
      final hsl = HSLColor.fromColor(color);
      return hsl.withLightness((hsl.lightness * factor).clamp(0.0, 1.0)).toColor();
    }).toList();

    return LinearGradient(
      colors: adjustedColors,
      begin: gradient.begin,
      end: gradient.end,
      stops: gradient.stops,
      tileMode: gradient.tileMode,
      transform: gradient.transform,
    );
  }

  /// Inverse les couleurs d'un dégradé
  static LinearGradient reverse(LinearGradient gradient) {
    return LinearGradient(
      colors: gradient.colors.reversed.toList(),
      begin: gradient.end,
      end: gradient.begin,
      stops: gradient.stops?.reversed.toList(),
      tileMode: gradient.tileMode,
      transform: gradient.transform,
    );
  }
}