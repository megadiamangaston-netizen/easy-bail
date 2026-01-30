import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/services/firebase_ai_service.dart';
import 'package:e_bail_intelligent/services/user_context_manager.dart';
import 'package:e_bail_intelligent/services/conversation_memory_service.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';

/// Service de chat IA intégré utilisant FirebaseAIService ultra-performant
/// Version optimisée avec cache côté serveur et recherche instantanée
class IntegratedAIChatService {
  static final IntegratedAIChatService _instance =
      IntegratedAIChatService._internal();
  factory IntegratedAIChatService() => _instance;
  IntegratedAIChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Services principaux - NOUVELLE ARCHITECTURE
  final FirebaseAIService _aiService = FirebaseAIService();
  final UserContextManager _contextManager = UserContextManager();
  final ConversationMemoryService _memoryService = ConversationMemoryService();

  // Callback pour la navigation
  Function(BuildContext, List<Propriete>)? onNavigateToSearchResults;

  // Cache pour les sessions actives
  final Map<String, String> _activeSessionIds = {};
  final Map<String, Timer?> _sessionTimers = {};

  /// Initialise le service avec nettoyage automatique du cache
  Future<void> initialize() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _contextManager.initializeUserProfile(user.uid);
        _aiService.startPeriodicCleanup(); // Nettoyage automatique

        AppLogger.info(
          'IntegratedAIChatService initialized with Firebase AI backend',
          'AIChatService',
        );
      }
    } catch (e) {
      AppLogger.error(
        'Error initializing IntegratedAIChatService: $e',
        'AIChatService',
      );
      rethrow;
    }
  }

  /// Démarre une conversation avec message d'accueil ultra-rapide
  Future<ChatConversationResult> startConversation() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('Utilisateur non connecté');
      }

      // Créer une nouvelle session
      final sessionId = await _memoryService.startNewSession();
      _activeSessionIds[user.uid] = sessionId;

      // Message d'accueil personnalisé via Firebase IA
      final aiResult = await _aiService.processQuery(
        query: 'message_accueil',
        userType: await _getUserType(),
        context: {'isGreeting': true},
      );

      if (aiResult.isSuccess) {
        final aiResponse = aiResult.data!;
        final message = ChatMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: aiResponse.content,
          isUser: false,
          timestamp: DateTime.now(),
          role: 'assistant',
          metadata: {
            'suggestions': aiResponse.suggestedActions,
            'fromCache': aiResponse.fromCache,
            'category': aiResponse.category,
          },
        );

        return ChatConversationResult(
          sessionId: sessionId,
          message: message,
          suggestions: aiResponse.suggestedActions,
        );
      } else {
        // Fallback si erreur Firebase
        return _getFallbackGreeting(sessionId);
      }
    } catch (e) {
      AppLogger.error('Error starting conversation: $e', 'AIChatService');
      final sessionId = DateTime.now().millisecondsSinceEpoch.toString();
      return _getFallbackGreeting(sessionId);
    }
  }

  /// Traitement ultra-rapide des messages avec cache intelligent
  Future<ChatMessage> processMessage({
    required String message,
    String? sessionId,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('Utilisateur non connecté');
      }

      final startTime = DateTime.now();

      // Traitement IA côté serveur avec cache
      final aiResult = await _aiService.processQuery(
        query: message,
        userType: await _getUserType(),
        context: {'sessionId': sessionId, 'userId': user.uid},
      );

      if (aiResult.isSuccess) {
        final aiResponse = aiResult.data!;

        // Si recherche de propriétés détectée, utiliser la recherche ultra-rapide
        if (aiResponse.category == 'property_search') {
          final searchResult = await _aiService.smartSearch(query: message);

          if (searchResult.isSuccess) {
            final search = searchResult.data!;

            // Navigation automatique si résultats trouvés
            if (search.properties.isNotEmpty &&
                onNavigateToSearchResults != null) {
              // Délai pour permettre l'affichage du message avant navigation
              Timer(Duration(milliseconds: 500), () {
                onNavigateToSearchResults!(
                  NavigationService.navigatorKey.currentContext!,
                  search.properties,
                );
              });
            }

            return ChatMessage(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              content:
                  search.aiResponse.isNotEmpty
                      ? search.aiResponse
                      : _formatSearchResults(search),
              isUser: false,
              timestamp: DateTime.now(),
              role: 'assistant',
              metadata: {
                'category': 'property_search',
                'confidence': 0.95,
                'hasResults': search.properties.isNotEmpty,
                'resultCount': search.properties.length,
                'responseTime': search.responseTime.inMilliseconds,
                'fromCache': search.fromCache,
                'searchCriteria': search.searchCriteria,
                'hasNavigation': search.properties.isNotEmpty,
              },
            );
          }
        }

        // Réponse IA standard ultra-rapide
        final responseTime = DateTime.now().difference(startTime);

        return ChatMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: aiResponse.content,
          isUser: false,
          timestamp: DateTime.now(),
          role: 'assistant',
          metadata: {
            'category': aiResponse.category,
            'confidence': aiResponse.confidence,
            'suggestions': aiResponse.suggestedActions,
            'fromCache': aiResponse.fromCache,
            'responseTime': responseTime.inMilliseconds,
          },
        );
      } else {
        // Fallback en cas d'erreur
        return ChatMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: '''🤔 **Petite pause technique...**
          
Je rencontre un souci temporaire mais je reste là pour vous !

Pouvez-vous reformuler ? Je ferai de mon mieux pour vous aider rapidement.

— **Horné** 💜''',
          isUser: false,
          timestamp: DateTime.now(),
          role: 'assistant',
          metadata: {'category': 'fallback', 'confidence': 0.5},
        );
      }
    } catch (e) {
      AppLogger.error('Error processing message: $e', 'AIChatService');
      return _getErrorMessage();
    }
  }

  /// Méthode de compatibilité pour l'ancien nom sendMessage
  Future<ChatMessage> sendMessage({
    required String message,
    String? sessionId,
  }) async {
    return processMessage(message: message, sessionId: sessionId);
  }

  /// Obtenir des suggestions contextuelles ultra-rapides
  Future<List<String>> getSuggestions({String? sessionId}) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return [];

      final userType = await _getUserType();

      // Suggestions basées sur le type d'utilisateur (cache local ultra-rapide)
      if (userType == 'bailleur') {
        return [
          'Analyser mes statistiques',
          'Optimiser mes annonces',
          'Tendances du marché',
          'Estimer un prix de loyer',
        ];
      } else {
        return [
          'Rechercher un logement',
          'Prix moyens par quartier',
          'Services autour d\'un quartier',
          'Conseils pour négocier',
        ];
      }
    } catch (e) {
      return ['Rechercher un logement', 'Aide générale'];
    }
  }

  /// Stream des messages en temps réel
  Stream<List<ConversationMessage>> getMessages({String? sessionId}) {
    try {
      return _memoryService.getMessages(sessionId ?? _getCurrentSessionId());
    } catch (e) {
      AppLogger.error('Error getting messages stream: $e', 'AIChatService');
      return Stream.value([]);
    }
  }

  /// Obtenir les statistiques de performance
  Future<Map<String, dynamic>> getPerformanceStats() async {
    final cacheStats = await _aiService.getCacheStats();

    return {
      'cache': cacheStats,
      'activeSessions': _activeSessionIds.length,
      'service': 'FirebaseAI',
      'version': '2.0-optimized',
    };
  }

  /// Forcer le vidage du cache
  void clearCache() {
    _aiService.clearLocalCache();
    AppLogger.info('Cache AI vidé manuellement', 'AIChatService');
  }

  // =================== MÉTHODES PRIVÉES ===================

  Future<String> _getUserType() async {
    try {
      final context = await _contextManager.getAIContext();
      return context['userType'] as String? ?? 'locataire';
    } catch (e) {
      return 'locataire';
    }
  }

  String _getCurrentSessionId() {
    final user = _auth.currentUser;
    return user != null
        ? (_activeSessionIds[user.uid] ?? 'default')
        : 'anonymous';
  }

  String _formatSearchResults(PropertySearchResult search) {
    if (search.properties.isEmpty) {
      return '''🔍 **Aucun résultat trouvé**

Je n'ai pas trouvé de logements correspondant exactement à vos critères.

Suggestions :
• Élargir votre budget
• Explorer d'autres quartiers
• Modifier le nombre de chambres

— ornella 💜''';
    }

    final count = search.properties.length;
    final time = search.responseTime.inMilliseconds;

    return ''' ${count} logement(s) trouvé(s) !(${time}ms)

J'ai sélectionné les meilleures options selon vos critères.

${search.fromCache ? '⚡ Résultats mis en cache pour une réponse ultra-rapide' : ''}

[Voir tous les résultats] • [Affiner la recherche]

— ornella 💜''';
  }

  ChatConversationResult _getFallbackGreeting(String sessionId) {
    return ChatConversationResult(
      sessionId: sessionId,
      message: ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: '''👋 Salut ! Je suis ornella 

Votre assistante IA immobilière personnelle ! Je vous aide à trouver le logement parfait au Cameroun.

Comment puis-je vous aider aujourd'hui ? 

— **Horné** 💜''',
        isUser: false,
        timestamp: DateTime.now(),
        role: 'assistant',
        metadata: {
          'suggestions': ['Rechercher un logement', 'Prix par quartier'],
        },
      ),
      suggestions: [
        'Rechercher un logement',
        'Prix par quartier',
        'Aide générale',
      ],
    );
  }

  ChatMessage _getErrorMessage() {
    return ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: '''⚠️ **Oups, problème technique !**

Je rencontre une difficulté temporaire. Réessayez dans quelques instants.

En attendant, vous pouvez explorer l'app ou reformuler votre question.

— **Horné** 💜''',
      isUser: false,
      timestamp: DateTime.now(),
      role: 'assistant',
      metadata: {'category': 'error', 'confidence': 0.0},
    );
  }

  /// Callback pour navigation
  void setNavigationCallback(Function(BuildContext, List<Propriete>) callback) {
    onNavigateToSearchResults = callback;
  }

  /// Nettoyage des ressources
  void dispose() {
    for (final timer in _sessionTimers.values) {
      timer?.cancel();
    }
    _sessionTimers.clear();
    _activeSessionIds.clear();
  }
}

// =================== MODÈLES DE DONNÉES ===================

/// Résultat de démarrage de conversation
class ChatConversationResult {
  final String sessionId;
  final ChatMessage message;
  final List<String> suggestions;

  ChatConversationResult({
    required this.sessionId,
    required this.message,
    required this.suggestions,
  });
}

/// Message de chat avec métadonnées enrichies
class ChatMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final String role;
  final Map<String, dynamic>? metadata;

  ChatMessage({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    required this.role,
    this.metadata,
  });

  /// Obtient une valeur de métadonnée
  T? getMetadata<T>(String key) {
    return metadata?[key] as T?;
  }

  /// Vérifie si le message a des suggestions
  bool get hasSuggestions =>
      metadata != null &&
      metadata!.containsKey('suggestions') &&
      (metadata!['suggestions'] as List?)?.isNotEmpty == true;

  /// Vérifie si le message a des résultats de propriétés
  bool get hasPropertyResults =>
      metadata?['hasResults'] == true ||
      metadata?['resultCount'] != null && metadata!['resultCount'] > 0;
}

// Service de navigation (classe utilitaire)
class NavigationService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}
