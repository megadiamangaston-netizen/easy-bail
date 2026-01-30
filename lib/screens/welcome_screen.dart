import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
// for GradientTransform & Matrix4
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:e_bail_intelligent/screens/auth/auth_screen.dart';

// Custom transform to slide the internal glow (no longer used for welcome text)
class SlidingGradientTransform extends GradientTransform {
  final double slidePercent;
  const SlidingGradientTransform(this.slidePercent);

  @override
  Matrix4 transform(Rect bounds, { TextDirection? textDirection }) {
    return Matrix4.translationValues(bounds.width * slidePercent, 0, 0);
  }
}

// Nouveau widget pour l'animation du texte défilant
class AnimatedWelcomeText extends StatefulWidget {
  const AnimatedWelcomeText({super.key});

  @override
  State<AnimatedWelcomeText> createState() => _AnimatedWelcomeTextState();
}

class _AnimatedWelcomeTextState extends State<AnimatedWelcomeText> {
  final List<String> _welcomeTexts = [
    'Bienvenue sur Easy Bail !',
    'Trouvez facilement un logement',
    'Gérez vos biens sans soucis'
  ];
  int _currentTextIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      setState(() {
        _currentTextIndex = (_currentTextIndex + 1) % _welcomeTexts.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 35, // Assurez-vous que le widget a une hauteur fixe pour éviter les sauts de mise en page
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 800),
        transitionBuilder: (Widget child, Animation<double> animation) {
          final slideAnimation = Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: const Offset(0.0, 0.0),
          ).animate(animation);
          return ClipRRect(
            child: SlideTransition(
              position: slideAnimation,
              child: FadeTransition(
                opacity: animation,
                child: child,
              ),
            ),
          );
        },
        child: Text(
          _welcomeTexts[_currentTextIndex],
          key: ValueKey<int>(_currentTextIndex),
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

// Widget pour les particules scintillantes en arrière-plan, maintenant plus lent et subtil
// Ce widget a été retiré, car l'utilisateur a demandé de le supprimer.

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  // L'arrière-plan animé n'est plus nécessaire, donc on supprime le controller et l'animation
  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          // Fond simple blanc/noir
          Container(
            color: isDark ? Colors.black : Colors.white,
          ),
          // La couche des particules scintillantes a été retirée
          // Contenu principal de l'interface
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Logo animation
                  Animate(
                    effects: [
                      FadeEffect(duration: 600.ms),
                      SlideEffect(begin: const Offset(0, -0.2), duration: 600.ms),
                    ],
                    child: Image.asset('assets/images/logo.png', height: 120),
                  ),
                  const SizedBox(height: 20),

                  // Lottie animation now with repeat
                  Animate(
                    effects: [
                      FadeEffect(duration: 800.ms),
                      SlideEffect(begin: const Offset(0, 0.2), duration: 800.ms),
                    ],
                    child: Lottie.asset('assets/animations/home.json', height: 150, repeat: true),
                  ),
                  const SizedBox(height: 20),

                  // Le nouveau widget pour les textes défilants
                  const AnimatedWelcomeText(),

                  const SizedBox(height: 10),

                  // Subtitle / slogan
                  Animate(
                    effects: [
                      FadeEffect(delay: 500.ms, duration: 500.ms),
                      SlideEffect(begin: const Offset(0, 0.5), delay: 500.ms, duration: 500.ms),
                    ],
                    child: Text(
                      'Trouvez des logement, simplifiez la gestion de vos logement grace a notre solution',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: isDark ? Colors.grey[400] : Colors.grey[700],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Gradient buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32.0),
                    child: Column(
                      children: [
                        Animate(
                          effects: [
                            FadeEffect(delay: 700.ms, duration: 500.ms),
                            SlideEffect(begin: const Offset(0, 0.3), delay: 700.ms, duration: 500.ms),
                          ],
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const AuthScreen(isBailleur: true)),
                              ),
                              style: ElevatedButton.styleFrom(
                                elevation: 6,
                                shadowColor: Colors.black26,
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 50),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                              ),
                              icon: const Icon(Icons.business, size: 24,color: Colors.white),
                              label: const Text('Je suis un Bailleur', style: TextStyle(fontSize: 16)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Animate(
                          effects: [
                            FadeEffect(delay: 900.ms, duration: 500.ms),
                            SlideEffect(begin: const Offset(0, 0.3), delay: 900.ms, duration: 500.ms),
                          ],
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const AuthScreen(isBailleur: false)),
                              ),
                              style: ElevatedButton.styleFrom(
                                elevation: 6,
                                shadowColor: Colors.black26,
                                backgroundColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 50),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                              ),
                              icon: const Icon(Icons.person, size: 24,color: Colors.white),
                              label: const Text('Je suis un Locataire', style: TextStyle(fontSize: 16)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Version
                  Text('Version 1.0.0', style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[600] : Colors.grey[500])),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
