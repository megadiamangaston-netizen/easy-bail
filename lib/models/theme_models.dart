// lib/models/theme_models.dart

import 'package:flutter/material.dart';

/// Énumération des types de thèmes disponibles
enum ThemeType {
  violet,
  blue,
  orange,
  green,
  dark,
  greenBlue,
  yellowOrange,
  greenYellow,
  purpleGreen,
  purpleBlue,
}

/// Énumération des rôles utilisateur
enum UserRole {
  bailleur,
  locataire,
}

/// Configuration d'un thème
class ThemeConfig {
  final ThemeType type;
  final UserRole role;
  final bool isDefault;
  final String displayName;
  final IconData icon;

  const ThemeConfig({
    required this.type,
    required this.role,
    this.isDefault = false,
    required this.displayName,
    required this.icon,
  });

  /// Vérifie si ce thème est disponible pour un rôle donné
  bool isAvailableForRole(UserRole userRole) {
    return role == userRole || _isSharedTheme();
  }

  /// Les thèmes partagés (comme dark) sont disponibles pour tous les rôles
  bool _isSharedTheme() {
    return type == ThemeType.dark;
  }

  @override
  String toString() => displayName;
}

/// Définition complète d'un thème avec toutes ses propriétés
class AppThemeDefinition {
  final ThemeType type;
  final String name;
  final String description;
  final Color primaryColor;
  final Color secondaryColor;
  final Color backgroundColor;
  final Color surfaceColor;
  final Color onPrimaryColor;
  final Color onSecondaryColor;
  final Color onSurfaceColor;
  final LinearGradient? gradient;
  final Brightness brightness;
  final bool isDefaultForBailleur;
  final bool isDefaultForLocataire;

  const AppThemeDefinition({
    required this.type,
    required this.name,
    required this.description,
    required this.primaryColor,
    required this.secondaryColor,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.onPrimaryColor,
    required this.onSecondaryColor,
    required this.onSurfaceColor,
    this.gradient,
    this.brightness = Brightness.light,
    this.isDefaultForBailleur = false,
    this.isDefaultForLocataire = false,
  });

  /// Convertit cette définition en ThemeData Flutter
  ThemeData toThemeData() {
    return ThemeData(
      brightness: brightness,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: onPrimaryColor),
        titleTextStyle: TextStyle(
          color: onPrimaryColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: onPrimaryColor,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surfaceColor,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
      ),
      cardColor: surfaceColor,
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: onSurfaceColor),
        bodyMedium: TextStyle(color: onSurfaceColor.withOpacity(0.7)),
        titleLarge: TextStyle(color: onSurfaceColor),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: onPrimaryColor,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primaryColor,
        onPrimary: onPrimaryColor,
        secondary: secondaryColor,
        onSecondary: onSecondaryColor,
        error: Colors.red,
        onError: Colors.white,
        surface: surfaceColor,
        onSurface: onSurfaceColor,
        background: backgroundColor,
        onBackground: onSurfaceColor,
      ),
    );
  }

  /// Crée une copie avec des propriétés modifiées
  AppThemeDefinition copyWith({
    ThemeType? type,
    String? name,
    String? description,
    Color? primaryColor,
    Color? secondaryColor,
    Color? backgroundColor,
    Color? surfaceColor,
    Color? onPrimaryColor,
    Color? onSecondaryColor,
    Color? onSurfaceColor,
    LinearGradient? gradient,
    Brightness? brightness,
    bool? isDefaultForBailleur,
    bool? isDefaultForLocataire,
  }) {
    return AppThemeDefinition(
      type: type ?? this.type,
      name: name ?? this.name,
      description: description ?? this.description,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      onPrimaryColor: onPrimaryColor ?? this.onPrimaryColor,
      onSecondaryColor: onSecondaryColor ?? this.onSecondaryColor,
      onSurfaceColor: onSurfaceColor ?? this.onSurfaceColor,
      gradient: gradient ?? this.gradient,
      brightness: brightness ?? this.brightness,
      isDefaultForBailleur: isDefaultForBailleur ?? this.isDefaultForBailleur,
      isDefaultForLocataire: isDefaultForLocataire ?? this.isDefaultForLocataire,
    );
  }
}

/// Métadonnées pour l'affichage des thèmes dans l'interface
class ThemeMetadata {
  final String displayName;
  final String description;
  final IconData icon;
  final String category;

  const ThemeMetadata({
    required this.displayName,
    required this.description,
    required this.icon,
    required this.category,
  });
}