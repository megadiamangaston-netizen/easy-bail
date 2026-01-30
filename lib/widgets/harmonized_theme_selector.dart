// lib/widgets/harmonized_theme_selector.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/theme_models.dart';
import '../providers/optimized_theme_provider.dart';
import '../utils/theme_utils.dart';
import '../utils/theme_validator.dart';

/// Widget harmonisé pour la sélection de thèmes
/// Combine les forces des deux approches (Bailleur et Locataire)
class HarmonizedThemeSelector extends StatelessWidget {
  final UserRole userRole;
  final bool showAdvancedFeatures;
  final VoidCallback? onThemeChanged;

  const HarmonizedThemeSelector({
    super.key,
    required this.userRole,
    this.showAdvancedFeatures = true,
    this.onThemeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<OptimizedThemeProvider>(
      builder: (context, themeProvider, child) {
        return _buildThemeSelector(context, themeProvider);
      },
    );
  }

  Widget _buildThemeSelector(BuildContext context, OptimizedThemeProvider themeProvider) {
    final availableThemes = ThemeValidator.getAvailableThemesForRole(userRole);
    final sortedThemes = ThemeUtils.sortThemesByPriority(
      availableThemes,
      userRole,
    );

    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      title: _buildTitle(context),
      content: _buildContent(context, themeProvider, sortedThemes),
      actions: _buildActions(context),
    );
  }

  Widget _buildTitle(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.color_lens,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Text(
          'Choisir un thème',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    OptimizedThemeProvider themeProvider,
    List<ThemeType> sortedThemes,
  ) {
    return SizedBox(
      width: double.maxFinite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Mode sombre rapide (pour tous les rôles)
          _buildDarkModeToggle(context, themeProvider),

          const SizedBox(height: 16),
          const Divider(),

          // Liste des thèmes
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: sortedThemes.length,
              itemBuilder: (context, index) {
                final themeType = sortedThemes[index];
                return _buildThemeOption(
                  context,
                  themeProvider,
                  themeType,
                  index,
                );
              },
            ),
          ),

          // Fonctionnalités avancées (optionnel)
          if (showAdvancedFeatures) ...[
            const SizedBox(height: 16),
            const Divider(),
            _buildAdvancedFeatures(context, themeProvider),
          ],
        ],
      ),
    );
  }

  Widget _buildDarkModeToggle(BuildContext context, OptimizedThemeProvider themeProvider) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            themeProvider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              themeProvider.isDarkMode ? 'Mode sombre activé' : 'Mode clair activé',
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            value: themeProvider.isDarkMode,
            onChanged: (value) {
              themeProvider.toggleDarkMode();
              onThemeChanged?.call();
            },
            activeColor: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    OptimizedThemeProvider themeProvider,
    ThemeType themeType,
    int index,
  ) {
    final metadata = ThemeUtils.getThemeMetadata(themeType, userRole);
    final isSelected = themeProvider.currentThemeIndex == index && !themeProvider.isDarkMode;
    final isDefault = ThemeValidator.getDefaultThemeForRole(userRole) == themeType;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outline.withOpacity(0.3),
          width: isSelected ? 2 : 1,
        ),
        color: isSelected
            ? Theme.of(context).colorScheme.primary.withOpacity(0.05)
            : null,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        leading: _buildThemePreview(themeType, metadata),
        title: Row(
          children: [
            Expanded(
              child: Text(
                metadata.displayName,
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
            if (isDefault)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Par défaut',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          metadata.description,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
        trailing: isSelected
            ? Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
                size: 24,
              )
            : Icon(
                Icons.circle_outlined,
                color: Theme.of(context).colorScheme.outline,
                size: 24,
              ),
        onTap: () {
          themeProvider.setTheme(index);
          onThemeChanged?.call();
        },
      ),
    );
  }

  Widget _buildThemePreview(ThemeType themeType, ThemeMetadata metadata) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: _getThemePreviewGradient(themeType),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(
        metadata.icon,
        color: Colors.white,
        size: 24,
      ),
    );
  }

  LinearGradient? _getThemePreviewGradient(ThemeType themeType) {
    // Utilise les gradients du nouveau système
    final definition = _getThemeDefinition(themeType);
    return definition?.gradient;
  }

  AppThemeDefinition? _getThemeDefinition(ThemeType themeType) {
    // Simulation des définitions (dans un vrai système, viendrait du provider)
    switch (themeType) {
      case ThemeType.violet:
        return AppThemeDefinition(
          type: ThemeType.violet,
          name: 'Violet',
          description: 'Thème violet professionnel',
          primaryColor: const Color(0xFF4A00E0),
          secondaryColor: const Color(0xFF8A2BE2),
          backgroundColor: Colors.grey[100]!,
          surfaceColor: Colors.white,
          onPrimaryColor: Colors.white,
          onSecondaryColor: Colors.white,
          onSurfaceColor: Colors.black87,
          gradient: const LinearGradient(
            colors: [Color(0xFF4A00E0), Color(0xFF8A2BE2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      case ThemeType.blue:
        return AppThemeDefinition(
          type: ThemeType.blue,
          name: 'Bleu',
          description: 'Thème bleu rafraîchissant',
          primaryColor: const Color(0xFF0078FD),
          secondaryColor: const Color(0xFF00C6FF),
          backgroundColor: Colors.blue[50]!,
          surfaceColor: Colors.white,
          onPrimaryColor: Colors.white,
          onSecondaryColor: Colors.white,
          onSurfaceColor: Colors.black87,
          gradient: const LinearGradient(
            colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        );

      case ThemeType.dark:
        return AppThemeDefinition(
          type: ThemeType.dark,
          name: 'Sombre',
          description: 'Thème sombre élégant',
          primaryColor: const Color(0xFF1E1E1E),
          secondaryColor: const Color(0xFF3F51B5),
          backgroundColor: const Color(0xFF121212),
          surfaceColor: const Color(0xFF1E1E1E),
          onPrimaryColor: Colors.white,
          onSecondaryColor: Colors.white,
          onSurfaceColor: Colors.white70,
          brightness: Brightness.dark,
        );

      default:
        return null;
    }
  }

  Widget _buildAdvancedFeatures(BuildContext context, OptimizedThemeProvider themeProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fonctionnalités avancées',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _buildAdvancedButton(
                context,
                'Réinitialiser',
                Icons.refresh,
                () {
                  themeProvider.resetToDefault();
                  onThemeChanged?.call();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildAdvancedButton(
                context,
                'Exporter',
                Icons.save,
                () => _exportThemeConfig(context, themeProvider),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdvancedButton(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onPressed,
  ) {
    return ElevatedButton.icon(
      icon: Icon(icon, size: 16),
      label: Text(label),
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: GoogleFonts.poppins(fontSize: 12),
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    return [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(
          'Fermer',
          style: GoogleFonts.poppins(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ];
  }

  void _exportThemeConfig(BuildContext context, OptimizedThemeProvider themeProvider) {
    final config = themeProvider.exportThemeConfiguration();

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

  /// Méthode statique pour afficher le sélecteur harmonisé
  static void show({
    required BuildContext context,
    required UserRole userRole,
    bool showAdvancedFeatures = true,
    VoidCallback? onThemeChanged,
  }) {
    showDialog(
      context: context,
      builder: (context) => HarmonizedThemeSelector(
        userRole: userRole,
        showAdvancedFeatures: showAdvancedFeatures,
        onThemeChanged: onThemeChanged,
      ),
    );
  }
}