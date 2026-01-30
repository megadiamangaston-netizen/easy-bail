import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:e_bail_intelligent/services/preferences_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cache local pour éviter les appels répétés à Firestore
  Map<String, dynamic>? _userProfileCache;
  String? _lastUserId;

  // Stream de l'état d'authentification
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Utilisateur actuel
  User? get currentUser => _auth.currentUser;

  // Vérifier si l'utilisateur est connecté
  bool get isLoggedIn => _auth.currentUser != null;

  // Récupérer le profil utilisateur avec cache
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    // Vérifier le cache d'abord
    if (_userProfileCache != null && _lastUserId == userId) {
      return _userProfileCache;
    }

    try {
      // Essayer d'abord la collection 'utilisateurs'
      DocumentSnapshot userDoc = await _firestore
          .collection('utilisateurs')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        _userProfileCache = userDoc.data() as Map<String, dynamic>;
        _lastUserId = userId;
        return _userProfileCache;
      }

      // Si pas trouvé dans 'utilisateurs', essayer 'users' (fallback)
      userDoc = await _firestore
          .collection('users')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        _userProfileCache = userDoc.data() as Map<String, dynamic>;
        _lastUserId = userId;
        return _userProfileCache;
      }

      // Si toujours pas trouvé, retourner null
      return null;
    } catch (e) {
      print('Erreur lors de la récupération du profil utilisateur: $e');
      return null;
    }
  }

  // Récupérer le rôle de l'utilisateur
  Future<String?> getUserRole(String userId) async {
    final profile = await getUserProfile(userId);
    return profile?['role'];
  }

  // Vérifier si le profil est complet
  Future<bool> isProfileComplete(String userId) async {
    final profile = await getUserProfile(userId);
    if (profile == null) return false;

    // Vérifier les champs essentiels selon le rôle
    final role = profile['role'];
    if (role == 'bailleur') {
      return profile['email'] != null && profile['email'].toString().isNotEmpty;
    } else if (role == 'locataire') {
      return profile['email'] != null && 
             profile['email'].toString().isNotEmpty &&
             profile['nom'] != null && 
             profile['nom'].toString().isNotEmpty &&
             profile['prenom'] != null && 
             profile['prenom'].toString().isNotEmpty;
    }
    return false;
  }

  // Se déconnecter
  Future<void> signOut() async {
    try {
      // Vider le cache
      _userProfileCache = null;
      _lastUserId = null;
      
      // Vider les préférences utilisateur
      final prefsService = PreferencesService();
      await prefsService.clearUserInfo();
      
      // Se déconnecter de Firebase
      await _auth.signOut();
    } catch (e) {
      print('Erreur lors de la déconnexion: $e');
    }
  }

  // Vider le cache (utile pour forcer une mise à jour)
  void clearCache() {
    _userProfileCache = null;
    _lastUserId = null;
  }

  // Mettre à jour le profil utilisateur
  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    try {
      await _firestore
          .collection('utilisateurs')
          .doc(userId)
          .update(data);
      
      // Vider le cache pour forcer une mise à jour
      clearCache();
      
      // Mettre à jour les préférences locales si nécessaire
      if (data.containsKey('role') || data.containsKey('email')) {
        final prefsService = PreferencesService();
        final role = data['role'] ?? await getUserRole(userId);
        final email = data['email'] ?? await _getUserEmail(userId);
        
        if (role != null && email != null) {
          await prefsService.saveUserInfo(
            userId: userId,
            role: role,
            email: email,
          );
        }
      }
    } catch (e) {
      print('Erreur lors de la mise à jour du profil: $e');
      rethrow;
    }
  }

  // Méthode helper pour récupérer l'email
  Future<String?> _getUserEmail(String userId) async {
    final profile = await getUserProfile(userId);
    return profile?['email'];
  }
}
