// lib/examples/theme_usage_example.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/theme_models.dart';
import '../providers/optimized_theme_provider.dart';
import '../providers/dynamic_theme_provider.dart';
import '../utils/theme_utils.dart';
import '../utils/theme_validator.dart';

/// Exemple d'utilisation du nouveau système de thèmes
class ThemeUsageExample extends StatelessWidget {
  const ThemeUsageExample({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exemple - Nouveau Système de Thèmes'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBasicUsageExample(context),
            const SizedBox(height: 32),
            _buildAdvancedUsageExample(context),
            const SizedBox(height: 32),
            _buildDynamicThemeExample(context),
            const SizedBox(height: 32),
            _buildValidationExample(context),
            const SizedBox(height: 32),
            _buildUtilitiesExample(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBasicUsageExample(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '1. Utilisation Basique',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text(
              'Remplacement simple du provider existant :',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.grey[100],
              child: const Text(
                '''
// main.dart - AVANT
ChangeNotifierProvider(
  create: (_) => ThemeProvider(),
  child: const MyApp(),
)

// main.dart - APRÈS
ChangeNotifierProvider(
  create: (_) => OptimizedThemeProvider(),
  child: const MyApp(),
)

// Dans les écrans - AUCUN CHANGEMENT !
final themeProvider = Provider.of<OptimizedThemeProvider>(context);
final theme = themeProvider.themeData;
                ''',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvancedUsageExample(BuildContext context) {
    final themeProvider = Provider.of<OptimizedThemeProvider>(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '2. Utilisation Avancée',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text('Nouvelles fonctionnalités disponibles :'),
            const SizedBox(height: 12),

            // Boutons d'exemple
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reset to Default'),
                  onPressed: () => themeProvider.resetToDefault(),
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.info),
                  label: const Text('Theme Info'),
                  onPressed: () => _showThemeInfo(context, themeProvider),
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save),
                  label: const Text('Export Config'),
                  onPressed: () => _exportThemeConfig(context, themeProvider),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.blue[50],
              child: const Text(
                '''
// Accès aux nouvelles fonctionnalités
final themeProvider = Provider.of<OptimizedThemeProvider>(context);

// Métadonnées du thème actuel
final metadata = themeProvider.getThemeMetadata(ThemeType.blue);

// Rapport d'accessibilité
final accessibilityReport = themeProvider.checkCurrentThemeAccessibility();

// Export/Import de configuration
final config = themeProvider.exportThemeConfiguration();
await themeProvider.importThemeConfiguration(config);
                ''',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicThemeExample(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '3. Thèmes Dynamiques',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text('Thèmes qui s\'adaptent automatiquement :'),
            const SizedBox(height: 12),

            Consumer<DynamicThemeProvider>(
              builder: (context, dynamicProvider, child) {
                return Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Adaptation temporelle'),
                      subtitle: const Text('Change selon l\'heure de la journée'),
                      value: dynamicProvider.isTimeBased,
                      onChanged: (value) => dynamicProvider.isTimeBased = value,
                    ),
                    SwitchListTile(
                      title: const Text('Adaptation géographique'),
                      subtitle: const Text('Change selon la saison/localisation'),
                      value: dynamicProvider.isLocationBased,
                      onChanged: (value) => dynamicProvider.isLocationBased = value,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.wb_sunny),
                      label: const Text('Appliquer thème saisonnier'),
                      onPressed: () => dynamicProvider.applySeasonalTheme(),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.green[50],
              child: const Text(
                '''
// Utilisation des thèmes dynamiques
final dynamicProvider = Provider.of<DynamicThemeProvider>(context);

// Thème adapté au contexte
final adaptiveTheme = dynamicProvider.getAdaptiveTheme(context);

// Informations sur l'adaptation
final adaptationInfo = dynamicProvider.getAdaptationInfo();

// Thème saisonnier recommandé
final seasonalTheme = dynamicProvider.getRecommendedSeasonalTheme();
                ''',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidationExample(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '4. Validation Automatique',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text('Le système valide automatiquement :'),
            const SizedBox(height: 12),

            // Liste des validations
            _buildValidationItem(
              'Combinaisons thème-rôle',
              'Vérifie que chaque thème est disponible pour le bon rôle',
            ),
            _buildValidationItem(
              'Contraste des couleurs',
              'Respecte les normes WCAG pour l\'accessibilité',
            ),
            _buildValidationItem(
              'Cohérence des données',
              'Valide la structure des définitions de thèmes',
            ),

            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.verified),
              label: const Text('Tester la validation'),
              onPressed: () => _runValidationTests(context),
            ),

            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.orange[50],
              child: const Text(
                '''
// Exemples de validation
// 1. Validation d'une combinaison
bool isValid = ThemeValidator.isValidThemeCombination(
  ThemeType.violet, UserRole.bailleur
);

// 2. Validation d'une définition de thème
List<String> errors = ThemeValidator.validateThemeDefinition(theme);

// 3. Validation d'accessibilité
AccessibilityReport report = ThemeUtils.checkAccessibility(theme);
                ''',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUtilitiesExample(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '5. Utilitaires de Gestion',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            const Text('Outils pratiques pour la gestion des thèmes :'),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildUtilityButton(
                  'Générer Palette',
                  Icons.palette,
                  () => _generateColorPalette(context),
                ),
                _buildUtilityButton(
                  'Calculer Contraste',
                  Icons.visibility,
                  () => _calculateContrast(context),
                ),
                _buildUtilityButton(
                  'Trier Thèmes',
                  Icons.sort,
                  () => _sortThemes(context),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.purple[50],
              child: const Text(
                '''
// Utilitaires pratiques
// 1. Générer une palette de couleurs
ColorPalette palette = ThemeUtils.generatePalette(Colors.blue);

// 2. Calculer le contraste optimal
Color contrastColor = ThemeUtils.getOptimalContrastColor(Colors.blue);

// 3. Trier les thèmes par priorité
List<ThemeType> sorted = ThemeUtils.sortThemesByPriority(
  themes, UserRole.bailleur
);

// 4. Vérifier l'accessibilité
bool hasGoodContrast = ThemeUtils.hasGoodContrast(
  Colors.white, Colors.blue
);
                ''',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidationItem(String title, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(description, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUtilityButton(String label, IconData icon, VoidCallback onPressed) {
    return ElevatedButton.icon(
      icon: Icon(icon, size: 16),
      label: Text(label),
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }

  // === MÉTHODES D'ACTION ===

  void _showThemeInfo(BuildContext context, OptimizedThemeProvider provider) {
    final metadata = provider.getThemeMetadata(provider.availableThemes[provider.currentThemeIndex]);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Informations du Thème'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nom: ${metadata.displayName}'),
            Text('Catégorie: ${metadata.category}'),
            Text('Description: ${metadata.description}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _exportThemeConfig(BuildContext context, OptimizedThemeProvider provider) {
    final config = provider.exportThemeConfiguration();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Configuration Exportée'),
        content: SingleChildScrollView(
          child: Text(
            config.toString(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _runValidationTests(BuildContext context) {
    // Exemples de tests de validation
    final testResults = <String>[];

    // Test 1: Combinaisons valides
    final isValidBailleur = ThemeValidator.isValidThemeCombination(
      ThemeType.violet, UserRole.bailleur
    );
    testResults.add('Violet pour Bailleur: ${isValidBailleur ? '✓' : '✗'}');

    final isValidLocataire = ThemeValidator.isValidThemeCombination(
      ThemeType.blue, UserRole.locataire
    );
    testResults.add('Bleu pour Locataire: ${isValidLocataire ? '✓' : '✗'}');

    // Test 2: Thèmes par défaut
    final defaultBailleur = ThemeValidator.getDefaultThemeForRole(UserRole.bailleur);
    testResults.add('Thème par défaut Bailleur: $defaultBailleur');

    final defaultLocataire = ThemeValidator.getDefaultThemeForRole(UserRole.locataire);
    testResults.add('Thème par défaut Locataire: $defaultLocataire');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Résultats des Tests'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: testResults.map((result) => Text('• $result')).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _generateColorPalette(BuildContext context) {
    final palette = ThemeUtils.generatePalette(Colors.blue);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Palette Générée'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildColorPreview('Primaire', palette.primary),
            _buildColorPreview('Secondaire', palette.secondary),
            _buildColorPreview('Accent', palette.accent),
            _buildColorPreview('Clair', palette.light),
            _buildColorPreview('Sombre', palette.dark),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _calculateContrast(BuildContext context) {
    final hasGoodContrast = ThemeUtils.hasGoodContrast(Colors.white, Colors.blue);
    final contrastRatio = ThemeUtils.calculateContrastRatio(Colors.white, Colors.blue);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Analyse du Contraste'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ratio de contraste: ${contrastRatio.toStringAsFixed(2)}'),
            Text('Contraste acceptable: ${hasGoodContrast ? 'Oui' : 'Non'}'),
            const SizedBox(height: 12),
            Container(
              width: 100,
              height: 50,
              color: Colors.blue,
              child: const Center(
                child: Text(
                  'Texte',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _sortThemes(BuildContext context) {
    final themes = [
      ThemeType.green,
      ThemeType.violet,
      ThemeType.dark,
      ThemeType.blue,
    ];

    final sortedForBailleur = ThemeUtils.sortThemesByPriority(themes, UserRole.bailleur);
    final sortedForLocataire = ThemeUtils.sortThemesByPriority(themes, UserRole.locataire);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thèmes Tries'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Pour les Bailleurs:', style: TextStyle(fontWeight: FontWeight.bold)),
            ...sortedForBailleur.map((theme) => Text('• $theme')),
            const SizedBox(height: 12),
            const Text('Pour les Locataires:', style: TextStyle(fontWeight: FontWeight.bold)),
            ...sortedForLocataire.map((theme) => Text('• $theme')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorPreview(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            color: color,
            margin: const EdgeInsets.only(right: 12),
          ),
          Text(label),
          const Spacer(),
          Text(color.toString().substring(6, 16)),
        ],
      ),
    );
  }
}