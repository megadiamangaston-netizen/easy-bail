// lib/providers/dynamic_theme_provider.dart

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'optimized_theme_provider.dart';
import '../models/theme_models.dart';
import '../utils/theme_utils.dart';
import '../utils/theme_validator.dart';
import '../constants/theme_colors.dart';

/// Provider de thèmes dynamiques qui s'adapte au contexte
class DynamicThemeProvider extends OptimizedThemeProvider {
  // État pour les adaptations dynamiques
  DateTime? _lastContextCheck;
  ThemeType? _adaptiveThemeType;
  bool _isLocationBased = false;
  bool _isTimeBased = true;

  // Seuils pour l'adaptation
  static const int _morningStart = 6;
  static const int _dayStart = 12;
  static const int _eveningStart = 18;
  static const int _nightStart = 22;

  DynamicThemeProvider() {
    _initializeDynamicFeatures();
  }

  Future<void> _initializeDynamicFeatures() async {
    await _checkLocationPermission();
    _startPeriodicUpdates();
  }

  // === THÈMES ADAPTATIFS ===

  /// Obtient un thème adapté au contexte actuel
  ThemeData getAdaptiveTheme(BuildContext context) {
    final now = DateTime.now();
    final mediaQuery = MediaQuery.of(context);

    // Vérifier si on doit recalculer
    if (_shouldRecalculateContext(now)) {
      _adaptiveThemeType = _calculateAdaptiveTheme(
        now: now,
        brightness: mediaQuery.platformBrightness,
        context: context,
      );
      _lastContextCheck = now;
    }

    // Si on a un thème adaptatif, l'utiliser
    if (_adaptiveThemeType != null) {
      final adaptiveDefinition = _getAdaptiveThemeDefinition(_adaptiveThemeType!);
      if (adaptiveDefinition != null) {
        return adaptiveDefinition.toThemeData();
      }
    }

    // Sinon, retourner le thème normal
    return themeData;
  }

  /// Calcule le thème adaptatif selon le contexte
  ThemeType _calculateAdaptiveTheme({
    required DateTime now,
    required Brightness brightness,
    required BuildContext context,
  }) {
    // Adaptation basée sur l'heure
    if (_isTimeBased) {
      final hour = now.hour;
      final timeBasedTheme = _getTimeBasedTheme(hour);

      // Si c'est la nuit et que le système est en mode sombre, privilégier le thème sombre
      if (hour >= _nightStart || hour < _morningStart) {
        if (brightness == Brightness.dark) {
          return ThemeType.dark;
        }
      }

      return timeBasedTheme;
    }

    // Adaptation basée sur la luminosité système
    if (brightness == Brightness.dark) {
      return ThemeType.dark;
    }

    // Adaptation basée sur la localisation (si activée)
    if (_isLocationBased) {
      return _getLocationBasedTheme(now);
    }

    // Par défaut, retourner le thème actuel
    return _getCurrentThemeType();
  }

  /// Obtient un thème basé sur l'heure
  ThemeType _getTimeBasedTheme(int hour) {
    if (hour >= _morningStart && hour < _dayStart) {
      // Matinée - thème frais et énergique
      return ThemeType.greenBlue;
    } else if (hour >= _dayStart && hour < _eveningStart) {
      // Journée - thème professionnel
      return _getCurrentThemeType(); // Garder le thème choisi par l'utilisateur
    } else if (hour >= _eveningStart && hour < _nightStart) {
      // Soirée - thème plus chaud
      return ThemeType.yellowOrange;
    } else {
      // Nuit - thème sombre
      return ThemeType.dark;
    }
  }

  /// Obtient le type de thème actuel (méthode helper)
  ThemeType _getCurrentThemeType() {
    if (isDarkMode) return ThemeType.dark;

    final role = _getCurrentUserRoleEnum();
    final availableThemes = ThemeValidator.getAvailableThemesForRole(role);
    final index = role == UserRole.bailleur ? _getBailleurThemeIndex() : _getLocataireThemeIndex();

    if (index >= 0 && index < availableThemes.length) {
      return availableThemes[index];
    }

    return ThemeValidator.getDefaultThemeForRole(role);
  }

  /// Obtient le rôle utilisateur actuel (méthode helper)
  UserRole _getCurrentUserRoleEnum() {
    return _getCurrentUserRole() == 'bailleur' ? UserRole.bailleur : UserRole.locataire;
  }

  /// Méthodes helper pour accéder aux propriétés de la classe parente
  String _getCurrentUserRole() {
    // Utilise une valeur par défaut pour la démonstration
    // Dans un vrai scénario, cette valeur viendrait de l'état de l'application
    return 'locataire';
  }

  int _getBailleurThemeIndex() {
    // Retourne l'index du thème actuel pour les bailleurs
    // Utilise une valeur par défaut pour la démonstration
    return 0;
  }

  int _getLocataireThemeIndex() {
    // Retourne l'index du thème actuel pour les locataires
    // Utilise une valeur par défaut pour la démonstration
    return 0;
  }

  /// Obtient un thème basé sur la localisation (simulé pour l'instant)
  ThemeType _getLocationBasedTheme(DateTime now) {
    // Ici on pourrait utiliser la vraie localisation
    // Pour l'instant, on simule avec la saison
    final month = now.month;

    if (month >= 3 && month <= 5) {
      // Printemps - thème floral
      return ThemeType.green;
    } else if (month >= 6 && month <= 8) {
      // Été - thème ensoleillé
      return ThemeType.yellowOrange;
    } else if (month >= 9 && month <= 11) {
      // Automne - thème chaleureux
      return ThemeType.orange;
    } else {
      // Hiver - thème froid
      return ThemeType.blue;
    }
  }

  /// Crée une définition de thème adaptative
  AppThemeDefinition? _getAdaptiveThemeDefinition(ThemeType type) {
    // Créer une définition de base selon le type
    AppThemeDefinition? baseDefinition = _createBaseThemeDefinition(type);
    if (baseDefinition == null) return null;

    // Ajustements pour l'adaptation
    return baseDefinition.copyWith(
      // Ajuster légèrement les couleurs selon le contexte
      primaryColor: _adjustColorForContext(baseDefinition.primaryColor),
      secondaryColor: _adjustColorForContext(baseDefinition.secondaryColor),
    );
  }

  /// Crée une définition de thème de base selon le type
  AppThemeDefinition? _createBaseThemeDefinition(ThemeType type) {
    switch (type) {
      case ThemeType.violet:
        return AppThemeDefinition(
          type: ThemeType.violet,
          name: 'Violet',
          description: 'Thème violet professionnel',
          primaryColor: ThemeColors.violetPrimary,
          secondaryColor: ThemeColors.violetSecondary,
          backgroundColor: ThemeColors.lightBackground,
          surfaceColor: ThemeColors.lightSurface,
          onPrimaryColor: ThemeColors.darkTextPrimary,
          onSecondaryColor: ThemeColors.darkTextPrimary,
          onSurfaceColor: ThemeColors.lightTextPrimary,
          gradient: LinearGradient(
            colors: [ThemeColors.violetPrimary, ThemeColors.violetSecondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      case ThemeType.blue:
        return AppThemeDefinition(
          type: ThemeType.blue,
          name: 'Bleu',
          description: 'Thème bleu rafraîchissant',
          primaryColor: ThemeColors.bluePrimary,
          secondaryColor: ThemeColors.blueSecondary,
          backgroundColor: ThemeColors.lightBackground,
          surfaceColor: ThemeColors.lightSurface,
          onPrimaryColor: ThemeColors.darkTextPrimary,
          onSecondaryColor: ThemeColors.darkTextPrimary,
          onSurfaceColor: ThemeColors.lightTextPrimary,
          gradient: LinearGradient(
            colors: [ThemeColors.bluePrimary, ThemeColors.blueSecondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      case ThemeType.dark:
        return AppThemeDefinition(
          type: ThemeType.dark,
          name: 'Sombre',
          description: 'Thème sombre élégant',
          primaryColor: ThemeColors.darkSurface,
          secondaryColor: ThemeColors.bluePrimary,
          backgroundColor: ThemeColors.darkBackground,
          surfaceColor: ThemeColors.darkSurface,
          onPrimaryColor: ThemeColors.darkTextPrimary,
          onSecondaryColor: ThemeColors.darkTextPrimary,
          onSurfaceColor: ThemeColors.darkTextPrimary,
          brightness: Brightness.dark,
        );

      case ThemeType.greenBlue:
        return AppThemeDefinition(
          type: ThemeType.greenBlue,
          name: 'Vert-Bleu',
          description: 'Combinaison harmonieuse',
          primaryColor: ThemeColors.greenPrimary,
          secondaryColor: ThemeColors.bluePrimary,
          backgroundColor: ThemeColors.lightBackground,
          surfaceColor: ThemeColors.lightSurface,
          onPrimaryColor: ThemeColors.darkTextPrimary,
          onSecondaryColor: ThemeColors.darkTextPrimary,
          onSurfaceColor: ThemeColors.lightTextPrimary,
          gradient: LinearGradient(
            colors: [ThemeColors.greenPrimary, ThemeColors.bluePrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      case ThemeType.yellowOrange:
        return AppThemeDefinition(
          type: ThemeType.yellowOrange,
          name: 'Jaune-Orange',
          description: 'Mélange ensoleillé',
          primaryColor: ThemeColors.yellowPrimary,
          secondaryColor: ThemeColors.orangePrimary,
          backgroundColor: ThemeColors.lightBackground,
          surfaceColor: ThemeColors.lightSurface,
          onPrimaryColor: ThemeColors.darkTextPrimary,
          onSecondaryColor: ThemeColors.darkTextPrimary,
          onSurfaceColor: ThemeColors.lightTextPrimary,
          gradient: LinearGradient(
            colors: [ThemeColors.yellowPrimary, ThemeColors.orangePrimary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      default:
        return null;
    }
  }

  /// Ajuste une couleur selon le contexte
  Color _adjustColorForContext(Color color) {
    final now = DateTime.now();
    final hour = now.hour;

    // Ajustements subtils selon l'heure
    if (hour >= _eveningStart && hour < _nightStart) {
      // Soirée - couleurs plus chaudes
      return ThemeUtils.adjustBrightness(color, 1.1);
    } else if (hour >= _nightStart || hour < _morningStart) {
      // Nuit - couleurs plus sombres
      return ThemeUtils.adjustBrightness(color, 0.9);
    }

    return color;
  }

  // === GESTION DES PERMISSIONS ===

  Future<void> _checkLocationPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      _isLocationBased = permission == LocationPermission.always ||
                         permission == LocationPermission.whileInUse;
    } catch (e) {
      _isLocationBased = false;
      debugPrint('Erreur lors de la vérification des permissions de localisation: $e');
    }
  }

  Future<void> requestLocationPermission() async {
    try {
      final permission = await Geolocator.requestPermission();
      _isLocationBased = permission == LocationPermission.always ||
                         permission == LocationPermission.whileInUse;
      notifyListeners();
    } catch (e) {
      debugPrint('Erreur lors de la demande de permission de localisation: $e');
    }
  }

  // === MISES À JOUR PÉRIODIQUES ===

  void _startPeriodicUpdates() {
    // Mettre à jour le contexte toutes les 15 minutes
    Future.delayed(const Duration(minutes: 15), () {
      if (_isTimeBased || _isLocationBased) {
        _invalidateAdaptiveCache();
        notifyListeners();
      }
      _startPeriodicUpdates();
    });
  }

  // === GETTERS ET SETTERS ===

  bool get isTimeBased => _isTimeBased;
  bool get isLocationBased => _isLocationBased;
  ThemeType? get adaptiveThemeType => _adaptiveThemeType;

  set isTimeBased(bool value) {
    if (_isTimeBased != value) {
      _isTimeBased = value;
      _invalidateAdaptiveCache();
      notifyListeners();
    }
  }

  set isLocationBased(bool value) {
    if (_isLocationBased != value) {
      _isLocationBased = value;
      if (value) {
        _checkLocationPermission();
      }
      _invalidateAdaptiveCache();
      notifyListeners();
    }
  }

  // === MÉTHODES UTILITAIRES ===

  bool _shouldRecalculateContext(DateTime now) {
    if (_lastContextCheck == null) return true;

    // Recalculer toutes les heures pour l'adaptation temporelle
    final difference = now.difference(_lastContextCheck!);
    return difference.inHours >= 1;
  }

  void _invalidateAdaptiveCache() {
    _adaptiveThemeType = null;
    _lastContextCheck = null;
  }

  // === PRÉVISUALISATION ===

  /// Prévisualise un thème adaptatif sans l'appliquer
  ThemeData previewAdaptiveTheme(BuildContext context, ThemeType type) {
    final definition = _getAdaptiveThemeDefinition(type);
    return definition?.toThemeData() ?? themeData;
  }

  /// Obtient des informations sur l'adaptation actuelle
  Map<String, dynamic> getAdaptationInfo() {
    final now = DateTime.now();
    return {
      'current_time': now.toIso8601String(),
      'hour': now.hour,
      'is_time_based': _isTimeBased,
      'is_location_based': _isLocationBased,
      'adaptive_theme': _adaptiveThemeType?.toString(),
      'last_context_check': _lastContextCheck?.toIso8601String(),
      'time_based_theme': _getTimeBasedTheme(now.hour).toString(),
    };
  }

  // === THÈMES SAISONNIERS ===

  /// Applique un thème saisonnier
  Future<void> applySeasonalTheme() async {
    final now = DateTime.now();
    final seasonalTheme = _getLocationBasedTheme(now);

    // Trouver l'index du thème saisonnier dans les thèmes disponibles
    final availableThemes = this.availableThemes;
    final seasonalIndex = availableThemes.indexOf(seasonalTheme);

    if (seasonalIndex != -1) {
      await setTheme(seasonalIndex);
    }
  }

  /// Obtient le thème recommandé pour la saison actuelle
  ThemeType getRecommendedSeasonalTheme() {
    return _getLocationBasedTheme(DateTime.now());
  }

  // === OVERRIDE DES MÉTHODES PARENTES ===

  @override
  Future<void> setTheme(int index) async {
    await super.setTheme(index);
    _invalidateAdaptiveCache(); // Invalider le cache adaptatif
  }

  @override
  Future<void> toggleDarkMode() async {
    await super.toggleDarkMode();
    _invalidateAdaptiveCache(); // Invalider le cache adaptatif
  }

  @override
  Future<void> resetToDefault() async {
    await super.resetToDefault();
    _invalidateAdaptiveCache(); // Invalider le cache adaptatif
  }
}