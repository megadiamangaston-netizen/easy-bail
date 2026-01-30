import 'package:flutter/material.dart';
import 'package:flutter/animation.dart';

// Imports Firebase et Google Sign-In
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_fonts/google_fonts.dart';

// Imports des écrans de tableau de bord
import 'package:e_bail_intelligent/screens/bailleur/bailleur_dashboard.dart';
import 'package:e_bail_intelligent/screens/locataire/locataire_dashboard.dart';
import 'package:e_bail_intelligent/services/auth_service.dart';
import 'package:e_bail_intelligent/services/preferences_service.dart';

class AuthScreen extends StatefulWidget {
  final bool
  isBailleur; // Permet de savoir si l'utilisateur s'inscrit/se connecte en tant que bailleur

  const AuthScreen({super.key, required this.isBailleur});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  String? _userEmail;
  String? _userPassword;
  bool _isLogin = true;

  bool _isEmailLoading = false;
  bool _isGoogleLoading = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  // Animation controller for the floating effect
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    // Initialize the animation controller
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4), // Duration for one full cycle
    )..repeat(reverse: true); // Repeat the animation back and forth

    // Create a tween that goes from -5.0 to 5.0 for a subtle vertical movement
    _animation = Tween<double>(
      begin: -5.0,
      end: 5.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _submitAuthForm() async {
    final isValid = _formKey.currentState!.validate();
    FocusScope.of(context).unfocus();

    if (!isValid) return;
    _formKey.currentState!.save();

    setState(() {
      _isEmailLoading = true;
    });

    try {
      UserCredential userCredential;
      if (_isLogin) {
        // Connexion - vérifier d'abord si l'utilisateur existe
        userCredential = await _auth.signInWithEmailAndPassword(
          email: _userEmail!,
          password: _userPassword!,
        );

        // Vérifier si l'utilisateur a déjà un profil
        final userDoc = await _firestore
            .collection('utilisateurs')
            .doc(userCredential.user!.uid)
            .get();

        if (!userDoc.exists) {
          // Créer le profil si inexistant (pour compatibilité)
          await _firestore
              .collection('utilisateurs')
              .doc(userCredential.user!.uid)
              .set({
                'email': userCredential.user!.email,
                'role': widget.isBailleur ? 'bailleur' : 'locataire',
                'createdAt': FieldValue.serverTimestamp(),
                'notifications_count': {'reports': 0, 'payments': 0},
              });
        }
      } else {
        // Inscription - créer le compte et le profil
        userCredential = await _auth.createUserWithEmailAndPassword(
          email: _userEmail!,
          password: _userPassword!,
        );

        // Créer le document utilisateur
        await _firestore
            .collection('utilisateurs')
            .doc(userCredential.user!.uid)
            .set({
              'email': userCredential.user!.email,
              'role': widget.isBailleur ? 'bailleur' : 'locataire',
              'createdAt': FieldValue.serverTimestamp(),
              'notifications_count': {'reports': 0, 'payments': 0},
            });
      }

      // Stocker le token FCM
      await _storeFcmToken(userCredential.user);

      // Sauvegarder les informations localement
      final prefsService = PreferencesService();
      await prefsService.saveUserInfo(
        userId: userCredential.user!.uid,
        role: widget.isBailleur ? 'bailleur' : 'locataire',
        email: userCredential.user!.email ?? '',
      );

      // Vider le cache
      _authService.clearCache();

      _navigateToDashboard();
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'user-not-found':
          message = 'Aucun compte trouvé avec cette adresse e-mail.';
          break;
        case 'wrong-password':
          message = 'Mot de passe incorrect.';
          break;
        case 'invalid-email':
          message = 'Adresse e-mail invalide.';
          break;
        case 'user-disabled':
          message = 'Ce compte a été désactivé.';
          break;
        case 'too-many-requests':
          message = 'Trop de tentatives. Réessayez plus tard.';
          break;
        default:
          message = e.message ?? 'Erreur d\'authentification.';
      }
      _showErrorSnackBar(message);
    } catch (e) {
      _showErrorSnackBar('Erreur inattendue: $e');
    } finally {
      setState(() {
        _isEmailLoading = false;
      });
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isGoogleLoading = true;
    });
    try {
      // Forcer la sélection de compte Google à chaque connexion
      await _googleSignIn.signOut();

      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        return; // L'utilisateur a annulé la sélection
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final User? firebaseUser = userCredential.user;

      if (firebaseUser != null) {
        final userDocRef = _firestore
            .collection('utilisateurs')
            .doc(firebaseUser.uid);
        final userSnapshot = await userDocRef.get();

        if (!userSnapshot.exists) {
          // Nouvel utilisateur Google - créer le profil
          await userDocRef.set({
            'email': firebaseUser.email,
            'role': widget.isBailleur ? 'bailleur' : 'locataire',
            'displayName': firebaseUser.displayName,
            'photoUrl': firebaseUser.photoURL,
            'createdAt': FieldValue.serverTimestamp(),
            'lastSignIn': FieldValue.serverTimestamp(),
            'notifications_count': {'reports': 0, 'payments': 0},
          });
          print('✅ Nouvel utilisateur Google enregistré : ${firebaseUser.email}');
        } else {
          // Utilisateur existant - vérifier le rôle
          final existingData = userSnapshot.data();
          final existingRole = existingData?['role'];

          if (existingRole != null && existingRole != (widget.isBailleur ? 'bailleur' : 'locataire')) {
            // L'utilisateur existe mais avec un rôle différent
            _showErrorSnackBar(
              'Ce compte existe déjà avec un rôle différent. ' +
              'Veuillez utiliser l\'espace approprié ou créer un nouveau compte.'
            );
            return;
          }

          // Mettre à jour les informations de connexion
          await userDocRef.update({
            'displayName': firebaseUser.displayName,
            'photoUrl': firebaseUser.photoURL,
            'lastSignIn': FieldValue.serverTimestamp(),
          });
          print('✅ Utilisateur Google existant connecté : ${firebaseUser.email}');
        }

        // Stocker le token FCM
        await _storeFcmToken(firebaseUser);

        // Sauvegarder les informations localement
        final prefsService = PreferencesService();
        await prefsService.saveUserInfo(
          userId: firebaseUser.uid,
          role: widget.isBailleur ? 'bailleur' : 'locataire',
          email: firebaseUser.email ?? '',
        );

        // Vider le cache
        _authService.clearCache();

        _navigateToDashboard();
      }
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'account-exists-with-different-credential':
          message = 'Un compte existe déjà avec cette adresse e-mail.';
          break;
        case 'invalid-credential':
          message = 'Informations d\'identification invalides.';
          break;
        case 'user-disabled':
          message = 'Ce compte a été désactivé.';
          break;
        default:
          message = e.message ?? 'Erreur Google Sign-In.';
      }
      _showErrorSnackBar(message);
    } catch (e) {
      _showErrorSnackBar('Erreur inattendue: $e');
    } finally {
      setState(() {
        _isGoogleLoading = false;
      });
    }
  }

  Future<void> _storeFcmToken(User? user) async {
    if (user == null) return;

    try {
      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) {
        print('Mon jeton FCM est : $fcmToken');
        await _firestore.collection('utilisateurs').doc(user.uid).update({
          'fcmToken': fcmToken,
        });
      }
    } catch (e) {
      print('Erreur lors de la récupération ou du stockage du token FCM: $e');
      print('Erreur lors de la récupération ou du stockage du token FCM: $e');
    }
  }

  void _navigateToDashboard() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (context) =>
                widget.isBailleur
                    ? const BailleurDashboard()
                    : const LocataireDashboard(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Define the gradients for consistency based on user type
    const LinearGradient bailleurGradient = LinearGradient(
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)], // Purple gradient
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    const LinearGradient locataireGradient = LinearGradient(
      colors: [Color(0xFF0078FD), Color(0xFF00C6FF)], // Blue gradient
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    // Select the appropriate gradient based on isBailleur
    final LinearGradient selectedGradient =
        widget.isBailleur ? bailleurGradient : locataireGradient;

    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: selectedGradient),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(0, _animation.value),
                  child: child,
                );
              },
              child: Card(
                elevation: 10,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                color: colorScheme.surface, // Use theme color for the card
                child: Padding(
                  padding: const EdgeInsets.all(25.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('assets/app_logo.png', height: 100),
                      const SizedBox(height: 10),
                      Text(
                        _isLogin ? 'Connexion' : 'Inscription',
                        style: GoogleFonts.poppins(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.isBailleur
                            ? 'Espace Bailleur'
                            : 'Espace Locataire',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: colorScheme.onSurface.withOpacity(0.6),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 20),

                      Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            TextFormField(
                              key: const ValueKey('email'),
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Adresse e-mail',
                                labelStyle: GoogleFonts.poppins(),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: colorScheme.outline,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: selectedGradient.colors.first,
                                    width: 2,
                                  ),
                                ),
                                prefixIcon: Icon(
                                  Icons.email,
                                  color: colorScheme.primary,
                                ),
                              ),
                              validator: (value) {
                                if (value == null ||
                                    value.isEmpty ||
                                    !value.contains('@')) {
                                  return 'Veuillez entrer une adresse e-mail valide.';
                                }
                                return null;
                              },
                              onSaved: (value) => _userEmail = value,
                              style: GoogleFonts.poppins(
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 15),
                            TextFormField(
                              key: const ValueKey('password'),
                              obscureText: true,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                labelStyle: GoogleFonts.poppins(),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: colorScheme.outline,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: selectedGradient.colors.first,
                                    width: 2,
                                  ),
                                ),
                                prefixIcon: Icon(
                                  Icons.lock,
                                  color: colorScheme.primary,
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.length < 7) {
                                  return 'Le mot de passe doit contenir au moins 7 caractères.';
                                }
                                return null;
                              },
                              onSaved: (value) => _userPassword = value,
                              style: GoogleFonts.poppins(
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 20),

                            if (_isEmailLoading)
                              const CircularProgressIndicator()
                            else
                              Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  gradient: selectedGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ElevatedButton(
                                  onPressed: _submitAuthForm,
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      50,
                                    ),
                                    backgroundColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    _isLogin ? 'Se connecter' : 'S\'inscrire',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 15),

                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _isLogin = !_isLogin;
                                });
                              },
                              child: Text(
                                _isLogin
                                    ? 'Pas encore de compte ? S\'inscrire'
                                    : 'J\'ai déjà un compte. Se connecter',
                                style: GoogleFonts.poppins(
                                  color: selectedGradient.colors.first,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            const Row(
                              children: [
                                Expanded(child: Divider()),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 10),
                                  child: Text(
                                    'OU',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                                Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: 10),

                            if (_isGoogleLoading)
                              const CircularProgressIndicator()
                            else
                              ElevatedButton.icon(
                                onPressed: _signInWithGoogle,
                                icon: Image.asset(
                                  'assets/google_logo.png',
                                  height: 24,
                                ),
                                label: Text(
                                  'Se connecter avec Google',
                                  style: GoogleFonts.poppins(),
                                ),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 50),
                                  backgroundColor: colorScheme.surface,
                                  foregroundColor: colorScheme.onSurface,
                                  side: BorderSide(color: colorScheme.outline),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 2,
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
        ),
      ),
    );
  }
}
