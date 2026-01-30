import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';

/// Types d'utilisateur supportés
enum UserType { locataire, bailleur, admin }

/// Profil utilisateur complet
class UserProfile {
  final String userId;
  final UserType userType;
  final String email;
  final String? displayName;
  final String? photoUrl;
  final UserPreferences preferences;
  final BehaviorData behaviorData;
  final DateTime lastActive;

  UserProfile({
    required this.userId,
    required this.userType,
    required this.email,
    this.displayName,
    this.photoUrl,
    required this.preferences,
    required this.behaviorData,
    DateTime? lastActive,
  }) : lastActive = lastActive ?? DateTime.now();

  factory UserProfile.fromFirestore(Map<String, dynamic> data, String userId) {
    return UserProfile(
      userId: userId,
      userType: UserType.values.firstWhere(
        (type) => type.name == (data['role'] ?? 'locataire'),
        orElse: () => UserType.locataire,
      ),
      email: data['email'] ?? '',
      preferences: UserPreferences.fromMap(data['preferences'] ?? {}),
      behaviorData: BehaviorData.fromMap(data['behaviorData'] ?? {}),
      lastActive:
          (data['lastActive'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

/// Préférences utilisateur
class UserPreferences {
  final List<String> favoriteQuartiers;
  final Map<String, double> budgetRanges;
  final List<String> preferredPropertyTypes;
  final Map<String, dynamic> searchFilters;
  final String language;
  final String currency;
  final Map<String, double> priceRange;
  final List<String> preferredQuarters;
  final String communicationStyle;
  final Map<String, bool> notificationSettings;

  UserPreferences({
    this.favoriteQuartiers = const [],
    this.budgetRanges = const {},
    this.preferredPropertyTypes = const [],
    this.searchFilters = const {},
    this.language = 'fr',
    this.currency = 'FCFA',
    Map<String, double>? priceRange,
    List<String>? preferredQuarters,
    this.communicationStyle = 'friendly',
    Map<String, bool>? notificationSettings,
  }) : priceRange = priceRange ?? {'min': 0, 'max': 500000},
       preferredQuarters = preferredQuarters ?? [],
       notificationSettings = notificationSettings ?? {};

  factory UserPreferences.fromMap(Map<String, dynamic> map) {
    return UserPreferences(
      favoriteQuartiers: List<String>.from(map['favoriteQuartiers'] ?? []),
      budgetRanges: Map<String, double>.from(map['budgetRanges'] ?? {}),
      preferredPropertyTypes: List<String>.from(
        map['preferredPropertyTypes'] ?? [],
      ),
      searchFilters: Map<String, dynamic>.from(map['searchFilters'] ?? {}),
      language: map['language'] ?? 'fr',
      currency: map['currency'] ?? 'FCFA',
      priceRange: Map<String, double>.from(
        map['priceRange'] ?? {'min': 0, 'max': 500000},
      ),
      preferredQuarters: List<String>.from(map['preferredQuarters'] ?? []),
      communicationStyle: map['communicationStyle'] ?? 'friendly',
      notificationSettings: Map<String, bool>.from(
        map['notificationSettings'] ?? {},
      ),
    );
  }
}

/// Données comportementales utilisateur
class BehaviorData {
  final Map<String, int> interactionCounts;
  final List<String> searchHistory;
  final Map<String, dynamic> preferredCategories;
  DateTime lastInteraction;
  List<Map<String, dynamic>> recentSearches;
  final int interactionCount;
  final DateTime lastActiveDate;
  final List<String> frequentQueries;

  BehaviorData({
    this.interactionCounts = const {},
    this.searchHistory = const [],
    this.preferredCategories = const {},
    DateTime? lastInteraction,
    List<Map<String, dynamic>>? recentSearches,
    this.interactionCount = 0,
    DateTime? lastActiveDate,
    List<String>? frequentQueries,
  }) : lastInteraction = lastInteraction ?? DateTime.now(),
       recentSearches = recentSearches ?? [],
       lastActiveDate = lastActiveDate ?? DateTime.now(),
       frequentQueries = frequentQueries ?? [];

  factory BehaviorData.fromMap(Map<String, dynamic> map) {
    return BehaviorData(
      interactionCounts: Map<String, int>.from(map['interactionCounts'] ?? {}),
      searchHistory: List<String>.from(map['searchHistory'] ?? []),
      preferredCategories: Map<String, dynamic>.from(
        map['preferredCategories'] ?? {},
      ),
      lastInteraction:
          DateTime.tryParse(map['lastInteraction'] ?? '') ?? DateTime.now(),
      recentSearches: List<Map<String, dynamic>>.from(
        map['recentSearches'] ?? [],
      ),
      interactionCount: map['interactionCount'] ?? 0,
      lastActiveDate:
          DateTime.tryParse(map['lastActiveDate'] ?? '') ?? DateTime.now(),
      frequentQueries: List<String>.from(map['frequentQueries'] ?? []),
    );
  }
}

/// Gestionnaire de contexte utilisateur pour personnalisation IA
/// Fournit profiling avancé et préférences utilisateur
class UserContextManager {
  static final UserContextManager _instance = UserContextManager._internal();
  factory UserContextManager() => _instance;
  UserContextManager._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Cache des profils utilisateur
  final Map<String, UserProfile> _profileCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _cacheExpiry = Duration(minutes: 15);

  /// Initialise le profil utilisateur
  Future<void> initializeUserProfile(String userId) async {
    try {
      await getUserProfile(userId);
      AppLogger.info(
        'User profile initialized for: $userId',
        'UserContextManager',
      );
    } catch (e) {
      AppLogger.error(
        'Error initializing user profile: $e',
        'UserContextManager',
      );
    }
  }

  /// Récupère le profil utilisateur avec cache
  Future<UserProfile> getUserProfile(String userId) async {
    try {
      // Vérifier le cache
      if (_isProfileCacheValid(userId)) {
        return _profileCache[userId]!;
      }

      // Récupérer depuis Firestore
      final userDoc =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .doc(userId)
              .get();

      if (!userDoc.exists) {
        throw Exception('Profil utilisateur non trouvé');
      }

      final data = userDoc.data()!;
      final profile = UserProfile.fromFirestore(data, userId);

      // Mettre en cache
      _profileCache[userId] = profile;
      _cacheTimestamps[userId] = DateTime.now();

      AppLogger.info(
        'User profile loaded: ${profile.userType}',
        'UserContextManager',
      );
      return profile;
    } catch (e) {
      AppLogger.error('Error loading user profile: $e', 'UserContextManager');
      // Retourner profil par défaut
      return UserProfile(
        userId: userId,
        userType: UserType.locataire,
        email: '',
        preferences: UserPreferences(),
        behaviorData: BehaviorData(),
      );
    }
  }

  /// Obtient le contexte IA pour l'utilisateur connecté
  Future<Map<String, dynamic>> getAIContext() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return {'userType': 'anonymous', 'preferences': {}};
      }

      final profile = await getUserProfile(user.uid);

      return {
        'userId': profile.userId,
        'userType': profile.userType.name,
        'email': profile.email,
        'preferences': {
          'language': profile.preferences.language,
          'currency': profile.preferences.currency,
          'priceRange': profile.preferences.priceRange,
          'preferredQuarters': profile.preferences.preferredQuarters,
          'communicationStyle': profile.preferences.communicationStyle,
        },
        'behavior': {
          'searchHistory': profile.behaviorData.recentSearches,
          'interactionCount': profile.behaviorData.interactionCount,
          'preferredCategories': profile.behaviorData.preferredCategories,
          'lastActiveDate':
              profile.behaviorData.lastActiveDate.toIso8601String(),
        },
        'experience': _calculateUserExperienceLevel(profile),
      };
    } catch (e) {
      AppLogger.error('Error getting AI context: $e', 'UserContextManager');
      return {'userType': 'unknown', 'preferences': {}};
    }
  }

  /// Met à jour les préférences utilisateur
  Future<void> updateUserPreferences(
    String userId,
    Map<String, dynamic> preferences,
  ) async {
    try {
      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(userId)
          .update({
            'preferences': preferences,
            'lastUpdated': FieldValue.serverTimestamp(),
          });

      // Invalider le cache
      _profileCache.remove(userId);
      _cacheTimestamps.remove(userId);

      AppLogger.info('User preferences updated: $userId', 'UserContextManager');
    } catch (e) {
      AppLogger.error(
        'Error updating user preferences: $e',
        'UserContextManager',
      );
    }
  }

  /// Enregistre une interaction utilisateur
  Future<void> recordUserInteraction(
    String userId,
    String category,
    Map<String, dynamic> details,
  ) async {
    try {
      final profile = await getUserProfile(userId);

      // Mettre à jour les données comportementales
      profile.behaviorData.interactionCounts[category] =
          (profile.behaviorData.interactionCounts[category] ?? 0) + 1;
      profile.behaviorData.lastInteraction = DateTime.now();

      // Ajouter à l'historique des catégories préférées
      final preferredCategories = profile.behaviorData.preferredCategories;
      preferredCategories[category] = (preferredCategories[category] ?? 0) + 1;

      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(userId)
          .update({
            'behaviorData.interactionCounts':
                profile.behaviorData.interactionCounts,
            'behaviorData.lastInteraction': FieldValue.serverTimestamp(),
            'behaviorData.preferredCategories': preferredCategories,
          });

      // Invalider le cache
      _profileCache.remove(userId);
      _cacheTimestamps.remove(userId);

      AppLogger.debug(
        'User interaction recorded: $category',
        'UserContextManager',
      );
    } catch (e) {
      AppLogger.error(
        'Error recording user interaction: $e',
        'UserContextManager',
      );
    }
  }

  /// Ajoute une recherche à l'historique
  Future<void> addSearchToHistory(
    String userId,
    String query,
    List<String> results,
  ) async {
    try {
      final profile = await getUserProfile(userId);

      profile.behaviorData.recentSearches.insert(0, {
        'query': query,
        'timestamp': DateTime.now().toIso8601String(),
        'resultCount': results.length,
      });

      // Garder seulement les 20 dernières recherches
      if (profile.behaviorData.recentSearches.length > 20) {
        profile.behaviorData.recentSearches =
            profile.behaviorData.recentSearches.take(20).toList();
      }

      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(userId)
          .update({
            'behaviorData.recentSearches': profile.behaviorData.recentSearches,
          });

      AppLogger.debug('Search added to history: $query', 'UserContextManager');
    } catch (e) {
      AppLogger.error(
        'Error adding search to history: $e',
        'UserContextManager',
      );
    }
  }

  /// Calcule le niveau d'expérience utilisateur
  String _calculateUserExperienceLevel(UserProfile profile) {
    final interactionCount = profile.behaviorData.interactionCounts.values.fold(
      0,
      (previous, current) => previous + current,
    );

    if (interactionCount < 5) return 'beginner';
    if (interactionCount < 20) return 'intermediate';
    if (interactionCount < 50) return 'experienced';
    return 'expert';
  }

  /// Vérifie si le cache du profil est valide
  bool _isProfileCacheValid(String userId) {
    if (!_profileCache.containsKey(userId) ||
        !_cacheTimestamps.containsKey(userId)) {
      return false;
    }

    final cacheTime = _cacheTimestamps[userId]!;
    return DateTime.now().difference(cacheTime) < _cacheExpiry;
  }

  /// Nettoie le cache
  void clearCache() {
    _profileCache.clear();
    _cacheTimestamps.clear();
    AppLogger.info('User context cache cleared', 'UserContextManager');
  }
}
