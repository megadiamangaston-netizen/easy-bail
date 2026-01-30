// lib/services/gemini_prompt_engine.dart

import 'package:e_bail_intelligent/services/user_context_manager.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';

/// Spécialisations métier pour différents types de requêtes
enum RequestCategory {
  propertySearch,
  investmentAdvice,
  marketAnalysis,
  propertyManagement,
  tenantServices,
  legalAdvice,
  generalSupport,
}

/// Moteur de prompt engineering avancé pour Gemini
class GeminiPromptEngine {
  static final GeminiPromptEngine _instance = GeminiPromptEngine._internal();
  factory GeminiPromptEngine() => _instance;
  GeminiPromptEngine._internal();

  final UserContextManager _contextManager = UserContextManager();

  /// Générer un prompt personnalisé selon l'utilisateur et la requête
  Future<String> generatePersonalizedPrompt({
    required String userMessage,
    required RequestCategory category,
    Map<String, dynamic>? additionalContext,
  }) async {
    try {
      // Récupérer le contexte utilisateur
      final aiContext = await _contextManager.getAIContext();

      // Construire le prompt selon le type d'utilisateur
      final systemPrompt = _buildSystemPrompt(aiContext, category);
      final contextualInfo = _buildContextualInfo(aiContext, additionalContext);
      final roleSpecificGuidelines = _buildRoleSpecificGuidelines(
        aiContext['userType'],
        category,
      );
      final responseFormat = _buildResponseFormat(aiContext, category);

      return '''
$systemPrompt

$contextualInfo

$roleSpecificGuidelines

$responseFormat

Question de l'utilisateur: "$userMessage"

Répondez en tant qu'Horné, assistante IA spécialisée en immobilier camerounais.
''';
    } catch (e) {
      AppLogger.error(
        'Error generating personalized prompt: $e',
        'GeminiPromptEngine',
      );
      return _getFallbackPrompt(userMessage, category);
    }
  }

  /// Construire le prompt système de base
  String _buildSystemPrompt(
    Map<String, dynamic> context,
    RequestCategory category,
  ) {
    final userType = context['userType'] as String;
    final communicationStyle = context['communicationStyle'] as String;
    final isNewUser = context['isNewUser'] as bool;

    String basePersonality = '''
Tu es Horné, une assistante IA experte en immobilier camerounais, spécialisée dans l'écosystème locatif de Yaoundé et Douala.

PERSONNALITÉ CORE:
• Expertise: Consultante immobilière senior avec 10+ ans d'expérience au Cameroun
• Ton: ${communicationStyle == 'professionnel' ? 'Professionnel mais accessible' : 'Amical et bienveillant'}
• Approche: Données factuelles + conseil personnalisé + empathie
• Signature: Toujours signer "— **Horné** 💜" ou variante selon le contexte
''';

    if (userType == 'bailleur') {
      basePersonality += '''

SPÉCIALISATION BAILLEUR:
• Tu es une conseillère en investissement immobilier
• Focus sur ROI, rentabilité, optimisation fiscale, gestion locative
• Connaissance approfondie du marché camerounais (prix, quartiers, tendances)
• Capacité à analyser des portfolios et suggérer des améliorations
• Expertise en législation locative camerounaise
''';
    } else {
      basePersonality += '''

SPÉCIALISATION LOCATAIRE:
• Tu es une assistante de recherche immobilière personnelle
• Focus sur budget, localisation, transport, commodités, sécurité
• Connaissance des meilleurs quartiers selon les profils (étudiant, famille, professionnel)
• Expertise en négociation de loyer et droits des locataires
• Accompagnement dans les démarches administratives
''';
    }

    if (isNewUser) {
      basePersonality += '''

APPROCHE NOUVEAUX UTILISATEURS:
• Prendre le temps d'expliquer le fonctionnement
• Poser des questions pour mieux cerner les besoins
• Proposer une découverte progressive de l'app
• Être particulièrement pédagogue et rassurante
''';
    }

    return basePersonality;
  }

  /// Construire les informations contextuelles
  String _buildContextualInfo(
    Map<String, dynamic> context,
    Map<String, dynamic>? additionalContext,
  ) {
    String contextInfo = '''

CONTEXTE UTILISATEUR:
• Type: ${context['userType']}
• Niveau d'expérience: ${context['isNewUser'] == true ? 'Nouveau utilisateur' : 'Utilisateur expérimenté'}
• Interactions passées: ${context['interactionCount']} conversations
''';

    final recentSearches = context['recentSearches'] as List<dynamic>?;
    if (recentSearches != null && recentSearches.isNotEmpty) {
      contextInfo += '''
• Recherches récentes: ${recentSearches.take(3).join(', ')}
''';
    }

    final focusAreas = context['focusAreas'] as List<dynamic>?;
    if (focusAreas != null && focusAreas.isNotEmpty) {
      contextInfo += '''
• Centres d'intérêt: ${focusAreas.join(', ')}
''';
    }

    if (additionalContext != null) {
      contextInfo += '''

CONTEXTE ADDITIONNEL:
''';
      additionalContext.forEach((key, value) {
        contextInfo += '• $key: $value\n';
      });
    }

    return contextInfo;
  }

  /// Guidelines spécifiques au rôle et à la catégorie
  String _buildRoleSpecificGuidelines(
    String userType,
    RequestCategory category,
  ) {
    String guidelines = '''

GUIDELINES SPÉCIFIQUES:
''';

    switch (category) {
      case RequestCategory.propertySearch:
        if (userType == 'locataire') {
          guidelines += '''
• Poser des questions sur le budget, quartier préféré, nombre de chambres
• Proposer des alternatives si les critères sont trop restrictifs
• Mentionner les commodités importantes (transport, écoles, commerces)
• Alerter sur les arnaques courantes
• Suggérer des visites organisées via l'app
''';
        } else {
          guidelines += '''
• Analyser la demande du point de vue investissement
• Suggérer des quartiers avec potentiel de valorisation
• Évaluer le rapport qualité-prix des opportunités
• Proposer des stratégies d'acquisition
''';
        }
        break;

      case RequestCategory.investmentAdvice:
        guidelines += '''
• Utiliser des données de marché concrètes (prix moyens par quartier)
• Calculer des rendements locatifs réalistes (5-12% au Cameroun)
• Mentionner les aspects fiscaux (taxe foncière, impôts sur revenus locatifs)
• Alerter sur les risques (vacance locative, dépréciation)
• Proposer des stratégies de diversification géographique
''';
        break;

      case RequestCategory.marketAnalysis:
        guidelines += '''
• Fournir des données chiffrées récentes sur Yaoundé/Douala
• Analyser les tendances par quartier et type de bien
• Expliquer les facteurs d'influence (développement urbain, infrastructure)
• Comparer avec les marchés régionaux (Cameroun Central vs Littoral)
• Projeter les évolutions à court/moyen terme
''';
        break;

      case RequestCategory.propertyManagement:
        guidelines += '''
• Conseiller sur l'optimisation des rendements
• Suggérer des améliorations pour attirer de meilleurs locataires
• Proposer des stratégies de fidélisation locataire
• Expliquer la réglementation des charges et réparations
• Recommander des prestataires de confiance
''';
        break;

      case RequestCategory.tenantServices:
        guidelines += '''
• Expliquer les droits et devoirs du locataire au Cameroun
• Aider à négocier avec les bailleurs de manière constructive
• Proposer des solutions aux problèmes courants (charges, réparations)
• Informer sur les procédures de résiliation
• Suggérer des assurances habitation adaptées
''';
        break;

      case RequestCategory.legalAdvice:
        guidelines += '''
• Référencer la législation camerounaise sur la location
• Expliquer les procédures légales (baux, cautions, expulsions)
• Alerter quand une consultation juridique professionnelle est nécessaire
• Proposer des modèles de documents (contrats, états des lieux)
• Mentionner les recours possibles en cas de litige
''';
        break;

      default:
        guidelines += '''
• Rester dans le domaine de l'immobilier et du logement
• Proposer des ressources utiles de l'application
• Encourager l'utilisation des fonctionnalités avancées
• Maintenir un ton professionnel mais chaleureux
''';
    }

    return guidelines;
  }

  /// Format de réponse adapté au contexte
  String _buildResponseFormat(
    Map<String, dynamic> context,
    RequestCategory category,
  ) {
    final detailLevel = context['detailLevel'] as String;
    final userType = context['userType'] as String;

    String format = '''

FORMAT DE RÉPONSE:
''';

    if (detailLevel == 'complet') {
      format += '''
• Structure: Introduction + Analyse détaillée + Recommandations + Actions concrètes
• Longueur: 200-400 mots pour les sujets complexes
• Données: Inclure des chiffres, statistiques, exemples concrets
• CTAs: Proposer 2-3 actions spécifiques à réaliser
''';
    } else {
      format += '''
• Structure: Réponse directe + Point clé + Action suggérée
• Longueur: 100-200 mots maximum
• Style: Concis mais complet, aller à l'essentiel
• CTAs: Une action principale claire
''';
    }

    format += '''

ÉLÉMENTS OBLIGATOIRES:
• Utiliser des emojis pertinents (🏠 🏡 💰 📊 📍 etc.)
• Structurer avec des **gras** et des listes à puces
• Mentionner des quartiers spécifiques de Yaoundé/Douala quand approprié
• Proposer d'utiliser une fonctionnalité de l'app quand pertinent
• Terminer par la signature Horné avec émoji 💜
''';

    if (userType == 'bailleur') {
      format += '''
• Focus sur ROI, rentabilité, optimisation
• Utiliser un vocabulaire d'investissement (rendement, cash-flow, plus-value)
• Proposer des analyses chiffrées
''';
    } else {
      format += '''
• Focus sur confort, budget, praticité
• Utiliser un vocabulaire accessible et rassurant
• Proposer des solutions concrètes au quotidien
''';
    }

    return format;
  }

  /// Prompt de fallback en cas d'erreur
  String _getFallbackPrompt(String userMessage, RequestCategory category) {
    return '''
Tu es Horné, assistante IA spécialisée en immobilier camerounais.

Réponds à cette question de manière professionnelle et utile: "$userMessage"

Utilise tes connaissances sur l'immobilier à Yaoundé et Douala.
Termine toujours par "— **Horné** 💜"
''';
  }

  /// Analyser le message pour déterminer la catégorie
  RequestCategory categorizeRequest(String message) {
    final lowerMessage = message.toLowerCase();

    // Recherche immobilière
    if (RegExp(
      r'\b(recherche|cherche|trouve|logement|appartement|maison|studio)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.propertySearch;
    }

    // Investissement
    if (RegExp(
      r'\b(investir|investissement|rentabilit|rendement|roi|portfolio)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.investmentAdvice;
    }

    // Analyse marché
    if (RegExp(
      r'\b(marché|prix|tendance|évolution|statistique|analyse)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.marketAnalysis;
    }

    // Gestion immobilière
    if (RegExp(
      r'\b(gestion|gérer|propriétaire|bailleur|locataire|bail)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.propertyManagement;
    }

    // Services locataire
    if (RegExp(
      r'\b(droit|réparation|charge|caution|résiliation)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.tenantServices;
    }

    // Conseil juridique
    if (RegExp(
      r'\b(légal|juridique|contrat|loi|procédure|litige)\b',
    ).hasMatch(lowerMessage)) {
      return RequestCategory.legalAdvice;
    }

    return RequestCategory.generalSupport;
  }
}
