// lib/services/conversation_memory_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';

/// Message de conversation avec métadonnées enrichies
class ConversationMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final String role;
  final Map<String, dynamic> metadata;
  final List<String> extractedEntities;
  final String? category;

  ConversationMessage({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    required this.role,
    this.metadata = const {},
    this.extractedEntities = const [],
    this.category,
  });

  factory ConversationMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ConversationMessage(
      id: doc.id,
      content: data['content'] ?? '',
      isUser: data['isUser'] ?? false,
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      role: data['role'] ?? '',
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
      extractedEntities: List<String>.from(data['extractedEntities'] ?? []),
      category: data['category'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'content': content,
      'isUser': isUser,
      'timestamp': Timestamp.fromDate(timestamp),
      'role': role,
      'metadata': metadata,
      'extractedEntities': extractedEntities,
      'category': category,
    };
  }
}

/// Session de conversation avec analyse contextuelle
class ConversationSession {
  final String sessionId;
  final String userId;
  final DateTime startTime;
  final DateTime lastActivity;
  final List<ConversationMessage> messages;
  final Map<String, dynamic> sessionContext;
  final Set<String> topicsDiscussed;
  final Map<String, int> entityMentions;
  final int messageCount;

  ConversationSession({
    required this.sessionId,
    required this.userId,
    required this.startTime,
    required this.lastActivity,
    this.messages = const [],
    this.sessionContext = const {},
    this.topicsDiscussed = const {},
    this.entityMentions = const {},
    this.messageCount = 0,
  });
}

/// Service de gestion de la mémoire conversationnelle
class ConversationMemoryService {
  static final ConversationMemoryService _instance =
      ConversationMemoryService._internal();
  factory ConversationMemoryService() => _instance;
  ConversationMemoryService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  ConversationSession? _currentSession;
  final Map<String, ConversationSession> _sessionCache = {};

  /// Démarrer une nouvelle session de conversation
  Future<String> startNewSession() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Utilisateur non connecté');

    final sessionId = DateTime.now().millisecondsSinceEpoch.toString();

    _currentSession = ConversationSession(
      sessionId: sessionId,
      userId: user.uid,
      startTime: DateTime.now(),
      lastActivity: DateTime.now(),
    );

    await _saveSession(_currentSession!);
    return sessionId;
  }

  /// Obtenir la session actuelle ou en créer une nouvelle
  Future<ConversationSession> getCurrentSession() async {
    if (_currentSession != null &&
        DateTime.now().difference(_currentSession!.lastActivity).inMinutes <
            30) {
      return _currentSession!;
    }

    // Chercher une session récente
    final user = _auth.currentUser;
    if (user == null) throw Exception('Utilisateur non connecté');

    final recentSession = await _findRecentSession(user.uid);
    if (recentSession != null) {
      _currentSession = recentSession;
      return recentSession;
    }

    // Créer une nouvelle session
    await startNewSession();
    return _currentSession!;
  }

  /// Ajouter un message à la session avec analyse contextuelle
  Future<void> addMessage(ConversationMessage message) async {
    try {
      final session = await getCurrentSession();

      // Enrichir le message avec l'analyse contextuelle
      final enrichedMessage = await _enrichMessage(message, session);

      // Sauvegarder le message individuel
      await _firestore
          .collection('conversations')
          .doc(session.sessionId)
          .collection('messages')
          .doc(message.id)
          .set(enrichedMessage.toFirestore());

      // Mettre à jour la session
      final updatedMessages = List<ConversationMessage>.from(session.messages)
        ..add(enrichedMessage);

      final updatedSession = ConversationSession(
        sessionId: session.sessionId,
        userId: session.userId,
        startTime: session.startTime,
        lastActivity: DateTime.now(),
        messages: updatedMessages,
        sessionContext: await _updateSessionContext(session, enrichedMessage),
        topicsDiscussed: Set<String>.from(session.topicsDiscussed)
          ..addAll(_extractTopics(enrichedMessage.content)),
        entityMentions: _updateEntityMentions(
          session.entityMentions,
          enrichedMessage.extractedEntities,
        ),
        messageCount: session.messageCount + 1,
      );

      _currentSession = updatedSession;
      await _saveSession(updatedSession);
    } catch (e) {
      AppLogger.error(
        'Error adding message to conversation: $e',
        'ConversationMemoryService',
      );
    }
  }

  /// Enrichir un message avec l'analyse contextuelle
  Future<ConversationMessage> _enrichMessage(
    ConversationMessage message,
    ConversationSession session,
  ) async {
    final extractedEntities = _extractEntities(message.content);
    final category = _categorizeMessage(message.content);

    Map<String, dynamic> enrichedMetadata = Map.from(message.metadata);

    // Ajouter le contexte de session
    enrichedMetadata['sessionContext'] = {
      'messageIndex': session.messages.length,
      'topicsDiscussed': session.topicsDiscussed.toList(),
      'referencedEntities':
          extractedEntities
              .where((entity) => session.entityMentions.containsKey(entity))
              .toList(),
    };

    return ConversationMessage(
      id: message.id,
      content: message.content,
      isUser: message.isUser,
      timestamp: message.timestamp,
      role: message.role,
      metadata: enrichedMetadata,
      extractedEntities: extractedEntities,
      category: category,
    );
  }

  /// Extraire les entités importantes du message
  List<String> _extractEntities(String content) {
    final entities = <String>[];
    final lowerContent = content.toLowerCase();

    // Quartiers de Yaoundé
    final yaoundeQuarters = [
      'bastos',
      'essos',
      'melen',
      'ngousso',
      'emombo',
      'mvog-ada',
      'nlongkak',
      'mendong',
    ];
    // Quartiers de Douala
    final doualaQuarters = [
      'akwa',
      'bonapriso',
      'deido',
      'new-bell',
      'bassa',
      'makepe',
    ];

    for (final quarter in [...yaoundeQuarters, ...doualaQuarters]) {
      if (lowerContent.contains(quarter)) {
        entities.add(quarter);
      }
    }

    // Prix/budgets
    final priceRegex = RegExp(
      r'(\d+)\s*(?:fcfa|f\s*cfa|francs?)',
      caseSensitive: false,
    );
    final priceMatches = priceRegex.allMatches(content);
    for (final match in priceMatches) {
      entities.add('budget:${match.group(1)}');
    }

    // Types de logement
    final propertyTypes = [
      'studio',
      'appartement',
      'maison',
      'villa',
      'duplex',
    ];
    for (final type in propertyTypes) {
      if (lowerContent.contains(type)) {
        entities.add('propertyType:$type');
      }
    }

    // Nombre de chambres
    final bedroomRegex = RegExp(
      r'(\d+)\s*(?:chambre|ch)',
      caseSensitive: false,
    );
    final bedroomMatch = bedroomRegex.firstMatch(content);
    if (bedroomMatch != null) {
      entities.add('bedrooms:${bedroomMatch.group(1)}');
    }

    return entities;
  }

  /// Extraire les sujets de conversation
  Set<String> _extractTopics(String content) {
    final topics = <String>{};
    final lowerContent = content.toLowerCase();

    final topicKeywords = {
      'recherche_logement': ['recherche', 'cherche', 'trouve', 'logement'],
      'budget': ['prix', 'budget', 'fcfa', 'coût'],
      'localisation': ['quartier', 'zone', 'localisation', 'où'],
      'investissement': ['investir', 'rentabilité', 'rendement'],
      'gestion': ['gestion', 'gérer', 'propriétaire'],
      'juridique': ['contrat', 'bail', 'légal', 'droit'],
    };

    topicKeywords.forEach((topic, keywords) {
      if (keywords.any((keyword) => lowerContent.contains(keyword))) {
        topics.add(topic);
      }
    });

    return topics;
  }

  /// Catégoriser le message
  String? _categorizeMessage(String content) {
    final lowerContent = content.toLowerCase();

    if (RegExp(r'\b(bonjour|salut|hello)\b').hasMatch(lowerContent)) {
      return 'greeting';
    }
    if (RegExp(r'\b(merci|remercie)\b').hasMatch(lowerContent)) {
      return 'gratitude';
    }
    if (RegExp(r'\b(recherche|cherche|logement)\b').hasMatch(lowerContent)) {
      return 'property_search';
    }
    if (RegExp(r'\b(prix|budget|fcfa)\b').hasMatch(lowerContent)) {
      return 'pricing_inquiry';
    }
    if (RegExp(r'\?\s*$').hasMatch(content)) {
      return 'question';
    }

    return 'general';
  }

  /// Obtenir le contexte conversationnel pour l'IA
  Future<Map<String, dynamic>> getConversationContext() async {
    try {
      final session = await getCurrentSession();

      // Analyser les derniers messages pour le contexte
      final recentMessages = session.messages.take(10).toList();
      final userPreferences = _analyzeUserPreferences(session);
      final conversationFlow = _analyzeConversationFlow(session);

      return {
        'sessionId': session.sessionId,
        'sessionDuration':
            DateTime.now().difference(session.startTime).inMinutes,
        'messageCount': session.messages.length,
        'recentMessages':
            recentMessages
                .map(
                  (m) => {
                    'content': m.content,
                    'isUser': m.isUser,
                    'category': m.category,
                    'entities': m.extractedEntities,
                  },
                )
                .toList(),
        'topicsDiscussed': session.topicsDiscussed.toList(),
        'userPreferences': userPreferences,
        'conversationFlow': conversationFlow,
        'entityMentions': session.entityMentions,
      };
    } catch (e) {
      AppLogger.error(
        'Error getting conversation context: $e',
        'ConversationMemoryService',
      );
      return {};
    }
  }

  /// Analyser les préférences utilisateur à partir de la conversation
  Map<String, dynamic> _analyzeUserPreferences(ConversationSession session) {
    final preferences = <String, dynamic>{};

    // Budget préféré
    final budgetEntities =
        session.entityMentions.keys
            .where((key) => key.startsWith('budget:'))
            .toList();
    if (budgetEntities.isNotEmpty) {
      preferences['preferredBudget'] = budgetEntities.first.split(':')[1];
    }

    // Quartiers mentionnés
    final mentionedQuarters =
        session.entityMentions.keys.where((key) => !key.contains(':')).toList();
    if (mentionedQuarters.isNotEmpty) {
      preferences['preferredAreas'] = mentionedQuarters;
    }

    // Type de logement préféré
    final propertyTypes =
        session.entityMentions.keys
            .where((key) => key.startsWith('propertyType:'))
            .toList();
    if (propertyTypes.isNotEmpty) {
      preferences['preferredPropertyType'] = propertyTypes.first.split(':')[1];
    }

    return preferences;
  }

  /// Analyser le flux de conversation
  Map<String, dynamic> _analyzeConversationFlow(ConversationSession session) {
    final flow = <String, dynamic>{};

    final messageCategories =
        session.messages
            .map((m) => m.category)
            .where((c) => c != null)
            .toList();

    flow['messageCategories'] = messageCategories;
    flow['dominantCategory'] = _findDominantCategory(messageCategories);
    flow['isExplorationPhase'] =
        messageCategories.contains('greeting') || session.messages.length < 3;
    flow['isDecisionPhase'] =
        messageCategories.contains('property_search') &&
        session.messages.length > 5;

    return flow;
  }

  String? _findDominantCategory(List<String?> categories) {
    final categoryCount = <String, int>{};
    for (final category in categories.whereType<String>()) {
      categoryCount[category] = (categoryCount[category] ?? 0) + 1;
    }

    if (categoryCount.isEmpty) return null;

    return categoryCount.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
  }

  /// Mettre à jour les mentions d'entités
  Map<String, int> _updateEntityMentions(
    Map<String, int> current,
    List<String> newEntities,
  ) {
    final updated = Map<String, int>.from(current);
    for (final entity in newEntities) {
      updated[entity] = (updated[entity] ?? 0) + 1;
    }
    return updated;
  }

  /// Mettre à jour le contexte de session
  Future<Map<String, dynamic>> _updateSessionContext(
    ConversationSession session,
    ConversationMessage message,
  ) async {
    final context = Map<String, dynamic>.from(session.sessionContext);

    context['lastMessageTimestamp'] = message.timestamp.toIso8601String();
    context['totalMessages'] = session.messages.length + 1;

    if (message.category != null) {
      context['lastCategory'] = message.category;
    }

    return context;
  }

  /// Chercher une session récente
  Future<ConversationSession?> _findRecentSession(String userId) async {
    try {
      final query =
          await _firestore
              .collection('conversation_sessions')
              .where('userId', isEqualTo: userId)
              .orderBy('lastActivity', descending: true)
              .limit(1)
              .get();

      if (query.docs.isEmpty) return null;

      final doc = query.docs.first;
      final data = doc.data();

      return ConversationSession(
        sessionId: doc.id,
        userId: data['userId'],
        startTime: (data['startTime'] as Timestamp).toDate(),
        lastActivity: (data['lastActivity'] as Timestamp).toDate(),
        messages: [], // Messages chargés séparément pour performance
        sessionContext: Map<String, dynamic>.from(data['sessionContext'] ?? {}),
        topicsDiscussed: Set<String>.from(data['topicsDiscussed'] ?? []),
        entityMentions: Map<String, int>.from(data['entityMentions'] ?? {}),
        messageCount: data['messageCount'] ?? 0,
      );
    } catch (e) {
      AppLogger.error(
        'Error finding recent session: $e',
        'ConversationMemoryService',
      );
      return null;
    }
  }

  /// Sauvegarder la session
  Future<void> _saveSession(ConversationSession session) async {
    try {
      await _firestore
          .collection('conversation_sessions')
          .doc(session.sessionId)
          .set({
            'userId': session.userId,
            'startTime': Timestamp.fromDate(session.startTime),
            'lastActivity': Timestamp.fromDate(session.lastActivity),
            'sessionContext': session.sessionContext,
            'topicsDiscussed': session.topicsDiscussed.toList(),
            'entityMentions': session.entityMentions,
            'messageCount': session.messageCount,
          });
    } catch (e) {
      AppLogger.error('Error saving session: $e', 'ConversationMemoryService');
    }
  }

  /// Ferme une session de conversation et la marque comme terminée
  Future<void> closeConversationSession(String sessionId) async {
    try {
      // Marquer la session comme fermée dans Firestore
      await _firestore
          .collection('conversation_sessions')
          .doc(sessionId)
          .update({
            'status': 'closed',
            'closedAt': DateTime.now().toIso8601String(),
            'lastActivity': DateTime.now().toIso8601String(),
          });

      // Nettoyer la session active si c'est celle qui est fermée
      if (_currentSession?.sessionId == sessionId) {
        _currentSession = null;
      }

      // Nettoyer le cache de session
      _sessionCache.remove(sessionId);

      AppLogger.info(
        'Conversation session closed: $sessionId',
        'ConversationMemoryService',
      );
    } catch (e) {
      AppLogger.error(
        'Error closing conversation session: $e',
        'ConversationMemoryService',
      );
    }
  }

  /// Obtient les sessions de conversation d'un utilisateur en temps réel
  Stream<List<ConversationSession>> getUserConversationSessions(String userId) {
    try {
      return _firestore
          .collection('conversation_sessions')
          .where('userId', isEqualTo: userId)
          .orderBy('lastActivity', descending: true)
          .snapshots()
          .map((snapshot) {
            return snapshot.docs.map((doc) {
              final data = doc.data();
              return ConversationSession(
                sessionId: doc.id,
                userId: data['userId'] ?? '',
                startTime:
                    DateTime.tryParse(data['startTime'] ?? '') ??
                    DateTime.now(),
                lastActivity:
                    DateTime.tryParse(data['lastActivity'] ?? '') ??
                    DateTime.now(),
                messages: [], // Messages chargés séparément pour performance
                sessionContext: Map<String, dynamic>.from(
                  data['sessionContext'] ?? {},
                ),
                topicsDiscussed: Set<String>.from(
                  data['topicsDiscussed'] ?? [],
                ),
                entityMentions: Map<String, int>.from(
                  data['entityMentions'] ?? {},
                ),
                messageCount: data['messageCount'] ?? 0,
              );
            }).toList();
          });
    } catch (e) {
      AppLogger.error(
        'Error getting user conversation sessions: $e',
        'ConversationMemoryService',
      );
      return Stream.value([]);
    }
  }

  /// Obtient les messages d'une session en temps réel
  Stream<List<ConversationMessage>> getMessages(String sessionId) {
    try {
      return _firestore
          .collection('conversations')
          .doc(sessionId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.docs
                    .map((doc) => ConversationMessage.fromFirestore(doc))
                    .toList(),
          );
    } catch (e) {
      AppLogger.error(
        'Error getting messages stream: $e',
        'ConversationMemoryService',
      );
      return Stream.value([]);
    }
  }
}
