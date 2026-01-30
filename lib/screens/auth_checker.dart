// lib/screens/auth_checker.dart
import 'package:flutter/material.dart';

// Imports Firebase
import 'package:firebase_auth/firebase_auth.dart';

// Imports des écrans de tableau de bord et de bienvenue
import 'package:e_bail_intelligent/screens/welcome_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/bailleur_dashboard.dart';
import 'package:e_bail_intelligent/screens/locataire/locataire_dashboard.dart';
import 'package:e_bail_intelligent/services/auth_service.dart';
import 'package:e_bail_intelligent/services/preferences_service.dart';
import 'package:e_bail_intelligent/services/firebase_notification_service.dart';

class AuthChecker extends StatelessWidget {
  const AuthChecker({super.key});

  // Méthode améliorée pour récupérer le profil avec persistance optimale
  Future<Map<String, dynamic>?> _getUserProfileWithFallback(
    String userId,
  ) async {
    final authService = AuthService();
    final prefsService = PreferencesService();

    // AMÉLIORATION: Vérifier d'abord la validité de session locale
    final bool hasValidSession = await prefsService.isSessionValid();

    if (hasValidSession) {
      try {
        // Utiliser les préférences locales si session valide
        final storedRole = await prefsService.getUserRole();
        final storedEmail = await prefsService.getUserEmail();

        if (storedRole != null && storedEmail != null) {
          print('✅ Session locale valide - connexion directe');
          return {'role': storedRole, 'email': storedEmail, 'uid': userId};
        }
      } catch (e) {
        print('Erreur session locale: $e');
      }
    }

    try {
      // Essayer Firebase si session locale invalide
      print('🔄 Vérification Firebase...');
      final profile = await authService.getUserProfile(userId);
      if (profile != null) {
        // Sauvegarder en local pour le prochain lancement
        await prefsService.saveUserInfo(
          userId: userId,
          role: profile['role'] ?? '',
          email: profile['email'] ?? '',
        );
        return profile;
      }
    } catch (e) {
      print('Erreur Firebase, tentative de récupération locale: $e');
    }

    // Dernier fallback : préférences locales même si session expirée
    try {
      final storedRole = await prefsService.getUserRole();
      final storedEmail = await prefsService.getUserEmail();

      if (storedRole != null && storedEmail != null) {
        print('⚠️ Utilisation des données locales (session expirée)');
        return {'role': storedRole, 'email': storedEmail, 'uid': userId};
      }
    } catch (e) {
      print('Erreur lors de la récupération des préférences locales: $e');
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    FirebaseNotificationService.setContext(context);
    final authService = AuthService();

    // StreamBuilder écoute les changements d'état d'authentification de Firebase
    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        // Si l'état de connexion est en attente (ex: Firebase initialise)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Connexion en cours...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Si un utilisateur est connecté
        if (snapshot.hasData) {
          final userUid = snapshot.data!.uid;

          // FutureBuilder récupère le profil utilisateur via le service avec fallback local optimisé
          return FutureBuilder<Map<String, dynamic>?>(
            future: _getUserProfileWithFallback(userUid),
            builder: (context, userProfileSnapshot) {
              // Si la récupération du profil est en attente
              if (userProfileSnapshot.connectionState ==
                  ConnectionState.waiting) {
                return Scaffold(
                  body: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.white),
                          SizedBox(height: 16),
                          Text(
                            'Chargement de votre espace...',
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              // Si le profil utilisateur existe et contient des données
              if (userProfileSnapshot.hasData &&
                  userProfileSnapshot.data != null) {
                final role = userProfileSnapshot.data!['role'];

                // Redirige l'utilisateur vers le tableau de bord approprié DIRECTEMENT
                if (role == 'bailleur') {
                  return const BailleurDashboard();
                } else if (role == 'locataire') {
                  return const LocataireDashboard();
                }
              }

              // Si le profil n'existe pas ou si le rôle est inconnu
              return Scaffold(
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.orange,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Profil introuvable',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Votre profil n\'a pas été trouvé dans la base de données.\nVeuillez vous déconnecter et vous reconnecter.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () async {
                          await authService.signOut();
                        },
                        child: const Text('Se déconnecter'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }

        // Si aucun utilisateur n'est connecté, affiche la page de bienvenue
        return const WelcomeScreen();
      },
    );
  }
}
