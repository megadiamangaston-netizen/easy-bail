// lib/services/smart_ai_orchestrator.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/services/user_context_manager.dart';
import 'package:e_bail_intelligent/services/gemini_prompt_engine.dart';
import 'package:e_bail_intelligent/services/conversation_memory_service.dart';
import 'package:e_bail_intelligent/services/ai_property_search_service.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';

/// Réponse IA enrichie avec métadonnées
class SmartAIResponse {
  final String content;
  final RequestCategory category;
  final double confidence;
  final Map<String, dynamic> metadata;
  final List<String> suggestedActions;
  final bool hasPropertyResults;
  final List<Propriete>? propertyResults;
  final String reasoning;

  SmartAIResponse({
    required this.content,
    required this.category,
    required this.confidence,
    this.metadata = const {},
    this.suggestedActions = const [],
    this.hasPropertyResults = false,
    this.propertyResults,
    required this.reasoning,
  });
}

class SmartAIOrchestrator {
  static final SmartAIOrchestrator _instance = SmartAIOrchestrator._internal();
  factory SmartAIOrchestrator() => _instance;
  SmartAIOrchestrator._internal();

  final UserContextManager _contextManager = UserContextManager();
  final GeminiPromptEngine _promptEngine = GeminiPromptEngine();
  final ConversationMemoryService _memoryService = ConversationMemoryService();
  final AIPropertySearchService _propertySearchService =
      AIPropertySearchService();

  static const String _geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: 'AIzaSyDp_YEIdAv4Wt_8YopD68q8VDqQ83WWJTc',
  );
  static const String _geminiApiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

  /// Traitement principal des messages utilisateurs
  Future<SmartAIResponse> processMessage({
    required String message,
    required String userId,
    Map<String, dynamic>? additionalContext,
  }) async {
    try {
      AppLogger.info(
        'Processing user message',
        'SmartAIOrchestrator',
      );

      // Persistance du message
      await _recordUserMessage(message, userId);

      // Analyse et catégorisation
      final category = _promptEngine.categorizeRequest(message);
      
      // Récupération du contexte
      final enrichedContext = await _gatherEnrichedContext(additionalContext);

      SmartAIResponse response;
      switch (category) {
        case RequestCategory.propertySearch:
          response = await _handlePropertySearch(
            message,
            userId,
            enrichedContext,
          );
          break;
        case RequestCategory.investmentAdvice:
          response = await _handleInvestmentAdvice(
            message,
            userId,
            enrichedContext,
          );
          break;
        case RequestCategory.marketAnalysis:
          response = await _handleMarketAnalysis(
            message,
            userId,
            enrichedContext,
          );
          break;
        default:
          response = await _handleGeneralQuery(
            message,
            userId,
            category,
            enrichedContext,
          );
      }

      // Apprentissage et sauvegarde
      await _recordAIResponse(response, userId);
      await _updateUserLearning(message, response, userId);

      return response;
    } catch (e) {
      AppLogger.error(
        'Orchestrator error: $e',
        'SmartAIOrchestrator',
      );
      return _getFallbackResponse(message, userId);
    }
  }

  /// Traitement spécialisé - Recherche immobilière
  Future<SmartAIResponse> _handlePropertySearch(
    String message,
    String userId,
    Map<String, dynamic> context,
  ) async {
    try {
      // Recherche intelligente dans la base de données
      final searchResult = await _propertySearchService.intelligentSearch(
        message,
      );

      if (searchResult.isSuccess && searchResult.data!.isNotEmpty) {
        // Générer réponse avec résultats
        final personalizedPrompt = await _promptEngine
            .generatePersonalizedPrompt(
              userMessage: message,
              category: RequestCategory.propertySearch,
              additionalContext: {
                'hasResults': true,
                'resultCount': searchResult.data!.length,
                'topProperties':
                    searchResult.data!
                        .take(3)
                        .map(
                          (p) => {
                            'loyer': p.loyer,
                            'quartier': p.adresse,
                            'chambres': p.nombreChambres,
                          },
                        )
                        .toList(),
                ...context,
              },
            );

        final aiResponse = await _callGeminiAPI(personalizedPrompt);
        final formattedResponse = _formatPropertySearchResponse(
          aiResponse,
          searchResult.data!,
        );

        return SmartAIResponse(
          content: formattedResponse,
          category: RequestCategory.propertySearch,
          confidence: 0.9,
          hasPropertyResults: true,
          propertyResults: searchResult.data,
          metadata: {
            'propertyCount': searchResult.data!.length,
            'searchQuery': message,
            'hasNavigation': true,
          },
          suggestedActions: [
            'Voir tous les résultats',
            'Affiner les critères',
            'Sauvegarder cette recherche',
          ],
          reasoning: 'Recherche immobilière avec résultats trouvés',
        );
      } else {
        // Pas de résultats - conseil et alternatives
        final personalizedPrompt = await _promptEngine
            .generatePersonalizedPrompt(
              userMessage: message,
              category: RequestCategory.propertySearch,
              additionalContext: {
                'hasResults': false,
                'searchQuery': message,
                ...context,
              },
            );

        final aiResponse = await _callGeminiAPI(personalizedPrompt);

        return SmartAIResponse(
          content: aiResponse,
          category: RequestCategory.propertySearch,
          confidence: 0.7,
          hasPropertyResults: false,
          propertyResults: null,
          suggestedActions: [
            'Élargir les critères',
            'Explorer d\'autres quartiers',
            'Ajuster le budget',
          ],
          reasoning: 'Recherche sans résultats - conseil alternatif',
        );
      }
    } catch (e) {
      AppLogger.error(
        'Error in property search handling: $e',
        'SmartAIOrchestrator',
      );
      return _getFallbackResponse(message, userId);
    }
  }

  /// Traitement spécialisé - Conseil en investissement
  Future<SmartAIResponse> _handleInvestmentAdvice(
    String message,
    String userId,
    Map<String, dynamic> context,
  ) async {
    // Enrichir le contexte avec des données de marché
    final marketData = await _getMarketData();

    final personalizedPrompt = await _promptEngine.generatePersonalizedPrompt(
      userMessage: message,
      category: RequestCategory.investmentAdvice,
      additionalContext: {
        'marketData': marketData,
        'investmentFocus': true,
        ...context,
      },
    );

    final aiResponse = await _callGeminiAPI(personalizedPrompt);

    return SmartAIResponse(
      content: aiResponse,
      category: RequestCategory.investmentAdvice,
      confidence: 0.8,
      metadata: {
        'includesMarketData': true,
        'investmentType': 'rental_property',
      },
      suggestedActions: [
        'Analyser un bien spécifique',
        'Voir les opportunités du moment',
        'Calculer la rentabilité',
      ],
      reasoning: 'Conseil d\'investissement avec données de marché',
    );
  }

  /// Traitement spécialisé - Analyse de marché
  Future<SmartAIResponse> _handleMarketAnalysis(
    String message,
    String userId,
    Map<String, dynamic> context,
  ) async {
    final marketData = await _getMarketData();
    final trendAnalysis = await _analyzeTrends();

    final personalizedPrompt = await _promptEngine.generatePersonalizedPrompt(
      userMessage: message,
      category: RequestCategory.marketAnalysis,
      additionalContext: {
        'marketData': marketData,
        'trendAnalysis': trendAnalysis,
        'includeCharts': true,
        ...context,
      },
    );

    final aiResponse = await _callGeminiAPI(personalizedPrompt);

    return SmartAIResponse(
      content: aiResponse,
      category: RequestCategory.marketAnalysis,
      confidence: 0.8,
      metadata: {
        'includesData': true,
        'includeTrends': true,
        'timeframe': 'current',
      },
      suggestedActions: [
        'Voir les graphiques détaillés',
        'Comparer les quartiers',
        'Projections à 6 mois',
      ],
      reasoning: 'Analyse de marché avec données actuelles',
    );
  }

  /// Traitement général avec personnalisation
  Future<SmartAIResponse> _handleGeneralQuery(
    String message,
    String userId,
    RequestCategory category,
    Map<String, dynamic> context,
  ) async {
    final personalizedPrompt = await _promptEngine.generatePersonalizedPrompt(
      userMessage: message,
      category: category,
      additionalContext: context,
    );

    final aiResponse = await _callGeminiAPI(personalizedPrompt);

    return SmartAIResponse(
      content: aiResponse,
      category: category,
      confidence: 0.7,
      suggestedActions: _getSuggestedActions(category),
      reasoning: 'Réponse personnalisée selon le profil utilisateur',
    );
  }

  /// Rassembler le contexte enrichi de toutes les sources
  Future<Map<String, dynamic>> _gatherEnrichedContext(
    Map<String, dynamic>? additionalContext,
  ) async {
    final context = <String, dynamic>{};

    try {
      // Contexte utilisateur
      final userContext = await _contextManager.getAIContext();
      context['userContext'] = userContext;

      // Contexte conversationnel
      final conversationContext = await _memoryService.getConversationContext();
      context['conversationContext'] = conversationContext;

      // Contexte additionnel
      if (additionalContext != null) {
        context.addAll(additionalContext);
      }

      // Métadonnées système
      context['systemContext'] = {
        'timestamp': DateTime.now().toIso8601String(),
        'platform': 'eBail Intelligent',
        'version': '2.0',
        'aiProvider': 'Gemini 1.5 Flash',
      };
    } catch (e) {
      AppLogger.error(
        'Error gathering enriched context: $e',
        'SmartAIOrchestrator',
      );
    }

    return context;
  }

  /// Appel API Gemini optimisé
  Future<String> _callGeminiAPI(String prompt) async {
    try {
      final response = await http.post(
        Uri.parse('$_geminiApiUrl?key=$_geminiApiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt},
              ],
            },
          ],
          'generationConfig': {
            'temperature': 0.7,
            'topK': 40,
            'topP': 0.95,
            'maxOutputTokens': 1024,
          },
          'safetySettings': [
            {
              'category': 'HARM_CATEGORY_HARASSMENT',
              'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
            },
            {
              'category': 'HARM_CATEGORY_HATE_SPEECH',
              'threshold': 'BLOCK_MEDIUM_AND_ABOVE',
            },
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['candidates'][0]['content']['parts'][0]['text'] ??
            'Désolée, je n\'ai pas pu générer une réponse appropriée.';
      } else {
        AppLogger.error(
          'Gemini API error: ${response.statusCode}',
          'SmartAIOrchestrator',
        );
        throw Exception('Erreur API Gemini: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.error('Error calling Gemini API: $e', 'SmartAIOrchestrator');
      throw e;
    }
  }

  /// Enregistrer le message utilisateur
  Future<void> _recordUserMessage(String message, String userId) async {
    final conversationMessage = ConversationMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: message,
      isUser: true,
      timestamp: DateTime.now(),
      role: 'user',
    );

    await _memoryService.addMessage(conversationMessage);

    // Tracker l'interaction
    await _contextManager.recordUserInteraction(userId, 'message_sent', {
      'messageLength': message.length,
      'searchQuery': message,
    });
  }

  /// Enregistrer la réponse IA
  Future<void> _recordAIResponse(
    SmartAIResponse response,
    String userId,
  ) async {
    final conversationMessage = ConversationMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: response.content,
      isUser: false,
      timestamp: DateTime.now(),
      role: 'assistant',
      metadata: {
        'category': response.category.toString(),
        'confidence': response.confidence,
        'reasoning': response.reasoning,
        ...response.metadata,
      },
    );

    await _memoryService.addMessage(conversationMessage);
  }

  /// Mettre à jour l'apprentissage utilisateur
  Future<void> _updateUserLearning(
    String userMessage,
    SmartAIResponse response,
    String userId,
  ) async {
    await _contextManager
        .recordUserInteraction(userId, 'ai_response_received', {
          'category': response.category.toString(),
          'confidence': response.confidence,
          'hasResults': response.hasPropertyResults,
        });
  }

  /// Formater la réponse de recherche immobilière
  String _formatPropertySearchResponse(
    String aiResponse,
    List<dynamic> properties,
  ) {
    // Ajouter les liens de navigation et actions
    final navigation = '''

🏠 **${properties.length} logement(s) trouvé(s) !**

[Voir tous les résultats] • [Affiner la recherche] • [Sauvegarder]
''';

    return aiResponse + navigation;
  }

  /// Obtenir les données de marché
  Future<Map<String, dynamic>> _getMarketData() async {
    // Simulé - à remplacer par vraies données
    return {
      'yaoundePricesAvg': {
        'studio': 75000,
        '1bedroom': 120000,
        '2bedroom': 180000,
        '3bedroom': 250000,
      },
      'doualaPricesAvg': {
        'studio': 80000,
        '1bedroom': 130000,
        '2bedroom': 190000,
        '3bedroom': 280000,
      },
      'marketTrend': 'stable',
      'lastUpdated': DateTime.now().toIso8601String(),
    };
  }

  /// Analyser les tendances
  Future<Map<String, dynamic>> _analyzeTrends() async {
    return {
      'priceEvolution': '+2.5% sur 6 mois',
      'demandTrend': 'Forte demande en périphérie',
      'hotQuarters': ['Essos', 'Melen', 'Makepe'],
      'investmentOpportunities': 3,
    };
  }

  /// Actions suggérées par catégorie
  List<String> _getSuggestedActions(RequestCategory category) {
    switch (category) {
      case RequestCategory.propertyManagement:
        return [
          'Optimiser les revenus',
          'Gérer les locataires',
          'Maintenance préventive',
        ];
      case RequestCategory.tenantServices:
        return [
          'Négocier le loyer',
          'Signaler un problème',
          'Comprendre mes droits',
        ];
      case RequestCategory.legalAdvice:
        return [
          'Consulter un expert',
          'Télécharger un modèle',
          'Voir la réglementation',
        ];
      default:
        return [
          'En savoir plus',
          'Poser une autre question',
          'Explorer l\'app',
        ];
    }
  }

  /// Réponse de fallback
  SmartAIResponse _getFallbackResponse(String message, String userId) {
    return SmartAIResponse(
      content: '''❓ **Petite interruption technique**

Je rencontre un problème temporaire, mais je reste à votre disposition !

Pouvez-vous reformuler votre question ? Je ferai de mon mieux pour vous aider.

— **Horné** 💜''',
      category: RequestCategory.generalSupport,
      confidence: 0.5,
      reasoning: 'Réponse de fallback suite à une erreur technique',
    );
  }

  /// Génère un message d'accueil personnalisé pour une nouvelle conversation
  Future<GreetingResponse> generatePersonalizedGreeting(String userId) async {
    try {
      final aiContext = await _contextManager.getAIContext();
      final userType = aiContext['userType'] as String? ?? 'locataire';

      String greeting;
      List<String> suggestions;

      if (userType == 'bailleur') {
        greeting =
            '''👋 Bonjour ! Je suis **Horné**, votre conseillère IA spécialisée en investissement immobilier.

Je suis là pour vous aider à optimiser vos biens, analyser vos performances et maximiser votre rentabilité locative.

Que souhaitez-vous analyser aujourd'hui ?''';

        suggestions = [
          'Analyser mes statistiques',
          'Optimiser mes annonces',
          'Tendances du marché',
        ];
      } else {
        greeting =
            '''👋 Salut ! Moi c'est **Horné**, votre assistante IA immobilière personnelle !

Je suis spécialisée dans la recherche de logements au Cameroun et je connais parfaitement Yaoundé : Bastos, Essos, Melen, Ngousso...

Comment puis-je vous aider dans votre recherche du logement parfait ? 🏠✨''';

        suggestions = [
          'Rechercher un logement',
          'Prix moyens par quartier',
          'Conseils pour visiter',
          'Services autour d\'un quartier',
        ];
      }

      return GreetingResponse(
        content: greeting,
        suggestions: suggestions,
        userContext: aiContext,
        enrichedData: {
          'greetingType': 'personalized',
          'userType': userType,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      AppLogger.error(
        'Error generating personalized greeting: $e',
        'SmartAIOrchestrator',
      );

      // Fallback greeting
      return GreetingResponse(
        content:
            '👋 Bonjour ! Je suis Horné, votre assistante IA immobilière. Comment puis-je vous aider aujourd\'hui ?',
        suggestions: [
          'Rechercher un logement',
          'Informations quartiers',
          'Aide générale',
        ],
        userContext: {},
        enrichedData: {'greetingType': 'fallback'},
      );
    }
  }

  /// Génère des suggestions contextuelles basées sur l'historique utilisateur
  Future<List<String>> generateContextualSuggestions({
    required String userId,
    String? sessionId,
  }) async {
    try {
      final aiContext = await _contextManager.getAIContext();
      final userType = aiContext['userType'] as String? ?? 'locataire';
      final behaviorData = aiContext['behavior'] as Map<String, dynamic>? ?? {};
      final preferredCategories =
          behaviorData['preferredCategories'] as Map<String, dynamic>? ?? {};

      List<String> suggestions = [];

      // Suggestions basées sur le type d'utilisateur
      if (userType == 'bailleur') {
        suggestions.addAll([
          'Analyser mes statistiques',
          'Optimiser mes annonces',
          'Tendances du marché',
        ]);
      } else {
        suggestions.addAll([
          'Rechercher un logement',
          'Prix par quartier',
          'Services environnants',
        ]);
      }

      // Ajouter des suggestions basées sur l'historique
      if (preferredCategories.containsKey('PropertySearch')) {
        suggestions.add('Nouvelle recherche avancée');
      }
      if (preferredCategories.containsKey('MarketAnalysis')) {
        suggestions.add('Analyse de marché détaillée');
      }
      if (preferredCategories.containsKey('LocationInfo')) {
        suggestions.add('Comparer les quartiers');
      }

      // Si on a un sessionId, récupérer le contexte de conversation
      if (sessionId != null) {
        try {
          final conversationHistory =
              await _memoryService.getConversationContext();
          final recentTopics =
              conversationHistory['recentTopics'] as List<String>? ?? [];

          if (recentTopics.contains('budget')) {
            suggestions.add('Logements dans mon budget');
          }
          if (recentTopics.contains('quartier')) {
            suggestions.add('Autres quartiers similaires');
          }
        } catch (e) {
          AppLogger.debug(
            'Could not get conversation context: $e',
            'SmartAIOrchestrator',
          );
        }
      }

      // Limiter à 4 suggestions max et dédupliquer
      return suggestions.take(4).toSet().toList();
    } catch (e) {
      AppLogger.error(
        'Error generating contextual suggestions: $e',
        'SmartAIOrchestrator',
      );
      return [
        'Rechercher un logement',
        'Informations quartiers',
        'Aide générale',
      ];
    }
  }
}

/// Réponse de message d'accueil personnalisé
class GreetingResponse {
  final String content;
  final List<String> suggestions;
  final Map<String, dynamic> userContext;
  final Map<String, dynamic> enrichedData;

  GreetingResponse({
    required this.content,
    required this.suggestions,
    required this.userContext,
    required this.enrichedData,
  });
}
