import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'ai_chat_screen_integrated.dart'; // Assurez-vous que ce fichier existe
import 'package:lottie/lottie.dart';

class AssistanceTypeSelection extends StatelessWidget {
  final String userRole;

  const AssistanceTypeSelection({Key? key, required this.userRole})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;

    // Définir une largeur maximale pour le contenu sur les grands écrans
    final maxWidth = 600.0;

    // Adapter la taille de la police en fonction de la largeur de l'écran
    double getResponsiveFontSize(double baseSize) {
      return baseSize * (screenWidth / 400.0).clamp(0.8, 1.2);
    }

    return Scaffold(
      backgroundColor:
      isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: SafeArea(
        // Utiliser SingleChildScrollView pour éviter les overflows sur les petits écrans ou en mode paysage
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Center(
            // Limiter la largeur du contenu sur les grands écrans pour un meilleur rendu
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Avatar Ornella
                  Container(
                    width: getResponsiveFontSize(120),
                    height: getResponsiveFontSize(120),

                    child: Padding(
                      padding: const EdgeInsets.all(15.0), // Ajoute un peu d'espace pour que l'animation ne touche pas les bords
                      child: Lottie.asset(
                        'assets/animations/easy_bail_animation.json', // IMPORTANT : Remplacez par le chemin de VOTRE fichier Lottie
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Titre
                  Text(
                    'Bonjour ! Je suis Easy bail ',
                    style: GoogleFonts.inter(
                      fontSize: getResponsiveFontSize(28),
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'Votre assistante IA immobilière',
                    style: GoogleFonts.inter(
                      fontSize: getResponsiveFontSize(18),
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 48),

                  // Question de sélection
                  Text(
                    'Quel type d\'assistance souhaitez-vous ?',
                    style: GoogleFonts.inter(
                      fontSize: getResponsiveFontSize(20),
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 32),

                  // Option 1 - Assistance Application
                  _buildAssistanceOption(
                    context: context,
                    isDark: isDark,
                    icon: Icons.home_work_rounded,
                    title: 'Assistance Immobilière',
                    subtitle: 'Recherche de logements, conseils, prix...',
                    colors: [const Color(0xFF6366F1), const Color(0xFF8B5CF6)],
                    onTap: () => _navigateToOrnella(context, 'immobilier'),
                  ),

                  const SizedBox(height: 20),

                  // Option 2 - Assistance Générale
                  _buildAssistanceOption(
                    context: context,
                    isDark: isDark,
                    icon: Icons.chat_bubble_rounded,
                    title: 'Assistance Générale',
                    subtitle: 'Questions diverses, conversation libre...',
                    colors: [const Color(0xFFEC4899), const Color(0xFFF59E0B)],
                    onTap: () => _navigateToOrnella(context, 'general'),
                  ),

                  const SizedBox(height: 40),

                  // Note
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1E293B).withOpacity(0.5)
                          : const Color(0xFF6366F1).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF6366F1).withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: const Color(0xFF6366F1),
                          size: getResponsiveFontSize(20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Vous pouvez changer de mode à tout moment dans la conversation',
                            style: GoogleFonts.inter(
                              fontSize: getResponsiveFontSize(14),
                              color:
                              isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssistanceOption({
    required BuildContext context,
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;

    double getResponsiveFontSize(double baseSize) {
      return baseSize * (screenWidth / 400.0).clamp(0.8, 1.2);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colors.first.withOpacity(0.3),
                blurRadius: 12,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: getResponsiveFontSize(60),
                height: getResponsiveFontSize(60),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: getResponsiveFontSize(30), color: Colors.white),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: getResponsiveFontSize(18),
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: getResponsiveFontSize(14),
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: getResponsiveFontSize(20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToOrnella(BuildContext context, String assistanceType) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => IntegratedAIChatScreen(
          userRole: userRole,
          assistanceType: assistanceType,
        ),
      ),
    );
  }
}
