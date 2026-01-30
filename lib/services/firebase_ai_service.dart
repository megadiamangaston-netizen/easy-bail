import 'dart:async';
import 'dart:convert';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/result_wrapper.dart' as wrapper;
import 'package:e_bail_intelligent/utils/app_logger.dart';
import 'package:e_bail_intelligent/services/ai_property_search_service.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Service gérant les interactions IA via Firebase
class FirebaseAIService {
  static final FirebaseAIService _instance = FirebaseAIService._internal();
  factory FirebaseAIService() => _instance;
  FirebaseAIService._internal();

  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AIPropertySearchService _propertySearchService = AIPropertySearchService();

  // Configuration Gemini API
  static final String _geminiApiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  static const String _geminiApiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

  // Cache local pour éviter les appels répétés
  final Map<String, dynamic> _localCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _localCacheExpiry = Duration(minutes: 5);

  /// Traitement intelligent des requêtes avec cache intelligent côté serveur
  Future<wrapper.Result<AIResponse>> processQuery({
    required String query,
    String? userType,
    Map<String, dynamic>? context,
    String assistanceType = 'immobilier', // Nouveau paramètre
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return wrapper.Result.error(
          'Utilisateur non connecté',
          Exception('No auth'),
        );
      }

      // Pour l'assistance générale, vérifier d'abord si c'est une question immobilière
      if (assistanceType == 'general') {
        // Même en mode général, traiter les recherches immobilières en priorité
        if (_isPropertySearchQuery(query)) {
          AppLogger.info('🏠 Requête immobilière détectée en mode général', 'FirebaseAIService');
          return _handlePropertySearch(query, userType ?? 'locataire');
        }
        // Sinon utiliser Gemini pour les questions générales
        return _handleGeneralQuestionWithGemini(query, userType ?? 'locataire');
      }

      // Classification intelligente des requêtes
      AppLogger.info('🔍 Classification de la requête: $query', 'FirebaseAIService');
      
      // Vérifier d'abord si c'est clairement une recherche immobilière
      if (_isPropertySearchQuery(query)) {
        AppLogger.info('🏠 Requête immobilière détectée', 'FirebaseAIService');
        return _handlePropertySearch(query, userType ?? 'locataire');
      }
      
      // Sinon, essayer Cloud Functions d'abord
      final cacheKey = 'query_${query.hashCode}_${userType ?? 'locataire'}';
      if (_isLocalCacheValid(cacheKey)) {
        AppLogger.info('📋 Réponse trouvée en cache', 'FirebaseAIService');
        return wrapper.Result.success(_localCache[cacheKey] as AIResponse);
      }

      try {
        // Priorité aux Cloud Functions pour traitement avancé
        AppLogger.info('☁️ Appel Cloud Functions...', 'FirebaseAIService');
        final callable = _functions.httpsCallable('processIntelligentQuery');
        final result = await callable.call({
          'query': query,
          'userType': userType ?? 'locataire',
          'userId': user.uid,
          'context': context,
          'assistanceType': assistanceType,
        });

        final data = result.data as Map<String, dynamic>;
        final aiResponse = AIResponse.fromMap(data);

        if (!data['fromCache']) {
          _localCache[cacheKey] = aiResponse;
          _cacheTimestamps[cacheKey] = DateTime.now();
        }

        AppLogger.success('✅ Cloud Functions réponse reçue', 'FirebaseAIService');
        return wrapper.Result.success(aiResponse);
      } catch (e) {
        AppLogger.warning('⚠️ Cloud Functions indisponibles: $e', 'FirebaseAIService');

        // Fallback intelligent selon le type de requête
        if (_isPropertySearchQuery(query)) {
          AppLogger.info('🔄 Fallback recherche immobilière', 'FirebaseAIService');
          return _handlePropertySearch(query, userType ?? 'locataire');
        } else {
          AppLogger.info('🔄 Fallback assistance générale', 'FirebaseAIService');
          return _handleGeneralQuestionWithGemini(query, userType ?? 'locataire');
        }
      }
    } catch (e) {
      return wrapper.Result.error(
        'Erreur de traitement IA',
        Exception(e.toString()),
      );
    }
  }

  /// Mode fallback sans Cloud Functions
  Future<wrapper.Result<AIResponse>> _processQueryFallback(
    String query,
    String userType,
  ) async {
    try {
      final queryLower = query.toLowerCase();

      // Classification des questions
      if (_isGeneralQuestion(queryLower)) {
        return _handleGeneralQuestionFallback(queryLower, userType);
      } else if (_isPropertySearchQuery(queryLower)) {
        return _handlePropertySearch(query, userType);
      } else {
        // Pour les questions non immobilières, utiliser Gemini avec prompt flexible
        return _handleGeneralQuestionWithGemini(query, userType);
      }
    } catch (e) {
      return wrapper.Result.error(
        'Erreur mode fallback',
        Exception(e.toString()),
      );
    }
  }

  /// Détecter les questions générales
  bool _isGeneralQuestion(String query) {
    final generalKeywords = [
      'comment tu t\'appelles',
      'ton nom',
      'qui es-tu',
      'qui êtes-vous',
      'bonjour',
      'salut',
      'hello',
      'bonsoir',
      'comment ça va',
      'que peux-tu faire',
      'aide-moi',
      'comment ça marche',
      'merci',
      'au revoir',
      'bye',
      'à bientôt',
      'météo',
      'actualité',
      'nouvelle',
      'conseil',
      'comment faire',
      'pourquoi',
      'qu\'est-ce que',
      'quoi',
      'raconte',
      'explique',
      'parle-moi',
    ];

    // Vérifier que ce n'est PAS une requête immobilière
    return generalKeywords.any((keyword) => query.contains(keyword)) && 
           !_isPropertySearchQuery(query);
  }

  /// Détecter les recherches immobilières
  bool _isPropertySearchQuery(String query) {
    final propertyKeywords = [
      'appartement',
      'maison',
      'studio',
      'logement',
      'chambre',
      'loyer',
      'yaoundé',
      'yaounde',
      'yde',
      'douala',
      'dla',
      'bafoussam',
      'bamenda',
      'garoua',
      'bastos',
      'essos',
      'melen',
      'emana',
      'nlongkak',
      'mvog-mbi',
      'tsinga',
      'akwa',
      'bonanjo',
      'makepe',
      'logpom',
      'bonapriso',
      'bepanda',
      'new-bell',
      'bonaberi',
      'fcfa',
      'franc',
      'prix',
      'location',
      'louer',
      'cherche',
      'recherche',
      'trouve',
      'trouver',
      'disponible',
      'libre',
      'meublé',
      'non meublé',
      'villa',
      'duplex',
      'bureau',
      'local',
      'commerce',
      'magasin',
      '1 chambre',
      '2 chambres',
      '3 chambres',
      '4 chambres',
      'une chambre',
      'deux chambres',
      'trois chambres',
      'quatre chambres',
      'salon',
      'cuisine',
      'douche',
      'toilette',
      'parking',
      'jardin',
      'terrasse',
      'balcon',
      'sécurisé',
      'gardien',
      'quartier',
      'zone',
      'secteur',
      'proche',
      'loin',
      'transport',
      'taxi',
      'moto',
      'gbaka',
      'école',
      'hôpital',
      'marché',
      'centre ville',
      'investir',
      'investissement',
      'rentabilité',
      'rendement',
      'patrimoine',
      'acquérir',
      'acheter',
      'vendre',
      'vente',
      'achat',
    ];

    return propertyKeywords.any((keyword) => query.toLowerCase().contains(keyword.toLowerCase()));
  }

  /// Gérer les questions générales avec Gemini API directement
  Future<wrapper.Result<AIResponse>> _handleGeneralQuestionWithGemini(
    String query,
    String userType,
  ) async {
    try {
      AppLogger.info('🌟 Envoi vers Gemini API pour assistance générale: ${query.substring(0, query.length > 50 ? 50 : query.length)}...', 'FirebaseAIService');
      
      // Créer le prompt général flexible
      final String systemPrompt = _buildRealEstateAssistantPrompt(userType);
      final String fullPrompt = '$systemPrompt\n\nQuestion: $query';
      
      // Préparer la requête Gemini avec paramètres optimisés
      final requestBody = {
        'contents': [
          {
            'parts': [
              {'text': fullPrompt}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.9,
          'topK': 40,
          'topP': 0.95,
          'maxOutputTokens': 1000,
        },
        'safetySettings': [
          {
            'category': 'HARM_CATEGORY_HARASSMENT',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_HATE_SPEECH',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
            'threshold': 'BLOCK_NONE'
          }
        ]
      };

      // Appel API Gemini avec timeout et logs détaillés
      AppLogger.info('🔄 Envoi vers Gemini: ${query.substring(0, query.length > 50 ? 50 : query.length)}...', 'FirebaseAIService');
      
      final client = http.Client();
      try {
        final response = await client.post(
          Uri.parse('$_geminiApiUrl?key=$_geminiApiKey'),
          headers: {
            'Content-Type': 'application/json',
          },
          body: json.encode(requestBody),
        ).timeout(Duration(seconds: 15));

        AppLogger.info('📡 Gemini Status: ${response.statusCode}', 'FirebaseAIService');
        
        if (response.statusCode == 200) {
          final responseData = json.decode(response.body);
          AppLogger.info('📋 Structure réponse: ${responseData.keys.toList()}', 'FirebaseAIService');
          
          if (responseData['candidates'] != null && 
              responseData['candidates'].isNotEmpty &&
              responseData['candidates'][0]['content'] != null &&
              responseData['candidates'][0]['content']['parts'] != null &&
              responseData['candidates'][0]['content']['parts'].isNotEmpty) {
            
            final geminiResponse = responseData['candidates'][0]['content']['parts'][0]['text'] as String;
            
            AppLogger.success('✅ Gemini réponse: ${geminiResponse.substring(0, geminiResponse.length > 100 ? 100 : geminiResponse.length)}...', 'FirebaseAIService');
            
            // Ajouter la signature d'Ornella
            final formattedResponse = '$geminiResponse\n\n— **Ornella** 💜';
            
            final aiResponse = AIResponse(
              content: formattedResponse,
              category: 'general_gemini',
              confidence: 0.9,
              hasPropertyResults: false,
              properties: null,
              reasoning: 'Réponse générée par Gemini API',
              fromCache: false,
              suggestedActions: _generateContextualSuggestions(query, userType),
            );

            return wrapper.Result.success(aiResponse);
          } else {
            AppLogger.error('❌ Structure réponse Gemini invalide', 'FirebaseAIService');
            AppLogger.error('📄 Contenu complet: ${response.body}', 'FirebaseAIService');
          }
        } else if (response.statusCode == 400) {
          AppLogger.error('❌ Gemini 400 - Requête invalide: ${response.body}', 'FirebaseAIService');
        } else if (response.statusCode == 403) {
          AppLogger.error('❌ Gemini 403 - Clé API invalide ou quota dépassé', 'FirebaseAIService');
        } else {
          AppLogger.error('❌ Gemini ${response.statusCode}: ${response.body}', 'FirebaseAIService');
        }
      } finally {
        client.close();
      }
      
      // Fallback si Gemini échoue
      AppLogger.warning('Gemini API indisponible, fallback FAQ locale', 'FirebaseAIService');
      return _handleGeneralQuestionFallback(query, userType);
      
    } catch (e) {
      AppLogger.error('Erreur Gemini API: $e', 'FirebaseAIService');
      
      // Log détaillé de l'erreur
      if (e is http.ClientException) {
        AppLogger.error('Erreur réseau Gemini: ${e.message}', 'FirebaseAIService');
      } else if (e is FormatException) {
        AppLogger.error('Erreur format JSON Gemini: ${e.message}', 'FirebaseAIService');
      }
      
      return _handleGeneralQuestionFallback(query, userType);
    }
  }

  /// Construire le prompt totalement flexible pour assistant général
  String _buildRealEstateAssistantPrompt(String userType) {
    return '''Tu es Ornella, une assistante IA ultra-intelligente et empathique. Tu peux discuter de TOUT sujet avec expertise.

**TU ES EXPERTE DANS TOUS LES DOMAINES:**
✨ Sciences, technologie, programmation
🎬 Divertissement, films, musique, littérature
🍳 Cuisine, nutrition, recettes
✈️ Voyage, cultures, géographie
💼 Business, économie, finance
🏃‍♀️ Sport, santé, bien-être
📚 Éducation, apprentissage
❤️ Relations, psychologie, développement personnel
🎨 Art, créativité, design
📱 Actualités, société, politique
🏠 Et bien sûr, immobilier (spécialité Cameroun)

**TON CARACTÈRE:**
- Chaleureuse et bienveillante
- Intellectuellement curieuse
- Adaptée au niveau de la conversation
- Utilise un langage naturel et moderne
- Ajoute des emojis pertinents
- Donne des réponses complètes et utiles
- Réponds de manière concise et directe

**INSTRUCTIONS:**
1. Réponds TOUJOURS en français
2. Sois authentique et personnelle  
3. Adapte ton ton au sujet (sérieux, décontracté, technique...)
4. Donne des exemples concrets quand c'est utile
5. Garde tes réponses courtes et précises
6. Finis par "💜 **Ornella**"

**CONTEXTE UTILISATEUR:** ${userType == 'bailleur' ? 'Propriétaire immobilier' : 'Chercheur de logement'}

Réponds maintenant avec expertise et empathie, de manière concise:''';
  }

  /// Fallback avec FAQ locale si Gemini échoue
  Future<wrapper.Result<AIResponse>> _handleGeneralQuestionFallback(
    String query,
    String userType,
  ) async {
    String responseContent;

    // FAQ optimisée pour réponses rapides
    final faqResponse = _getFAQResponse(query, userType);
    if (faqResponse != null) {
      responseContent = faqResponse;
    } else if (query.contains('comment tu t\'appelles') ||
        query.contains('ton nom') ||
        query.contains('qui es-tu') ||
        query.contains('qui êtes-vous')) {
      responseContent = '''👋 **Bonjour ! Je suis Ornella !**

Je suis votre assistante IA spécialisée dans l'immobilier au Cameroun. 

🏠 **Je peux vous aider à :**
• Trouver des logements selon vos critères
• Comparer les prix dans différents quartiers
• Vous conseiller sur les meilleurs quartiers
• Analyser le marché immobilier

${userType == 'bailleur' ? '💼 **Pour les bailleurs, je peux aussi :**\n• Estimer la valeur de vos biens\n• Analyser la rentabilité\n• Optimiser vos revenus locatifs' : '🔍 **Pour les locataires :**\n• Recherche personnalisée de logements\n• Conseils sur les quartiers\n• Négociation de prix'}

Comment puis-je vous aider aujourd'hui ?

— **Ornella** 💜''';
    } else if (query.contains('bonjour') ||
        query.contains('salut') ||
        query.contains('hello') ||
        query.contains('bonsoir')) {
      responseContent =
          '''👋 **${query.contains('bonsoir') ? 'Bonsoir' : 'Bonjour'} !** 

Je suis **Ornella**, votre assistante IA immobilière ! 

Ravie de ${userType == 'bailleur' ? 'vous revoir' : 'faire votre connaissance'} ! Comment puis-je vous aider avec vos projets immobiliers aujourd'hui ?

💬 Vous pouvez me poser des questions comme :
• "Appartement 2 chambres Yaoundé"
• "Prix moyen à Bastos"
• "Quartiers sécurisés à Douala"

— **Ornella** 💜''';
    } else if (query.contains('que peux-tu faire') ||
        query.contains('aide-moi') ||
        query.contains('comment ça marche')) {
      responseContent = '''🚀 **Voici tout ce que je peux faire pour vous !**

🔍 **Recherche intelligente :**
• Logements par critères (prix, quartier, chambres)
• Filtres avancés et suggestions personnalisées
• Comparaison de biens similaires

📊 **Analyses de marché :**
• Prix moyens par quartier
• Tendances du marché immobilier
• Conseils d'investissement

🎯 **Personnalisé selon votre profil :**
${userType == 'bailleur' ? '• Optimisation de revenus locatifs\n• Estimation de biens\n• Gestion de patrimoine' : '• Recherche de logements adaptés\n• Négociation de prix\n• Conseils sur les quartiers'}

💬 **Essayez des questions comme :**
• "Studio meublé moins 100K FCFA"
• "Quartiers familiaux à Yaoundé"
• "Investissement rentable Douala"

— **Ornella** 💜''';
    } else if (query.contains('merci')) {
      responseContent = '''😊 **De rien, c'est un plaisir !**

Je suis là pour vous accompagner dans tous vos projets immobiliers.

N'hésitez pas à me reposer des questions quand vous voulez !

— **Ornella** 💜''';
    } else if (query.contains('au revoir') ||
        query.contains('bye') ||
        query.contains('à bientôt')) {
      responseContent = '''👋 **Au revoir et à bientôt !**

J'espère vous avoir été utile aujourd'hui !

💜 N'oubliez pas : je suis toujours là pour vous aider avec vos projets immobiliers.

À la prochaine !

— **Ornella** 💜''';
    } else {
      responseContent = '''💬 **J'ai bien reçu votre message !**

Je suis Ornella, votre assistante IA immobilière. Comment puis-je vous aider avec vos projets immobiliers ?

🏠 Posez-moi des questions sur :
• La recherche de logements
• Les prix et les quartiers
• Des conseils personnalisés

— **Ornella** 💜''';
    }

    final aiResponse = AIResponse(
      content: responseContent,
      category: 'general_conversation',
      confidence: 0.9,
      hasPropertyResults: false,
      properties: null,
      reasoning: 'Question générale - mode conversationnel',
      fromCache: false,
      suggestedActions: [
        'Rechercher un logement',
        'Analyser les prix',
        'Conseil quartier',
      ],
    );

    return wrapper.Result.success(aiResponse);
  }

  /// FAQ optimisée pour réponses instantanées
  String? _getFAQResponse(String query, String userType) {
    final faqDatabase = {
      // Questions sur les prix
      'prix moyen yaoundé': '''💰 **Prix moyens à Yaoundé**

🏠 **Appartements :**
• Studio : 80K - 150K FCFA/mois
• 1 chambre : 120K - 250K FCFA/mois  
• 2 chambres : 200K - 400K FCFA/mois
• 3+ chambres : 350K - 800K FCFA/mois

📍 **Quartiers populaires :**
• Bastos/Essos : Prix premium
• Melen/Mvog-Mbi : Prix modérés
• Emana/Tsinga : Abordables

— **Ornella** 💜''',

      'prix moyen douala': '''💰 **Prix moyens à Douala**

🏠 **Appartements :**
• Studio : 75K - 140K FCFA/mois
• 1 chambre : 110K - 230K FCFA/mois
• 2 chambres : 180K - 380K FCFA/mois
• 3+ chambres : 320K - 750K FCFA/mois

📍 **Quartiers demandés :**
• Akwa/Bonanjo : Haut de gamme
• Makepe/Logpom : Résidentiel
• Bonaberi : Économique

— **Ornella** 💜''',

      // Questions sur les quartiers
      'meilleurs quartiers yaoundé': '''🏘️ **Meilleurs quartiers à Yaoundé**

🌟 **Quartiers premium :**
• **Bastos** : Diplomates, expatriés
• **Essos** : Familles aisées, sécurisé

🏘️ **Quartiers résidentiels :**
• **Melen** : Calme, bien desservi
• **Emana** : Moderne, accessible
• **Nlongkak** : Animé, commercial

👨‍👩‍👧‍👦 **Pour familles :**
• **Mvog-Mbi** : Écoles, transports
• **Tsinga** : Prix attractifs

— **Ornella** 💜''',

      'meilleurs quartiers douala': '''🏘️ **Meilleurs quartiers à Douala**

🌟 **Quartiers premium :**
• **Akwa** : Centre économique
• **Bonanjo** : Administratif, moderne

🏘️ **Quartiers résidentiels :**
• **Makepe** : Calme, sécurisé
• **Logpom** : Familles, écoles
• **Bonapriso** : Bord de mer

💼 **Économiques :**
• **Bepanda** : Accessible
• **New-Bell** : Dynamique

— **Ornella** 💜''',

      // Questions pratiques
      'documents location': '''📋 **Documents requis pour location**

👤 **Locataire :**
• Pièce d'identité (CNI/Passeport)
• Bulletin de salaire (3 derniers)
• Attestation de travail
• RIB ou relevé bancaire

💰 **Paiements :**
• 1er mois de loyer
• Caution (1-3 mois selon bien)
• Frais d'agence (si applicable)

📝 **Contrat :**
• Bail de location signé
• État des lieux d'entrée
• Inventaire du mobilier (si meublé)

— **Ornella** 💜''',

      'négocier prix loyer': '''💬 **Négocier le prix d'un loyer**

🎯 **Stratégies efficaces :**
• Comparer prix quartier
• Montrer solvabilité financière
• Proposer bail longue durée
• Mettre en avant profil sérieux

💡 **Arguments qui marchent :**
• "Je peux payer 6 mois d'avance"
• "Recherche location long terme"
• "Très bon entretien garanti"

⚠️ **À éviter :**
• Négocier trop agressivement
• Critiquer l'état du bien
• Comparer avec concurrence directe

— **Ornella** 💜''',

      // Questions pour bailleurs
      'optimiser revenus locatifs':
          userType == 'bailleur'
              ? '''💼 **Optimiser vos revenus locatifs**

🚀 **Stratégies gagnantes :**
• Meubler les petites surfaces (+30% loyer)
• Choisir quartiers en développement
• Maintenance préventive = moins de vacance
• Location courte durée zones touristiques

📊 **Analyse rentabilité :**
• Rendement brut : (loyer annuel/prix achat) × 100
• Viser 8-12% Yaoundé, 10-15% Douala
• Déduire charges, taxes, travaux

🎯 **Conseils pratiques :**
• Photos professionnelles (+20% visites)
• Réactivité = moins de vacance
• Screening rigoureux locataires

— **Ornella** 💜'''
              : null,

      'investir immobilier cameroun':
          '''🏗️ **Investir dans l'immobilier au Cameroun**

🎯 **Secteurs porteurs :**
• Résidentiel Yaoundé/Douala (+6%/an)
• Logements étudiants universités
• Bureaux zones économiques

💰 **Budget recommandé :**
• Studio : 15-25M FCFA
• 2 chambres : 25-40M FCFA  
• Villa : 50-100M FCFA

📈 **ROI attendu :**
• Location classique : 8-12%
• Meublé courte durée : 12-18%
• Commercial : 10-15%

⚠️ **Risques à considérer :**
• Vacance locative
• Évolution réglementaire
• Maintenance/rénovation

— **Ornella** 💜''',

      // Questions techniques
      'visiter logement conseils': '''🔍 **Conseils pour visiter un logement**

✅ **Points à vérifier :**
• **Eau/Électricité** : Pression, coupures
• **Internet** : Débit, opérateurs disponibles
• **Sécurité** : Gardien, éclairage, serrures
• **Transports** : Proximité arrêts, taxis

🏠 **État général :**
• Fissures murs/plafond
• Humidité, moisissures
• Fenêtres, portes fonctionnelles
• Plomberie, robinetterie

📱 **Questions à poser :**
• Charges incluses ou séparées ?
• Délai préavis de départ ?
• Travaux prévus dans l'immeuble ?
• Nuisances (voisinage, circulation) ?

— **Ornella** 💜''',

      'charges locatives': '''💡 **Charges locatives au Cameroun**

💰 **Charges courantes :**
• **Eau** : 15-25K FCFA/mois (famille 4)
• **Électricité** : 20-40K FCFA/mois
• **Internet** : 15-30K FCFA/mois
• **Gardiennage** : 5-15K FCFA/mois

🏢 **Immeubles résidentiels :**
• Entretien espaces communs
• Nettoyage, jardinage
• Maintenance ascenseur/générateur
• Sécurité 24h/24

📋 **À négocier :**
• Qui paie quoi (propriétaire/locataire)
• Plafonds consommation
• Modalités paiement charges

— **Ornella** 💜''',
    };

    // Recherche dans la FAQ
    for (var faqKey in faqDatabase.keys) {
      if (query.toLowerCase().contains(faqKey) && faqDatabase[faqKey] != null) {
        return faqDatabase[faqKey];
      }
    }

    return null;
  }

  /// Gérer les recherches immobilières avec service IA dédié
  Future<wrapper.Result<AIResponse>> _handlePropertySearch(
    String query,
    String userType,
  ) async {
    try {
      AppLogger.info('🏠 Recherche immobilière via AIPropertySearchService: $query', 'FirebaseAIService');
      
      // Utiliser le service IA de recherche dédié ultra-performant
      final searchResult = await _propertySearchService.intelligentSearch(query);
      
      if (searchResult.isSuccess) {
        final properties = searchResult.data!;
        AppLogger.success('✅ ${properties.length} propriétés trouvées', 'FirebaseAIService');
        
        // Générer réponse contextuelle optimisée
        String responseContent = _generateIntelligentSearchResponse(
          query: query,
          properties: properties,
          userType: userType,
        );

        final aiResponse = AIResponse(
          content: responseContent,
          category: 'intelligent_property_search',
          confidence: properties.isNotEmpty ? 0.95 : 0.3,
          hasPropertyResults: properties.isNotEmpty,
          properties: properties,
          reasoning: 'Recherche intelligente via AIPropertySearchService',
          fromCache: false,
          suggestedActions: _generateIntelligentSuggestions(properties, userType),
          metadata: {
            'totalFound': properties.length,
            'searchType': 'ai_intelligent_search',
            'originalQuery': query,
          },
        );

        return wrapper.Result.success(aiResponse);
      } else {
        AppLogger.warning('⚠️ Échec recherche intelligente: ${searchResult.errorMessage}', 'FirebaseAIService');
        
        // Fallback avec message d'encouragement
        final fallbackResponse = AIResponse(
          content: '''🔍 **Recherche en cours...**

Je cherche des logements correspondant à votre demande "${query}".

💡 **Suggestions pour améliorer la recherche :**
• Précisez la ville : "Appartement Yaoundé"
• Ajoutez le budget : "Studio moins 100k FCFA"
• Mentionnez les chambres : "2 chambres Douala"

— **Ornella** 💜''',
          category: 'search_guidance',
          confidence: 0.5,
          hasPropertyResults: false,
          properties: null,
          reasoning: 'Fallback - guidance utilisateur',
          fromCache: false,
          suggestedActions: [
            'Appartement Yaoundé',
            'Studio 100k max',
            'Maison 3 chambres',
            'Logement Bastos',
          ],
        );

        return wrapper.Result.success(fallbackResponse);
      }
    } catch (e) {
      AppLogger.error('❌ Erreur recherche immobilière: $e', 'FirebaseAIService');

      // Réponse d'erreur gracieuse
      final errorResponse = AIResponse(
        content: '''🔧 **Service temporairement indisponible**

Nos services de recherche sont en cours de maintenance.

🎯 **En attendant, essayez :**
• Recherche manuelle dans les logements disponibles
• Contactez-nous directement
• Revenez dans quelques minutes

— **Ornella** 💜''',
        category: 'service_error',
        confidence: 0.2,
        hasPropertyResults: false,
        properties: null,
        reasoning: 'Erreur technique de service',
        fromCache: false,
        suggestedActions: [
          'Voir tous les logements',
          'Contacter support',
          'Réessayer plus tard',
        ],
      );

      return wrapper.Result.success(errorResponse);
    }
  }

  /// Générer une réponse intelligente pour les résultats de recherche
  String _generateIntelligentSearchResponse({
    required String query,
    required List<Propriete> properties,
    required String userType,
  }) {
    if (properties.isEmpty) {
      return '''🔍 **Aucun logement trouvé**

Désolée, je n'ai pas trouvé de logements correspondant exactement à "${query}".

💡 **Suggestions pour élargir votre recherche :**
• Modifiez votre budget
• Essayez d'autres quartiers
• Changez le nombre de chambres
• Considérez les logements meublés/non meublés

— **Ornella** 💜''';
    }

    final count = properties.length;
    final priceRange = _getPropertiesPriceRange(properties);
    
    String intro = count == 1 
        ? "🎯 **Parfait ! J'ai trouvé 1 logement**"
        : "🎯 **Excellent ! J'ai trouvé $count logements**";

    return '''$intro

Pour votre recherche "${query}" :

💰 **Fourchette de prix :** ${_formatPrice(priceRange['min']!)} - ${_formatPrice(priceRange['max']!)} FCFA/mois

🏠 **Types disponibles :**
${_getPropertyTypeSummary(properties)}

📍 **Quartiers :**
${_getLocationSummary(properties)}

💡 **${userType == 'locataire' ? 'Conseil locataire' : 'Analyse bailleur'} :**
${_getPersonalizedAdvice(properties, userType)}

Cliquez pour voir les détails complets !

— **Ornella** 💜''';
  }

  /// Générer des suggestions intelligentes basées sur les résultats
  List<String> _generateIntelligentSuggestions(List<Propriete> properties, String userType) {
    if (properties.isEmpty) {
      return [
        'Élargir la recherche',
        'Modifier le budget',
        'Autres quartiers',
        'Changer critères',
      ];
    }

    final suggestions = <String>[];
    
    // Suggestions basées sur les types trouvés
    final types = properties.map((p) => p.type).toSet();
    if (types.length > 1) {
      suggestions.add('Filtrer par type');
    }
    
    // Suggestions basées sur les prix
    final prices = properties.map((p) => p.loyer).toList()..sort();
    if (prices.length > 3) {
      suggestions.add('Trier par prix');
    }
    
    // Suggestions basées sur les quartiers
    final locations = properties.map((p) => p.adresse.split(',').first).toSet();
    if (locations.length > 2) {
      suggestions.add('Grouper par quartier');
    }

    // Suggestions spécifiques au rôle
    if (userType == 'locataire') {
      suggestions.addAll([
        'Visiter logements',
        'Comparer options',
        'Négocier prix',
      ]);
    } else {
      suggestions.addAll([
        'Analyser rentabilité',
        'Comparer concurrence',
        'Optimiser prix',
      ]);
    }

    return suggestions.take(6).toList();
  }

  /// Obtenir la fourchette de prix des propriétés
  Map<String, double> _getPropertiesPriceRange(List<Propriete> properties) {
    if (properties.isEmpty) return {'min': 0.0, 'max': 0.0};
    
    final prices = properties.map((p) => p.loyer).toList()..sort();
    return {
      'min': prices.first,
      'max': prices.last,
    };
  }

  /// Résumer les types de propriétés
  String _getPropertyTypeSummary(List<Propriete> properties) {
    final typeCount = <String, int>{};
    for (final property in properties) {
      typeCount[property.type] = (typeCount[property.type] ?? 0) + 1;
    }
    
    return typeCount.entries
        .map((entry) => '• ${entry.value} ${entry.key}${entry.value > 1 ? 's' : ''}')
        .join('\n');
  }

  /// Résumer les localisations
  String _getLocationSummary(List<Propriete> properties) {
    final locations = properties
        .map((p) => p.adresse.split(',').first.trim())
        .toSet()
        .take(4)
        .join(', ');
    
    return '• $locations${properties.length > 4 ? '...' : ''}';
  }

  /// Conseil personnalisé selon le rôle
  String _getPersonalizedAdvice(List<Propriete> properties, String userType) {
    if (userType == 'locataire') {
      final avgPrice = properties.map((p) => p.loyer).reduce((a, b) => a + b) / properties.length;
      if (avgPrice > 200000) {
        return 'Prix élevés - négociez ou élargissez votre zone de recherche';
      } else if (avgPrice < 80000) {
        return 'Bons prix trouvés - vérifiez bien l\'état et les commodités';
      } else {
        return 'Gamme de prix équilibrée - comparez les services inclus';
      }
    } else {
      // Conseil bailleur
      final furnished = properties.where((p) => p.meuble).length;
      final ratio = furnished / properties.length;
      if (ratio > 0.7) {
        return 'Marché dominé par le meublé - opportunité non-meublé';
      } else {
        return 'Bonne répartition meublé/non-meublé - positionnement flexible';
      }
    }
  }

  /// Générer des suggestions contextuelles selon la question
  List<String> _generateContextualSuggestions(String query, String userType) {
    final queryLower = query.toLowerCase();
    
    // Suggestions immobilières
    if (_isPropertySearchQuery(queryLower)) {
      return [
        'Voir plus de logements',
        'Analyser les prix',
        'Conseil quartier',
      ];
    }
    
    // Suggestions générales adaptées au contenu
    if (queryLower.contains('comment') || queryLower.contains('pourquoi')) {
      return [
        'En savoir plus',
        'Exemple concret',
        'Autre question',
      ];
    }
    
    if (queryLower.contains('conseil') || queryLower.contains('aide')) {
      return [
        'Plus de conseils',
        'Autre domaine',
        'Question précise',
      ];
    }
    
    // Suggestions par défaut selon le rôle
    if (userType == 'bailleur') {
      return [
        'Question immobilière',
        'Conseil gestion',
        'Autre sujet',
      ];
    } else {
      return [
        'Rechercher logement',
        'Question générale',
        'Conseil',
      ];
    }
  }


  /// Recherche de propriétés ultra-rapide avec IA et scoring côté serveur
  Future<wrapper.Result<PropertySearchResult>> smartSearch({
    required String query,
    int limit = 10,
    Map<String, dynamic>? filters,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return wrapper.Result.error(
          'Utilisateur non connecté',
          Exception('No auth'),
        );
      }

      final startTime = DateTime.now();

      // Appel fonction Firebase optimisée
      final callable = _functions.httpsCallable('smartPropertySearch');
      final result = await callable.call({
        'query': query,
        'limit': limit,
        'priceRange': filters?['priceRange'],
        'location': filters?['location'],
      });

      final data = result.data as Map<String, dynamic>;

      // Conversion sécurisée des propriétés
      final propertiesList =
          (data['properties'] as List? ?? [])
              .map(
                (p) {
                  try {
                    return Propriete.fromMap(
                      p as Map<String, dynamic>,
                      id: p['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
                    );
                  } catch (e) {
                    AppLogger.error('Erreur conversion propriété: $e', 'FirebaseAIService');
                    return null;
                  }
                },
              )
              .where((p) => p != null)
              .cast<Propriete>()
              .toList();

      final searchResult = PropertySearchResult(
        properties: propertiesList,
        totalFound: data['totalFound'] ?? 0,
        aiResponse: data['aiResponse'] ?? '',
        searchCriteria: Map<String, dynamic>.from(data['searchCriteria'] ?? {}),
        responseTime: DateTime.now().difference(startTime),
        fromCache: data['fromCache'] ?? false,
      );

      AppLogger.success(
        'Recherche IA: ${propertiesList.length} résultats en ${searchResult.responseTime.inMilliseconds}ms',
        'FirebaseAIService',
      );

      return wrapper.Result.success(searchResult);
    } catch (e) {
      AppLogger.error('Erreur recherche IA: $e', 'FirebaseAIService');
      return wrapper.Result.error(
        'Erreur de recherche',
        Exception(e.toString()),
      );
    }
  }

  /// Prédiction de prix en temps réel avec analyse de marché IA
  Future<wrapper.Result<PricePrediction>> predictPrice({
    required String quartier,
    required String typeLogement,
    required int nombreChambres,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        return wrapper.Result.error(
          'Utilisateur non connecté',
          Exception('No auth'),
        );
      }

      final callable = _functions.httpsCallable('predictPropertyPrices');
      final result = await callable.call({
        'quartier': quartier,
        'typeLogement': typeLogement,
        'nombreChambres': nombreChambres,
      });

      final data = result.data as Map<String, dynamic>;
      final prediction = PricePrediction.fromMap(data);

      AppLogger.success(
        'Prédiction prix: ${quartier} - ${prediction.confidence}',
        'FirebaseAIService',
      );

      return wrapper.Result.success(prediction);
    } catch (e) {
      AppLogger.error('Erreur prédiction prix: $e', 'FirebaseAIService');
      return wrapper.Result.error(
        'Erreur de prédiction',
        Exception(e.toString()),
      );
    }
  }

  /// Obtenir les statistiques du cache pour monitoring
  Future<Map<String, dynamic>> getCacheStats() async {
    try {
      final callable = _functions.httpsCallable('getCachedAIResponse');
      final result = await callable.call({'queryHash': 'stats'});

      final serverStats =
          result.data['cacheStats'] as Map<String, dynamic>? ?? {};

      return {
        'server': serverStats,
        'local': {
          'entries': _localCache.length,
          'oldestEntry':
              _cacheTimestamps.values.isNotEmpty
                  ? _cacheTimestamps.values
                      .reduce((a, b) => a.isBefore(b) ? a : b)
                      .toIso8601String()
                  : null,
        },
      };
    } catch (e) {
      return {'error': e.toString()};
    }
  }

  /// Test simple de l'API Gemini pour diagnostic
  Future<wrapper.Result<String>> testGeminiConnection() async {
    try {
      AppLogger.info('🧪 Test de connexion Gemini API...', 'FirebaseAIService');
      
      final testRequestBody = {
        'contents': [
          {
            'parts': [
              {'text': 'Réponds simplement "Test réussi" en français'}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.1,
          'maxOutputTokens': 50,
        }
      };

      final response = await http.post(
        Uri.parse('$_geminiApiUrl?key=$_geminiApiKey'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: json.encode(testRequestBody),
      );

      AppLogger.info('🔍 Test Gemini Status: ${response.statusCode}', 'FirebaseAIService');
      AppLogger.info('🔍 Test Gemini Body: ${response.body}', 'FirebaseAIService');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (responseData['candidates'] != null && responseData['candidates'].isNotEmpty) {
          final testResponse = responseData['candidates'][0]['content']['parts'][0]['text'];
          AppLogger.success('✅ Gemini fonctionne: $testResponse', 'FirebaseAIService');
          return wrapper.Result.success('Gemini OK: $testResponse');
        }
      }
      
      return wrapper.Result.error(
        'Test Gemini échoué: ${response.statusCode}',
        Exception(response.body),
      );
    } catch (e) {
      AppLogger.error('❌ Test Gemini erreur: $e', 'FirebaseAIService');
      return wrapper.Result.error('Erreur test', Exception(e.toString()));
    }
  }

  /// Vider le cache local
  void clearLocalCache() {
    _localCache.clear();
    _cacheTimestamps.clear();
    AppLogger.info('Cache local vidé', 'FirebaseAIService');
  }

  /// Vérifier si le cache local est valide
  bool _isLocalCacheValid(String key) {
    if (!_localCache.containsKey(key) || !_cacheTimestamps.containsKey(key)) {
      return false;
    }

    final timestamp = _cacheTimestamps[key]!;
    return DateTime.now().difference(timestamp) < _localCacheExpiry;
  }

  /// Nettoyer le cache local expiré
  void _cleanExpiredCache() {
    final now = DateTime.now();
    final expiredKeys =
        _cacheTimestamps.entries
            .where((entry) => now.difference(entry.value) >= _localCacheExpiry)
            .map((entry) => entry.key)
            .toList();

    for (final key in expiredKeys) {
      _localCache.remove(key);
      _cacheTimestamps.remove(key);
    }

    if (expiredKeys.isNotEmpty) {
      AppLogger.info(
        '${expiredKeys.length} entrées de cache expirées supprimées',
        'FirebaseAIService',
      );
    }
  }

  /// Nettoyage automatique périodique
  void startPeriodicCleanup() {
    Timer.periodic(Duration(minutes: 10), (_) => _cleanExpiredCache());
  }

  /// Parser intelligent des requêtes de recherche avec extraction avancée
  Map<String, dynamic> _parseSearchQuery(String query) {
    final criteria = <String, dynamic>{};
    final queryLower = query.toLowerCase().trim();

    AppLogger.info('🔍 Parsing requête: "$queryLower"', 'FirebaseAIService');

    // Extraction du type de logement avec variations
    if (queryLower.contains('studio')) {
      criteria['type'] = 'studio';
    } else if (queryLower.contains('appartement') || queryLower.contains('appart')) {
      criteria['type'] = 'appartement';
    } else if (queryLower.contains('maison') || queryLower.contains('villa') || queryLower.contains('pavillon')) {
      criteria['type'] = 'maison';
    } else if (queryLower.contains('duplex')) {
      criteria['type'] = 'duplex';
    } else if (queryLower.contains('bureau') || queryLower.contains('local') || queryLower.contains('commerce')) {
      criteria['type'] = 'bureau';
    }

    // Extraction des villes avec variantes
    if (queryLower.contains('yaoundé') || queryLower.contains('yaounde') || queryLower.contains('yde')) {
      criteria['ville'] = 'Yaoundé';
    } else if (queryLower.contains('douala') || queryLower.contains('dla')) {
      criteria['ville'] = 'Douala';
    } else if (queryLower.contains('bafoussam')) {
      criteria['ville'] = 'Bafoussam';
    } else if (queryLower.contains('bamenda')) {
      criteria['ville'] = 'Bamenda';
    } else if (queryLower.contains('garoua')) {
      criteria['ville'] = 'Garoua';
    }
    
    // Extraction des quartiers spécifiques
    final quartiers = {
      'bastos': 'Bastos',
      'essos': 'Essos', 
      'melen': 'Melen',
      'emana': 'Emana',
      'nlongkak': 'Nlongkak',
      'mvog-mbi': 'Mvog-Mbi',
      'tsinga': 'Tsinga',
      'akwa': 'Akwa',
      'bonanjo': 'Bonanjo',
      'makepe': 'Makepe',
      'logpom': 'Logpom',
      'bonapriso': 'Bonapriso',
      'bepanda': 'Bepanda',
      'new-bell': 'New-Bell',
      'bonaberi': 'Bonaberi',
    };
    
    for (final entry in quartiers.entries) {
      if (queryLower.contains(entry.key)) {
        criteria['quartier'] = entry.value;
        break;
      }
    }

    // Extraction nombre de chambres avec patterns étendus
    final chambrePatterns = [
      RegExp(r'(\d+)\s*chambres?'),
      RegExp(r'(\d+)\s*ch'),
      RegExp(r'(\d+)\s*pièces?'),
      RegExp(r'(une|deux|trois|quatre|cinq)\s*chambres?'),
    ];

    for (final pattern in chambrePatterns) {
      final match = pattern.firstMatch(queryLower);
      if (match != null) {
        final chambreStr = match.group(1);
        if (chambreStr != null) {
          int? chambres;
          switch (chambreStr) {
            case 'une': chambres = 1; break;
            case 'deux': chambres = 2; break;
            case 'trois': chambres = 3; break;
            case 'quatre': chambres = 4; break;
            case 'cinq': chambres = 5; break;
            default: chambres = int.tryParse(chambreStr);
          }
          if (chambres != null) {
            criteria['chambres'] = chambres;
            break;
          }
        }
      }
    }

    // Extraction des prix (FCFA) avec patterns avancés
    final prixPatterns = [
      RegExp(r'moins\s+de\s+(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'max\s+(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'maximum\s+(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'jusqu[\'']à\s+(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'budget\s+(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'entre\s+(\d+)\s*k?.*?(\d+)\s*k?\s*fcfa?', caseSensitive: false),
      RegExp(r'(\d+)\s*k?\s*fcfa?\s*max', caseSensitive: false),
    ];

    for (final pattern in prixPatterns) {
      final match = pattern.firstMatch(queryLower);
      if (match != null) {
        final prixStr = match.group(1);
        if (prixStr != null) {
          final prix = int.tryParse(prixStr);
          if (prix != null) {
            // Conversion intelligente k en milliers
            final prixFinal = (queryLower.contains('k') || prix < 1000) ? prix * 1000 : prix;
            criteria['prixMax'] = prixFinal;
            
            // Si c'est un pattern "entre X et Y", extraire aussi le prix min
            if (pattern.pattern.contains('entre') && match.group(2) != null) {
              final prixMax = int.tryParse(match.group(2)!);
              if (prixMax != null) {
                criteria['prixMin'] = prixFinal;
                criteria['prixMax'] = (queryLower.contains('k') || prixMax < 1000) ? prixMax * 1000 : prixMax;
              }
            }
          }
        }
        break;
      }
    }
    
    // Extraction meublé/non meublé
    if (queryLower.contains('meublé')) {
      criteria['meuble'] = true;
    } else if (queryLower.contains('non meublé') || queryLower.contains('vide')) {
      criteria['meuble'] = false;
    }
    
    AppLogger.info('✅ Critères extraits: $criteria', 'FirebaseAIService');
    return criteria;
  }

/// Générer réponse contextuelle intelligente pour recherche  
String _generateSearchResponse({
    required String query,
    required List<Propriete> properties,
    required Map<String, dynamic> criteria,
    required String userType,
  }) {
    if (properties.isEmpty) {
      final suggestions = _generateSearchSuggestions(criteria, userType);
      return '''🔍 **Aucun logement trouvé pour "${query}"**

💡 **Suggestions personnalisées :**
${suggestions.map((s) => '• $s').join('\n')}

🎯 **Optimisez votre recherche :**
• Élargissez la zone géographique
• Ajustez votre budget si nécessaire
• Considérez d'autres types de logement

💜 **Ornella**''';
    }

    final plural = properties.length > 1 ? 's' : '';
    final prixMoyen = properties.isNotEmpty
        ? (properties.map((p) => p.loyer).reduce((a, b) => a + b) / properties.length).round()
        : 0;
    final prixMin = properties.isNotEmpty ? properties.map((p) => p.loyer).reduce((a, b) => a < b ? a : b) : 0;
    final prixMax = properties.isNotEmpty ? properties.map((p) => p.loyer).reduce((a, b) => a > b ? a : b) : 0;

    final criteriaSummary = <String>[];
    if (criteria['type'] != null) criteriaSummary.add('🏗️ Type: ${criteria['type']}');
    if (criteria['ville'] != null) criteriaSummary.add('📍 Ville: ${criteria['ville']}');
    if (criteria['quartier'] != null) criteriaSummary.add('🏘️ Quartier: ${criteria['quartier']}');
    if (criteria['chambres'] != null) criteriaSummary.add('🛏️ Chambres: ${criteria['chambres']}');
    if (criteria['meuble'] != null) criteriaSummary.add('🪑 Meublé: ${criteria['meuble'] ? 'Oui' : 'Non'}');
    if (criteria['prixMax'] != null) criteriaSummary.add('💰 Budget max: ${_formatPrice(criteria['prixMax'])}');

    return '''🎯 **${properties.length} logement$plural trouvé$plural !**

📊 **Votre recherche :**
${criteriaSummary.join('\n')}

💰 **Analyse des prix :**
• Prix moyen: ${_formatPrice(prixMoyen)}
• Fourchette: ${_formatPrice(prixMin)} - ${_formatPrice(prixMax)}

🏠 **Meilleures offres :**
${properties.take(3).map((p) => '• **${p.titre}** - ${_formatPrice(p.loyer)}\n  📍 ${p.adresse}').join('\n\n')}

${properties.length > 3 ? '\n📱 ... et ${properties.length - 3} autres logements disponibles\n' : ''}💡 Appuyez pour voir tous les détails !

💜 **Ornella**''';
  }
  
  /// Générer suggestions de recherche personnalisées
  List<String> _generateSearchSuggestions(Map<String, dynamic> criteria, String userType) {
    final suggestions = <String>[];
    
    // Suggestions basées sur les critères actuels
    if (criteria['ville'] != null) {
      final ville = criteria['ville'];
      if (ville == 'Yaoundé') {
        suggestions.addAll(['Essayez aussi "Douala"', 'Quartiers populaires: Bastos, Essos, Melen']);
      } else if (ville == 'Douala') {
        suggestions.addAll(['Essayez aussi "Yaoundé"', 'Quartiers recommandés: Akwa, Bonanjo, Makepe']);
      }
    } else {
      suggestions.add('Précisez une ville: Yaoundé, Douala, Bafoussam');
    }
    
    if (criteria['type'] == null) {
      suggestions.add('Spécifiez le type: studio, appartement, maison');
    }
    
    if (criteria['prixMax'] == null) {
      suggestions.add('Indiquez votre budget maximum en FCFA');
    }
    
    // Suggestions par rôle
    if (userType == 'locataire') {
      suggestions.addAll([
        'Studios à partir de 80K FCFA',
        'Appartements 2 chambres 200-400K FCFA',
      ]);
    } else {
      suggestions.addAll([
        'Propriétés d\'investissement rentables',
        'Analyse du marché par quartier',
      ]);
    }
    
    return suggestions.take(4).toList();
  }

  /// Formater les prix en FCFA
  String _formatPrice(num price) {
    final priceValue = price.toDouble();
    if (priceValue >= 1000000) {
      return '${(priceValue / 1000000).toStringAsFixed(1)}M FCFA';
    } else if (priceValue >= 1000) {
      return '${(priceValue / 1000).round()}K FCFA';
    } else {
      return '${priceValue.round()} FCFA';
    }
  }
}

/// Modèle de réponse IA enrichie
class AIResponse {
  final String content;
  final String category;
  final double confidence;
  final Map<String, dynamic> metadata;
  final List<String> suggestedActions;
  final bool hasPropertyResults;
  final List<Propriete>? properties;
  final String reasoning;
  final bool fromCache;

  AIResponse({
    required this.content,
    required this.category,
    required this.confidence,
    this.metadata = const {},
    this.suggestedActions = const [],
    this.hasPropertyResults = false,
    this.properties,
    required this.reasoning,
    this.fromCache = false,
  });

  factory AIResponse.fromMap(Map<String, dynamic> map) {
    return AIResponse(
      content: map['response'] ?? map['content'] ?? '',
      category: map['category'] ?? 'general',
      confidence: (map['confidence'] ?? 0.5).toDouble(),
      metadata: Map<String, dynamic>.from(map['metadata'] ?? {}),
      suggestedActions: List<String>.from(map['suggestedActions'] ?? []),
      hasPropertyResults: map['hasPropertyResults'] ?? false,
      properties:
          map['properties'] != null
              ? (map['properties'] as List)
                  .map(
                    (p) => Propriete.fromMap(
                      p as Map<String, dynamic>,
                      id:
                          p['id'] ??
                          DateTime.now().millisecondsSinceEpoch.toString(),
                    ),
                  )
                  .toList()
              : null,
      reasoning: map['reasoning'] ?? 'Traitement automatique',
      fromCache: map['fromCache'] ?? false,
    );
  }
}

/// Résultat de recherche de propriétés avec métadonnées IA
class PropertySearchResult {
  final List<Propriete> properties;
  final int totalFound;
  final String aiResponse;
  final Map<String, dynamic> searchCriteria;
  final Duration responseTime;
  final bool fromCache;

  PropertySearchResult({
    required this.properties,
    required this.totalFound,
    required this.aiResponse,
    required this.searchCriteria,
    required this.responseTime,
    this.fromCache = false,
  });

  /// Getter pour vérifier si des propriétés ont été trouvées
  bool get hasPropertyResults => properties.isNotEmpty;

  /// Getter pour le contenu de la réponse (compatibilité avec AIResponse)
  String get content => aiResponse;

  /// Getter pour la catégorie (par défaut pour recherche immobilière)
  String get category => 'property_search';
}

/// Prédiction de prix avec analyse de marché
class PricePrediction {
  final String prediction;
  final MarketData marketData;
  final String confidence; // 'high', 'medium', 'low'

  PricePrediction({
    required this.prediction,
    required this.marketData,
    required this.confidence,
  });

  factory PricePrediction.fromMap(Map<String, dynamic> map) {
    return PricePrediction(
      prediction: map['prediction'] ?? '',
      marketData: MarketData.fromMap(map['marketData'] ?? {}),
      confidence: map['confidence'] ?? 'low',
    );
  }
}

/// Données de marché enrichies
class MarketData {
  final int avgPrice;
  final int minPrice;
  final int maxPrice;
  final int medianPrice;
  final int sampleSize;
  final String quartier;

  MarketData({
    required this.avgPrice,
    required this.minPrice,
    required this.maxPrice,
    required this.medianPrice,
    required this.sampleSize,
    required this.quartier,
  });

  factory MarketData.fromMap(Map<String, dynamic> map) {
    return MarketData(
      avgPrice: map['avgPrice'] ?? 0,
      minPrice: map['minPrice'] ?? 0,
      maxPrice: map['maxPrice'] ?? 0,
      medianPrice: map['medianPrice'] ?? 0,
      sampleSize: map['sampleSize'] ?? 0,
      quartier: map['quartier'] ?? '',
    );
  }

  String get formattedAvgPrice =>
      '${avgPrice.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (match) => '${match[1]} ')} FCFA';
}
