import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AIConfigService {
  static final AIConfigService _instance = AIConfigService._internal();
  factory AIConfigService() => _instance;
  AIConfigService._internal();

  static const String _huggingFaceTokenKey = 'huggingface_token';
  static const String _openaiTokenKey = 'openai_token';
  static const String _aiProviderKey = 'ai_provider';

  // Fournisseurs IA disponibles
  static const String providerHuggingFace = 'huggingface';
  static const String providerOpenAI = 'openai';
  static const String providerOllama = 'ollama';

  // Configuration par défaut
  static const String _defaultProvider = providerHuggingFace;

  // Récupérer le token Hugging Face (token unique pour tous les utilisateurs)
  Future<String?> getHuggingFaceToken() async {
    try {
      // Priorité 1 : Token de production (variable d'environnement ou constante)
      const String productionToken = 'hf_your_production_token_here'; // Remplacez par votre vrai token
      if (productionToken.isNotEmpty && productionToken != 'hf_your_production_token_here') {
        return productionToken;
      }

      // Priorité 2 : Essayer de récupérer depuis les préférences locales
      final prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString(_huggingFaceTokenKey);
      
      if (token != null && token.isNotEmpty && token != 'hf_your_token_here') {
        return token;
      }

      // Priorité 3 : Essayer de récupérer depuis Firestore (configuration globale)
      try {
        final doc = await FirebaseFirestore.instance
            .collection('config')
            .doc('ai_tokens')
            .get();
        
        if (doc.exists && doc.data()?['huggingface_token'] != null) {
          token = doc.data()!['huggingface_token'];
          // Sauvegarder localement pour éviter les appels répétés
          if (token != null && token.isNotEmpty) {
            await prefs.setString(_huggingFaceTokenKey, token);
            return token;
          }
        }
      } catch (e) {
        print('Impossible de récupérer depuis Firestore: $e');
      }

      return null;
    } catch (e) {
      print('Erreur lors de la récupération du token Hugging Face: $e');
      return null;
    }
  }

  // Définir le token Hugging Face
  Future<void> setHuggingFaceToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_huggingFaceTokenKey, token);
      
      // Sauvegarder aussi dans Firestore si l'utilisateur est connecté
      try {
        await FirebaseFirestore.instance
            .collection('config')
            .doc('ai_tokens')
            .set({
          'huggingface_token': token,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        print('Impossible de sauvegarder dans Firestore: $e');
      }
    } catch (e) {
      print('Erreur lors de la sauvegarde du token: $e');
    }
  }

  // Récupérer le fournisseur IA actuel
  Future<String> getCurrentAIProvider() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_aiProviderKey) ?? _defaultProvider;
    } catch (e) {
      return _defaultProvider;
    }
  }

  // Définir le fournisseur IA
  Future<void> setAIProvider(String provider) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_aiProviderKey, provider);
    } catch (e) {
      print('Erreur lors de la sauvegarde du fournisseur IA: $e');
    }
  }

  // Vérifier si un token est valide
  Future<bool> isTokenValid(String provider) async {
    switch (provider) {
      case providerHuggingFace:
        final token = await getHuggingFaceToken();
        return token != null && token.isNotEmpty && token != 'hf_your_token_here';
      case providerOpenAI:
        // TODO: Implémenter la validation OpenAI
        return false;
      case providerOllama:
        // Ollama fonctionne en local sans token
        return true;
      default:
        return false;
    }
  }

  // Obtenir la configuration recommandée selon l'environnement
  Future<Map<String, dynamic>> getRecommendedConfig() async {
    final isLocal = await _isOllamaAvailable();
    
    if (isLocal) {
      return {
        'provider': providerOllama,
        'description': 'Modèle local (Ollama) - Rapide et privé',
        'requires_token': false,
      };
    } else {
      final hasHFToken = await isTokenValid(providerHuggingFace);
      
      if (hasHFToken) {
        return {
          'provider': providerHuggingFace,
          'description': 'Modèle cloud (Hugging Face) - Gratuit et fiable',
          'requires_token': true,
        };
      } else {
        return {
          'provider': providerHuggingFace,
          'description': 'Modèle cloud (Hugging Face) - Nécessite un token',
          'requires_token': true,
          'setup_required': true,
        };
      }
    }
  }

  // Vérifier si Ollama est disponible localement
  Future<bool> _isOllamaAvailable() async {
    try {
      // TODO: Implémenter une vérification de disponibilité d'Ollama
      // Pour l'instant, on retourne false
      return false;
    } catch (e) {
      return false;
    }
  }

  // Nettoyer les tokens stockés
  Future<void> clearTokens() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_huggingFaceTokenKey);
      await prefs.remove(_openaiTokenKey);
      await prefs.remove(_aiProviderKey);
    } catch (e) {
      print('Erreur lors du nettoyage des tokens: $e');
    }
  }
}
