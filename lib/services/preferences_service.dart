import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static final PreferencesService _instance = PreferencesService._internal();
  factory PreferencesService() => _instance;
  PreferencesService._internal();

  static const String _keyUserId = 'user_id';
  static const String _keyUserRole = 'user_role';
  static const String _keyUserEmail = 'user_email';
  static const String _keyLastLogin = 'last_login';
  static const String _keyIsFirstLaunch = 'is_first_launch';
  static const String _keyThemeMode = 'theme_mode';

  // Initialiser les préférences
  Future<void> init() async {
    await SharedPreferences.getInstance();
  }

  // Sauvegarder les informations de l'utilisateur connecté
  Future<void> saveUserInfo({
    required String userId,
    required String role,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserId, userId);
    await prefs.setString(_keyUserRole, role);
    await prefs.setString(_keyUserEmail, email);
    await prefs.setString(_keyLastLogin, DateTime.now().toIso8601String());
  }

  // Récupérer l'ID de l'utilisateur
  Future<String?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserId);
  }

  // Récupérer le rôle de l'utilisateur
  Future<String?> getUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserRole);
  }

  // Récupérer l'email de l'utilisateur
  Future<String?> getUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserEmail);
  }

  // Vérifier si c'est le premier lancement
  Future<bool> isFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsFirstLaunch) ?? true;
  }

  // Marquer que ce n'est plus le premier lancement
  Future<void> setFirstLaunchComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsFirstLaunch, false);
  }

  // Sauvegarder le mode de thème
  Future<void> saveThemeMode(String themeMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemeMode, themeMode);
  }

  // Récupérer le mode de thème
  Future<String?> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyThemeMode);
  }

  // Vérifier si l'utilisateur a des informations sauvegardées
  Future<bool> hasStoredUserInfo() async {
    final userId = await getUserId();
    final role = await getUserRole();
    return userId != null && role != null;
  }

  // Vérifier si la session est encore valide (moins de 7 jours pour plus de souplesse)
  Future<bool> isSessionValid() async {
    final lastLoginStr = await _getLastLogin();
    if (lastLoginStr == null) return false;

    try {
      final lastLogin = DateTime.parse(lastLoginStr);
      final now = DateTime.now();
      final difference = now.difference(lastLogin);

      // AMÉLIORATION: Session valide pendant 7 jours au lieu de 30 pour éviter les erreurs
      // mais suffisamment longue pour une bonne UX
      return difference.inDays < 7;
    } catch (e) {
      return false;
    }
  }

  // Récupérer la date de dernière connexion
  Future<String?> _getLastLogin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastLogin);
  }

  // Vider toutes les informations utilisateur
  Future<void> clearUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserRole);
    await prefs.remove(_keyUserEmail);
    await prefs.remove(_keyLastLogin);
  }

  // Vider toutes les préférences
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
