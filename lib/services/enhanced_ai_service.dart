// lib/services/enhanced_ai_service.dart

import 'package:e_bail_intelligent/utils/app_logger.dart';

/// Résultat de classification d'une requête
class QueryClassification {
  final String category;
  final double confidence;
  final String reasoning;
  final List<String> keywords;

  QueryClassification({
    required this.category,
    required this.confidence,
    required this.reasoning,
    required this.keywords,
  });
}

/// Service IA amélioré pour la classification et le traitement des requêtes
class EnhancedAIService {
  static final EnhancedAIService _instance = EnhancedAIService._internal();
  factory EnhancedAIService() => _instance;
  EnhancedAIService._internal();

  /// Classifier une requête utilisateur selon son contenu et le rôle
  Future<QueryClassification> classifyQuery(
    String message,
    String userRole,
  ) async {
    try {
      final lowerMessage = message.toLowerCase().trim();

      // Classification basée sur les mots-clés et le contexte
      if (_isPropertySearchQuery(lowerMessage)) {
        return QueryClassification(
          category: 'PropertySearch',
          confidence: _getPropertySearchConfidence(lowerMessage),
          reasoning: 'Détection de mots-clés de recherche immobilière',
          keywords: _getPropertySearchKeywords(lowerMessage),
        );
      }

      if (_isLocationQuery(lowerMessage)) {
        return QueryClassification(
          category: 'LocationInfo',
          confidence: 0.8,
          reasoning: 'Question sur localisation ou quartier',
          keywords: _getLocationQueryKeywords(lowerMessage),
        );
      }

      if (_isMarketAnalysisQuery(lowerMessage)) {
        return QueryClassification(
          category: 'MarketAnalysis',
          confidence: 0.7,
          reasoning: 'Analyse de marché immobilier demandée',
          keywords: _getMarketAnalysisQueryKeywords(lowerMessage),
        );
      }

      if (_isContextualServicesQuery(lowerMessage)) {
        return QueryClassification(
          category: 'ContextualServices',
          confidence: 0.8,
          reasoning: 'Services contextuels identifiés',
          keywords: _getContextualServicesQueryKeywords(lowerMessage),
        );
      }

      // Classification par défaut pour conseils généraux
      return QueryClassification(
        category: 'GeneralAdvice',
        confidence: 0.6,
        reasoning: 'Requête générale ou non catégorisée',
        keywords: [],
      );
    } catch (e) {
      AppLogger.error('Error in query classification: $e', 'EnhancedAIService');

      // Fallback en cas d'erreur
      return QueryClassification(
        category: 'GeneralAdvice',
        confidence: 0.5,
        reasoning: 'Classification par défaut après erreur',
        keywords: [],
      );
    }
  }

  /// Détection de requête de recherche immobilière
  bool _isPropertySearchQuery(String message) {
    const propertyKeywords = [
      'logement',
      'appartement',
      'maison',
      'studio',
      'villa',
      'recherche',
      'trouver',
      'cherche',
      'veux',
      'souhaite',
      'louer',
      'location',
      'prix',
      'loyer',
      'budget',
      'fcfa',
      'chambre',
      'pièce',
      'meublé',
      'disponible',
    ];

    return propertyKeywords.any((keyword) => message.contains(keyword));
  }

  /// Détection de requête sur localisation
  bool _isLocationQuery(String message) {
    const locationKeywords = [
      'yaoundé',
      'douala',
      'bastos',
      'essos',
      'melen',
      'ngousso',
      'quartier',
      'zone',
      'secteur',
      'où',
      'comment aller',
      'transport',
    ];

    return locationKeywords.any((keyword) => message.contains(keyword));
  }

  /// Détection d'analyse de marché
  bool _isMarketAnalysisQuery(String message) {
    const marketKeywords = [
      'marché',
      'tendance',
      'évolution',
      'prix moyen',
      'investissement',
      'rentabilité',
      'analyse',
      'comparaison',
      'statistique',
    ];

    return marketKeywords.any((keyword) => message.contains(keyword));
  }

  /// Détection de services contextuels
  bool _isContextualServicesQuery(String message) {
    const serviceKeywords = [
      'service',
      'aide',
      'assistance',
      'support',
      'conseil',
      'recommandation',
      'suggestion',
      'guide',
    ];

    return serviceKeywords.any((keyword) => message.contains(keyword));
  }

  /// Calculer la confiance pour recherche immobilière
  double _getPropertySearchConfidence(String message) {
    int score = 0;

    // Plus de détails = plus de confiance
    if (message.contains('fcfa')) score += 2;
    if (message.contains('chambre')) score += 2;
    if (message.contains('quartier') ||
        message.contains('yaoundé') ||
        message.contains('douala'))
      score += 2;
    if (message.contains('meublé')) score += 1;
    if (message.length > 20) score += 1;

    return (score * 0.1 + 0.5).clamp(0.5, 0.95);
  }

  List<String> _getPropertySearchKeywords(String message) {
    const propertyKeywords = [
      'logement',
      'appartement',
      'maison',
      'studio',
      'villa',
      'recherche',
      'trouver',
      'cherche',
      'veux',
      'souhaite',
      'louer',
      'location',
      'prix',
      'loyer',
      'budget',
      'fcfa',
      'chambre',
      'pièce',
      'meublé',
      'disponible',
    ];

    return propertyKeywords
        .where((keyword) => message.contains(keyword))
        .toList();
  }

  List<String> _getLocationQueryKeywords(String message) {
    const locationKeywords = [
      'yaoundé',
      'douala',
      'bastos',
      'essos',
      'melen',
      'ngousso',
      'quartier',
      'zone',
      'secteur',
      'où',
      'comment aller',
      'transport',
    ];

    return locationKeywords
        .where((keyword) => message.contains(keyword))
        .toList();
  }

  List<String> _getMarketAnalysisQueryKeywords(String message) {
    const marketKeywords = [
      'marché',
      'tendance',
      'évolution',
      'prix moyen',
      'investissement',
      'rentabilité',
      'analyse',
      'comparaison',
      'statistique',
    ];

    return marketKeywords
        .where((keyword) => message.contains(keyword))
        .toList();
  }

  List<String> _getContextualServicesQueryKeywords(String message) {
    const serviceKeywords = [
      'service',
      'aide',
      'assistance',
      'support',
      'conseil',
      'recommandation',
      'suggestion',
      'guide',
    ];

    return serviceKeywords
        .where((keyword) => message.contains(keyword))
        .toList();
  }

  /// Générer une réponse intelligente basée sur la classification
  Future<String> generateSmartResponse(
    String message,
    String userRole,
    QueryClassification classification,
    String userId,
  ) async {
    try {
      switch (classification.category) {
        case 'PropertySearch':
          return await _generatePropertySearchResponse(
            message,
            userRole,
            userId,
          );

        case 'LocationInfo':
          return _generateLocationInfoResponse(message, userRole);

        case 'MarketAnalysis':
          return await _generateMarketAnalysisResponse(
            message,
            userRole,
            userId,
          );

        case 'ContextualServices':
          return _generateContextualServicesResponse(message, userRole);

        case 'GeneralAdvice':
        default:
          return _generateGeneralAdviceResponse(message, userRole);
      }
    } catch (e) {
      AppLogger.error(
        'Error generating smart response: $e',
        'EnhancedAIService',
      );
      return _getFallbackResponse(userRole);
    }
  }

  /// Réponse pour recherche de propriétés
  Future<String> _generatePropertySearchResponse(
    String message,
    String userRole,
    String userId,
  ) async {
    return """🏠 **Recherche de logement détectée !**

J'analyse votre demande : "$message"

💡 **Prochaines étapes :**
• Analyse des critères de votre recherche
• Recherche dans notre base de données
• Présentation des meilleures options

Voulez-vous préciser davantage vos critères ?

— **Horné**, votre assistante immobilière 🏡""";
  }

  /// Réponse pour informations de localisation
  String _generateLocationInfoResponse(String message, String userRole) {
    return """📍 **Information géographique**

Concernant votre question sur la localisation...

🗺️ **Quartiers populaires à Yaoundé :**
• **Bastos** - Résidentiel haut standing
• **Essos** - Quartier dynamique, bien desservi
• **Melen** - Accessible, transport facile
• **Ngousso** - Proche centre-ville

Quel quartier vous intéresse le plus ?

— **Horné**, votre guide local 🗺️""";
  }

  /// Réponse pour analyse de marché
  Future<String> _generateMarketAnalysisResponse(
    String message,
    String userRole,
    String userId,
  ) async {
    return """📊 **Analyse du marché immobilier**

Voici un aperçu des tendances actuelles :

💰 **Prix moyens à Yaoundé :**
• Studio : 50,000 - 100,000 FCFA/mois
• 1 chambre : 80,000 - 150,000 FCFA/mois  
• 2 chambres : 120,000 - 250,000 FCFA/mois
• 3+ chambres : 200,000+ FCFA/mois

📈 **Tendances** : Demande croissante en périphérie

Voulez-vous une analyse plus détaillée ?

— **Horné**, analyste immobilière 📊""";
  }

  /// Réponse pour services contextuels
  String _generateContextualServicesResponse(String message, String userRole) {
    return """🛠️ **Services et assistance**

Je suis là pour vous accompagner dans :

✅ **Recherche de logements**
✅ **Conseils d'investissement** 
✅ **Informations sur les quartiers**
✅ **Analyses de marché**
✅ **Support personnalisé**

Comment puis-je vous aider aujourd'hui ?

— **Horné**, à votre service 🌟""";
  }

  /// Réponse générale
  String _generateGeneralAdviceResponse(String message, String userRole) {
    if (userRole == 'bailleur') {
      return """💼 **Conseil pour bailleur**

En tant qu'investisseur immobilier, voici mes recommandations :

📈 **Optimisation de rentabilité**
🏠 **Gestion de portefeuille**
📊 **Analyse de marché**
💡 **Opportunités d'investissement**

Quelle stratégie souhaitez-vous développer ?

— **Horné**, conseillère en investissement 💼""";
    } else {
      return """🏠 **Conseil personnalisé**

Je suis votre assistante immobilière dédiée !

🔍 **Recherche de logement**
💰 **Négociation de prix**
📋 **Guide locataire**
🗺️ **Conseils de quartier**

Par quoi souhaitez-vous commencer ?

— **Horné**, votre assistante IA 💜""";
    }
  }

  /// Réponse de fallback en cas d'erreur
  String _getFallbackResponse(String userRole) {
    return """❓ **Désolée pour cette interruption**

Je rencontre un petit problème technique, mais je reste à votre disposition !

Pouvez-vous reformuler votre question ? Je ferai de mon mieux pour vous aider.

— **Horné** 🤖""";
  }
}
