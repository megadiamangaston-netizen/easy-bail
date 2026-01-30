import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/optimized_theme_provider.dart';
import '../models/theme_models.dart';

class ResponsiveBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;
  final List<NavigationItem> items;
  final List<int> notificationCounts;
  final UserRole? userRole; // Changé de String? à UserRole?

  const ResponsiveBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.notificationCounts = const [],
    this.userRole, // Paramètre optionnel
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    // Déterminer le type d'écran avec breakpoints plus précis
    final isVerySmallScreen = screenWidth < 360; // Très petit mobile
    final isSmallScreen = screenWidth >= 360 && screenWidth < 600; // Mobile standard
    final isMediumScreen = screenWidth >= 600 && screenWidth < 1200; // Tablet
    final isLargeScreen = screenWidth >= 1200; // Desktop
    
    // Décider si on affiche les labels
    final showLabels = screenWidth >= 360; // Cache les labels sur très petits écrans

    // Ajuster la hauteur selon l'écran
    final navHeight = isVerySmallScreen
        ? 56.0
        : isSmallScreen
            ? 60.0
            : isMediumScreen
                ? 70.0
                : 80.0;
    
    final iconSize = isVerySmallScreen
        ? 22.0
        : isSmallScreen
            ? 24.0
            : isMediumScreen
                ? 28.0
                : 32.0;
    
    final fontSize = isVerySmallScreen
        ? 10.0
        : isSmallScreen
            ? 11.0
            : isMediumScreen
                ? 14.0
                : 16.0;
    
    // Espacement adaptatif entre items
    final horizontalPadding = isVerySmallScreen
        ? 4.0
        : isSmallScreen
            ? 8.0
            : isMediumScreen
                ? 16.0
                : 24.0;

    return Container(
      height: navHeight + MediaQuery.of(context).padding.bottom,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(isSmallScreen ? 15 : 20),
          topRight: Radius.circular(isSmallScreen ? 15 : 20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: isVerySmallScreen
                ? 6.0
                : isSmallScreen
                    ? 8.0
                    : isMediumScreen
                        ? 12.0
                        : 16.0,
          ),
          child: items.length > 5 && isVerySmallScreen
              ? _buildScrollableNavigation(
                  context,
                  iconSize,
                  fontSize,
                  showLabels,
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: items.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final notificationCount =
                        index < notificationCounts.length
                            ? notificationCounts[index]
                            : 0;

                    return _buildNavigationItem(
                      context: context,
                      index: index,
                      item: item,
                      isSelected: currentIndex == index,
                      notificationCount: notificationCount,
                      isVerySmallScreen: isVerySmallScreen,
                      isSmallScreen: isSmallScreen,
                      isMediumScreen: isMediumScreen,
                      iconSize: iconSize,
                      fontSize: fontSize,
                      showLabels: showLabels,
                    );
                  }).toList(),
                ),
        ),
      ),
    );
  }

  // Widget pour navigation scrollable sur très petits écrans
  Widget _buildScrollableNavigation(
    BuildContext context,
    double iconSize,
    double fontSize,
    bool showLabels,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final notificationCount =
              index < notificationCounts.length
                  ? notificationCounts[index]
                  : 0;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: _buildNavigationItem(
              context: context,
              index: index,
              item: item,
              isSelected: currentIndex == index,
              notificationCount: notificationCount,
              isVerySmallScreen: true,
              isSmallScreen: false,
              isMediumScreen: false,
              iconSize: iconSize,
              fontSize: fontSize,
              showLabels: showLabels,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNavigationItem({
    required BuildContext context,
    required int index,
    required NavigationItem item,
    required bool isSelected,
    required int notificationCount,
    required bool isVerySmallScreen,
    required bool isSmallScreen,
    required bool isMediumScreen,
    required double iconSize,
    required double fontSize,
    required bool showLabels,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Accéder au nouveau provider de thème
    final themeProvider = Provider.of<OptimizedThemeProvider>(context, listen: false);

    // Couleurs adaptées selon le thème
    final unselectedColor = colorScheme.onSurface.withOpacity(0.7);
    final selectedIconColor = colorScheme.onPrimary;
    final selectedTextColor = colorScheme.onPrimary;

    // Obtenir le dégradé approprié selon le thème actuel
    final currentGradient = themeProvider.currentGradient;

    // Utiliser Flexible au lieu d'Expanded pour plus de flexibilité
    final widget = InkWell(
      onTap: () => onTap(index),
      borderRadius: BorderRadius.circular(
        isVerySmallScreen ? 10 : isSmallScreen ? 12 : 16,
      ),
      child: Container(
        height: isVerySmallScreen
            ? 40.0
            : isSmallScreen
                ? 44.0
                : isMediumScreen
                    ? 54.0
                    : 64.0,
        padding: EdgeInsets.symmetric(
          horizontal: isVerySmallScreen ? 8.0 : 12.0,
        ),
        alignment: Alignment.center,
        decoration: isSelected
            ? BoxDecoration(
                gradient: currentGradient ??
                    LinearGradient(
                      colors: [
                        theme.primaryColor,
                        theme.primaryColor.withOpacity(0.8),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                borderRadius: BorderRadius.circular(
                  isVerySmallScreen ? 10 : isSmallScreen ? 12 : 16,
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.primaryColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              )
            : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  item.icon,
                  color: isSelected ? selectedIconColor : unselectedColor,
                  size: iconSize,
                ),
                if (showLabels) ...[
                  SizedBox(
                    height: isVerySmallScreen ? 1 : isSmallScreen ? 2 : 4,
                  ),
                  Text(
                    item.label,
                    style: GoogleFonts.poppins(
                      color: isSelected ? selectedTextColor : unselectedColor,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: fontSize,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
            // Badge de notification amélioré
            if (notificationCount > 0)
              Positioned(
                right: isVerySmallScreen ? -4 : isSmallScreen ? 0 : 4,
                top: isVerySmallScreen ? -4 : isSmallScreen ? 0 : 2,
                child: Container(
                  padding: EdgeInsets.all(
                    isVerySmallScreen ? 1 : isSmallScreen ? 2 : 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(
                      isVerySmallScreen ? 5 : isSmallScreen ? 6 : 8,
                    ),
                    border: Border.all(
                      color: theme.colorScheme.surface,
                      width: 1,
                    ),
                  ),
                  constraints: BoxConstraints(
                    minWidth: isVerySmallScreen ? 10 : isSmallScreen ? 12 : 16,
                    minHeight: isVerySmallScreen ? 10 : isSmallScreen ? 12 : 16,
                  ),
                  child: Text(
                    notificationCount > 9 && isVerySmallScreen
                        ? '9+'
                        : notificationCount > 99
                            ? '99+'
                            : '$notificationCount',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isVerySmallScreen ? 7 : isSmallScreen ? 8 : 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    // Retourner avec ou sans Flexible selon le layout
    return isVerySmallScreen
        ? widget
        : Flexible(
            flex: isSelected ? 2 : 1, // Plus d'espace pour l'item sélectionné
            child: widget,
          );
  }
}

class NavigationItem {
  final IconData icon;
  final String label;
  final String route;

  NavigationItem({
    required this.icon,
    required this.label,
    required this.route,
  });
}
