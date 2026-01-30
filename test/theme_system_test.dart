// test/theme_system_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:e_bail_intelligent/constants/theme_colors.dart';
import 'package:e_bail_intelligent/models/theme_models.dart';
import 'package:e_bail_intelligent/utils/theme_validator.dart';
import 'package:e_bail_intelligent/utils/theme_utils.dart';
import 'package:e_bail_intelligent/providers/optimized_theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeColors Tests', () {
    test('should have valid primary colors', () {
      expect(ThemeColors.violetPrimary, isNotNull);
      expect(ThemeColors.bluePrimary, isNotNull);
      expect(ThemeColors.violetPrimary.alpha, greaterThan(0));
      expect(ThemeColors.bluePrimary.alpha, greaterThan(0));
    });

    test('should calculate contrast correctly', () {
      final lightColor = Colors.white;
      final darkColor = Colors.black;

      final contrast = ThemeColors.getContrastColor(lightColor);
      expect(contrast, equals(Colors.black));

      final contrast2 = ThemeColors.getContrastColor(darkColor);
      expect(contrast2, equals(Colors.white));
    });

    test('should detect dark colors correctly', () {
      expect(ThemeColors.isDarkColor(Colors.black), isTrue);
      expect(ThemeColors.isDarkColor(Colors.white), isFalse);
      expect(ThemeColors.isDarkColor(ThemeColors.violetPrimary), isTrue);
    });
  });

  group('ThemeValidator Tests', () {
    test('should validate theme combinations correctly', () {
      expect(
        ThemeValidator.isValidThemeCombination(
          ThemeType.violet,
          UserRole.bailleur,
        ),
        isTrue,
      );
      expect(
        ThemeValidator.isValidThemeCombination(
          ThemeType.blue,
          UserRole.locataire,
        ),
        isTrue,
      );
      expect(
        ThemeValidator.isValidThemeCombination(
          ThemeType.violet,
          UserRole.locataire,
        ),
        isTrue, // Thème partagé
      );
    });

    test('should return correct default themes', () {
      expect(
        ThemeValidator.getDefaultThemeForRole(UserRole.bailleur),
        equals(ThemeType.violet),
      );
      expect(
        ThemeValidator.getDefaultThemeForRole(UserRole.locataire),
        equals(ThemeType.blue),
      );
    });

    test('should return available themes for each role', () {
      final bailleurThemes = ThemeValidator.getAvailableThemesForRole(
        UserRole.bailleur,
      );
      final locataireThemes = ThemeValidator.getAvailableThemesForRole(
        UserRole.locataire,
      );

      expect(bailleurThemes, isNotEmpty);
      expect(locataireThemes, isNotEmpty);
      expect(bailleurThemes.length, greaterThan(locataireThemes.length));
    });

    test('should validate theme definitions', () {
      final validTheme = AppThemeDefinition(
        type: ThemeType.blue,
        name: 'Test Theme',
        description: 'A test theme',
        primaryColor: Colors.blue,
        secondaryColor: Colors.lightBlue,
        backgroundColor: Colors.white,
        surfaceColor: Colors.white,
        onPrimaryColor: Colors.white,
        onSecondaryColor: Colors.white,
        onSurfaceColor: Colors.black,
      );

      final errors = ThemeValidator.validateThemeDefinition(validTheme);
      expect(errors, isEmpty);
    });

    test('should detect invalid theme definitions', () {
      final invalidTheme = AppThemeDefinition(
        type: ThemeType.blue,
        name: '', // Nom vide
        description: 'A test theme',
        primaryColor: Colors.transparent, // Couleur transparente
        secondaryColor: Colors.lightBlue,
        backgroundColor: Colors.white,
        surfaceColor: Colors.white,
        onPrimaryColor: Colors.white,
        onSecondaryColor: Colors.white,
        onSurfaceColor: Colors.black,
      );

      final errors = ThemeValidator.validateThemeDefinition(invalidTheme);
      expect(errors, isNotEmpty);
      expect(errors.length, greaterThanOrEqualTo(2));
    });
  });

  group('ThemeUtils Tests', () {
    test('should return correct display names', () {
      expect(
        ThemeUtils.getThemeDisplayName(ThemeType.violet, UserRole.bailleur),
        equals('Violet (Défaut)'),
      );
      expect(
        ThemeUtils.getThemeDisplayName(ThemeType.blue, UserRole.locataire),
        equals('Bleu (Défaut)'),
      );
      expect(
        ThemeUtils.getThemeDisplayName(ThemeType.violet, UserRole.locataire),
        equals('Violet Bailleur'),
      );
    });

    test('should return correct theme icons', () {
      expect(
        ThemeUtils.getThemeIcon(ThemeType.violet),
        equals(Icons.auto_awesome),
      );
      expect(ThemeUtils.getThemeIcon(ThemeType.blue), equals(Icons.water_drop));
      expect(ThemeUtils.getThemeIcon(ThemeType.dark), equals(Icons.dark_mode));
    });

    test('should return correct theme categories', () {
      expect(ThemeUtils.getThemeCategory(ThemeType.violet), equals('Primaire'));
      expect(ThemeUtils.getThemeCategory(ThemeType.dark), equals('Neutre'));
      expect(
        ThemeUtils.getThemeCategory(ThemeType.greenBlue),
        equals('Combiné'),
      );
    });

    test('should calculate good contrast correctly', () {
      expect(ThemeUtils.hasGoodContrast(Colors.white, Colors.black), isTrue);
      expect(ThemeUtils.hasGoodContrast(Colors.white, Colors.white), isFalse);
    });

    test('should generate color palettes', () {
      final palette = ThemeUtils.generatePalette(Colors.blue);

      expect(palette.primary, equals(Colors.blue));
      expect(palette.secondary, isNotNull);
      expect(palette.accent, isNotNull);
      expect(palette.light, isNotNull);
      expect(palette.dark, isNotNull);
    });

    test('should sort themes by priority', () {
      final themes = [
        ThemeType.green,
        ThemeType.violet,
        ThemeType.dark,
        ThemeType.blue,
      ];

      final sortedForBailleur = ThemeUtils.sortThemesByPriority(
        themes,
        UserRole.bailleur,
      );
      final sortedForLocataire = ThemeUtils.sortThemesByPriority(
        themes,
        UserRole.locataire,
      );

      // Le thème par défaut devrait être en premier
      expect(sortedForBailleur.first, equals(ThemeType.violet));
      expect(sortedForLocataire.first, equals(ThemeType.blue));
    });
  });

  group('OptimizedThemeProvider Tests', () {
    late OptimizedThemeProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      provider = OptimizedThemeProvider();
      // La méthode _initializeProvider() est automatiquement appelée dans le constructeur
      // Attendre un peu pour que l'initialisation async se termine
      await Future.delayed(const Duration(milliseconds: 100));
    });

    test('should initialize with default values', () {
      expect(provider.isDarkMode, isFalse);
      expect(provider.availableThemes, isNotEmpty);
    });

    test('should return valid theme data', () {
      final theme = provider.themeData;
      expect(theme, isNotNull);
      expect(theme.brightness, equals(Brightness.light));
    });

    test('should toggle dark mode correctly', () async {
      final initialDarkMode = provider.isDarkMode;
      await provider.toggleDarkMode();
      expect(provider.isDarkMode, equals(!initialDarkMode));
    });

    test('should set theme correctly', () async {
      final initialIndex = provider.currentThemeIndex;
      await provider.setTheme(1); // Changer vers un autre thème
      expect(provider.currentThemeIndex, isNot(equals(initialIndex)));
    });

    test('should validate theme index bounds', () async {
      await provider.setTheme(-1); // Index invalide
      await provider.setTheme(999); // Index trop grand
      // Ne devrait pas planter
    });

    test('should export and import configuration', () async {
      // Modifier la configuration
      await provider.setTheme(2);
      await provider.toggleDarkMode();

      // Exporter
      final config = provider.exportThemeConfiguration();
      expect(config, isNotNull);
      expect(config.containsKey('is_dark_mode'), isTrue);

      // Créer un nouveau provider et importer
      final newProvider = OptimizedThemeProvider();
      await newProvider.importThemeConfiguration(config);

      // Vérifier que la configuration a été importée
      expect(newProvider.isDarkMode, equals(provider.isDarkMode));
    });

    test('should provide theme metadata', () {
      final metadata = provider.getThemeMetadata(ThemeType.blue);
      expect(metadata.displayName, isNotEmpty);
      expect(metadata.description, isNotEmpty);
      expect(metadata.icon, isNotNull);
    });

    test('should check accessibility', () {
      final report = provider.checkCurrentThemeAccessibility();
      expect(report, isNotNull);
      // Au minimum, on devrait avoir un rapport (même vide)
    });
  });

  group('Integration Tests', () {
    test('should maintain consistency between components', () {
      // Tester que tous les composants utilisent les mêmes tokens de couleur
      final violetTheme = AppThemeDefinition(
        type: ThemeType.violet,
        name: 'Violet',
        description: 'Test',
        primaryColor: ThemeColors.violetPrimary,
        secondaryColor: ThemeColors.violetSecondary,
        backgroundColor: ThemeColors.lightBackground,
        surfaceColor: ThemeColors.lightSurface,
        onPrimaryColor: ThemeColors.darkTextPrimary,
        onSecondaryColor: ThemeColors.darkTextPrimary,
        onSurfaceColor: ThemeColors.lightTextPrimary,
      );

      // Vérifier que les couleurs sont cohérentes
      expect(violetTheme.primaryColor, equals(ThemeColors.violetPrimary));
      expect(violetTheme.onPrimaryColor, equals(ThemeColors.darkTextPrimary));
    });

    test('should validate complete theme workflow', () {
      // Simuler un workflow complet de sélection de thème
      final role = UserRole.locataire;
      final availableThemes = ThemeValidator.getAvailableThemesForRole(role);
      final defaultTheme = ThemeValidator.getDefaultThemeForRole(role);

      expect(availableThemes.contains(defaultTheme), isTrue);

      // Vérifier que chaque thème disponible a des métadonnées
      for (final theme in availableThemes) {
        final metadata = ThemeUtils.getThemeMetadata(theme, role);
        expect(metadata.displayName, isNotEmpty);
        expect(metadata.icon, isNotNull);
      }
    });
  });
}
