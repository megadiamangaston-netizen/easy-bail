// lib/providers/optimized_theme_provider.dart

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../constants/theme_colors.dart';
import '../constants/theme_gradients.dart';
import '../models/theme_models.dart';
import '../utils/theme_validator.dart';
import '../utils/theme_utils.dart';

/// Version optimisée du ThemeProvider avec cache et validation
class OptimizedThemeProvider extends ChangeNotifier {
  // Cache pour éviter les recalculs
  ThemeData? _cachedTheme;
  ThemeType? _lastThemeType;
  UserRole? _lastUserRole;
  bool? _lastDarkMode;

  // État interne
  int _bailleurThemeIndex = 0;
  int _locataireThemeIndex = 0;
  bool _isDarkMode = false;
  String? _currentUserRole = 'locataire';

  // Définitions des thèmes (version optimisée)
  static final Map<ThemeType, AppThemeDefinition> _themeDefinitions = {
    ThemeType.violet: AppThemeDefinition(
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
      gradient: ThemeGradients.bailleurOfficial,
      isDefaultForBailleur: true,
    ),

    ThemeType.blue: AppThemeDefinition(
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
      gradient: ThemeGradients.locataireOfficial,
      isDefaultForLocataire: true,
    ),

    ThemeType.dark: AppThemeDefinition(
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
      gradient: ThemeGradients.darkOfficial,
      brightness: Brightness.dark,
    ),

    ThemeType.orange: AppThemeDefinition(
      type: ThemeType.orange,
      name: 'Orange',
      description: 'Thème orange énergique',
      primaryColor: ThemeColors.orangePrimary,
      secondaryColor: ThemeColors.orangeSecondary,
      backgroundColor: ThemeColors.lightBackground,
      surfaceColor: ThemeColors.lightSurface,
      onPrimaryColor: ThemeColors.darkTextPrimary,
      onSecondaryColor: ThemeColors.darkTextPrimary,
      onSurfaceColor: ThemeColors.lightTextPrimary,
      gradient: ThemeGradients.orangeOfficial,
    ),

    ThemeType.green: AppThemeDefinition(
      type: ThemeType.green,
      name: 'Vert',
      description: 'Thème vert naturel',
      primaryColor: ThemeColors.greenPrimary,
      secondaryColor: ThemeColors.greenSecondary,
      backgroundColor: ThemeColors.lightBackground,
      surfaceColor: ThemeColors.lightSurface,
      onPrimaryColor: ThemeColors.darkTextPrimary,
      onSecondaryColor: ThemeColors.darkTextPrimary,
      onSurfaceColor: ThemeColors.lightTextPrimary,
      gradient: ThemeGradients.greenOfficial,
    ),

    ThemeType.greenBlue: AppThemeDefinition(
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
      gradient: ThemeGradients.greenBlueOfficial,
    ),

    ThemeType.yellowOrange: AppThemeDefinition(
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
      gradient: ThemeGradients.yellowOrangeOfficial,
    ),

    ThemeType.greenYellow: AppThemeDefinition(
      type: ThemeType.greenYellow,
      name: 'Vert-Jaune',
      description: 'Association fraîche',
      primaryColor: ThemeColors.greenPrimary,
      secondaryColor: ThemeColors.yellowPrimary,
      backgroundColor: ThemeColors.lightBackground,
      surfaceColor: ThemeColors.lightSurface,
      onPrimaryColor: ThemeColors.darkTextPrimary,
      onSecondaryColor: ThemeColors.darkTextPrimary,
      onSurfaceColor: ThemeColors.lightTextPrimary,
      gradient: ThemeGradients.greenYellowOfficial,
    ),

    ThemeType.purpleGreen: AppThemeDefinition(
      type: ThemeType.purpleGreen,
      name: 'Violet-Vert',
      description: 'Fusion moderne',
      primaryColor: ThemeColors.violetPrimary,
      secondaryColor: ThemeColors.greenPrimary,
      backgroundColor: ThemeColors.lightBackground,
      surfaceColor: ThemeColors.lightSurface,
      onPrimaryColor: ThemeColors.darkTextPrimary,
      onSecondaryColor: ThemeColors.darkTextPrimary,
      onSurfaceColor: ThemeColors.lightTextPrimary,
      gradient: ThemeGradients.purpleGreenOfficial,
    ),

    ThemeType.purpleBlue: AppThemeDefinition(
      type: ThemeType.purpleBlue,
      name: 'Violet-Bleu',
      description: 'Mélange sophistiqué',
      primaryColor: ThemeColors.violetPrimary,
      secondaryColor: ThemeColors.bluePrimary,
      backgroundColor: ThemeColors.lightBackground,
      surfaceColor: ThemeColors.lightSurface,
      onPrimaryColor: ThemeColors.darkTextPrimary,
      onSecondaryColor: ThemeColors.darkTextPrimary,
      onSurfaceColor: ThemeColors.lightTextPrimary,
      gradient: ThemeGradients.purpleBlueOfficial,
    ),
  };

  OptimizedThemeProvider() {
    _initializeProvider();
  }

  Future<void> _initializeProvider() async {
    await _loadThemes();
    await _getCurrentUserRole();
  }

  // === GETTERS ===

  ThemeData get themeData {
    final currentRole = _getCurrentUserRoleEnum();
    final currentThemeType = _getCurrentThemeType();

    // Utiliser le cache si possible
    if (_cachedTheme != null &&
        _lastThemeType == currentThemeType &&
        _lastUserRole == currentRole &&
        _lastDarkMode == _isDarkMode) {
      return _cachedTheme!;
    }

    // Générer le nouveau thème
    final themeDefinition = _themeDefinitions[currentThemeType];
    if (themeDefinition != null) {
      _cachedTheme = themeDefinition.toThemeData();
      _lastThemeType = currentThemeType;
      _lastUserRole = currentRole;
      _lastDarkMode = _isDarkMode;
    }

    return _cachedTheme ?? _getDefaultTheme();
  }

  bool get isDarkMode => _isDarkMode;

  LinearGradient? get currentGradient {
    final currentThemeType = _getCurrentThemeType();
    return _themeDefinitions[currentThemeType]?.gradient;
  }

  List<ThemeType> get availableThemes {
    final role = _getCurrentUserRoleEnum();
    return ThemeValidator.getAvailableThemesForRole(role);
  }

  int get currentThemeIndex {
    if (_isDarkMode) {
      return availableThemes.indexOf(ThemeType.dark);
    }
    return _currentUserRole == 'bailleur' ? _bailleurThemeIndex : _locataireThemeIndex;
  }

  // === METHODS ===

  Future<void> setTheme(int index) async {
    final role = _getCurrentUserRoleEnum();
    final availableThemes = ThemeValidator.getAvailableThemesForRole(role);

    if (index < 0 || index >= availableThemes.length) {
      debugPrint('Index de thème invalide: $index');
      return;
    }

    final selectedTheme = availableThemes[index];

    // Validation
    if (!ThemeValidator.isValidThemeCombination(selectedTheme, role)) {
      debugPrint('Combinaison thème-rôle invalide: $selectedTheme pour $role');
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    if (role == UserRole.bailleur) {
      _bailleurThemeIndex = index;
      await prefs.setInt('bailleur_theme_index', index);
    } else {
      _locataireThemeIndex = index;
      await prefs.setInt('locataire_theme_index', index);
    }

    // Gérer le mode sombre
    _isDarkMode = selectedTheme == ThemeType.dark;
    await prefs.setBool('is_dark_mode', _isDarkMode);

    // Invalider le cache
    _invalidateCache();

    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', _isDarkMode);

    _invalidateCache();
    notifyListeners();
  }

  Future<void> resetToDefault() async {
    final role = _getCurrentUserRoleEnum();
    final defaultTheme = ThemeValidator.getDefaultThemeForRole(role);
    final availableThemes = ThemeValidator.getAvailableThemesForRole(role);
    final defaultIndex = availableThemes.indexOf(defaultTheme);

    if (defaultIndex != -1) {
      await setTheme(defaultIndex);
    }
  }

  // === PRIVATE METHODS ===

  Future<void> _loadThemes() async {
    final prefs = await SharedPreferences.getInstance();
    _bailleurThemeIndex = prefs.getInt('bailleur_theme_index') ?? 0;
    _locataireThemeIndex = prefs.getInt('locataire_theme_index') ?? 0;
    _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
  }

  Future<void> _getCurrentUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final idTokenResult = await user.getIdTokenResult();
      _currentUserRole = idTokenResult.claims?['role'] as String? ?? 'locataire';
      notifyListeners();
    }
  }

  UserRole _getCurrentUserRoleEnum() {
    return _currentUserRole == 'bailleur' ? UserRole.bailleur : UserRole.locataire;
  }

  ThemeType _getCurrentThemeType() {
    if (_isDarkMode) return ThemeType.dark;

    final role = _getCurrentUserRoleEnum();
    final availableThemes = ThemeValidator.getAvailableThemesForRole(role);
    final index = role == UserRole.bailleur ? _bailleurThemeIndex : _locataireThemeIndex;

    if (index >= 0 && index < availableThemes.length) {
      return availableThemes[index];
    }

    return ThemeValidator.getDefaultThemeForRole(role);
  }

  ThemeData _getDefaultTheme() {
    final defaultTheme = _themeDefinitions[ThemeType.blue];
    return defaultTheme?.toThemeData() ?? ThemeData.light();
  }

  void _invalidateCache() {
    _cachedTheme = null;
    _lastThemeType = null;
    _lastUserRole = null;
    _lastDarkMode = null;
  }

  // === UTILITY METHODS ===

  /// Obtient les métadonnées d'un thème
  ThemeMetadata getThemeMetadata(ThemeType type) {
    final role = _getCurrentUserRoleEnum();
    return ThemeUtils.getThemeMetadata(type, role);
  }

  /// Valide l'accessibilité du thème actuel
  AccessibilityReport checkCurrentThemeAccessibility() {
    final currentThemeType = _getCurrentThemeType();
    final themeDefinition = _themeDefinitions[currentThemeType];

    if (themeDefinition != null) {
      return ThemeUtils.checkAccessibility(themeDefinition);
    }

    return const AccessibilityReport(
      isAccessible: false,
      issues: [],
    );
  }

  /// Exporte la configuration actuelle des thèmes
  Map<String, dynamic> exportThemeConfiguration() {
    return {
      'bailleur_theme_index': _bailleurThemeIndex,
      'locataire_theme_index': _locataireThemeIndex,
      'is_dark_mode': _isDarkMode,
      'current_user_role': _currentUserRole,
      'current_theme_type': _getCurrentThemeType().toString(),
    };
  }

  /// Importe une configuration de thèmes
  Future<void> importThemeConfiguration(Map<String, dynamic> config) async {
    final prefs = await SharedPreferences.getInstance();

    _bailleurThemeIndex = config['bailleur_theme_index'] ?? 0;
    _locataireThemeIndex = config['locataire_theme_index'] ?? 0;
    _isDarkMode = config['is_dark_mode'] ?? false;

    await prefs.setInt('bailleur_theme_index', _bailleurThemeIndex);
    await prefs.setInt('locataire_theme_index', _locataireThemeIndex);
    await prefs.setBool('is_dark_mode', _isDarkMode);

    _invalidateCache();
    notifyListeners();
  }
}