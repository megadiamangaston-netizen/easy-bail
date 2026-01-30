const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { setGlobalOptions } = require('firebase-functions/v2');
const admin = require('firebase-admin');

// Configuration globale pour v2
setGlobalOptions({ maxInstances: 10 });

// Initialise l'application Firebase Admin SDK seulement s'il n'est pas déjà initialisé.
if (!admin.apps.length) {
  admin.initializeApp();
}

// Importer le service de notification après l'initialisation de Firebase
const NotificationService = require('./notification_service');
const notificationService = new NotificationService();

// NOUVELLES IMPORTATIONS POUR L'IA
const axios = require('axios');
const NodeCache = require('node-cache');

// Cache intelligent pour les réponses IA (TTL: 1 heure)
const aiCache = new NodeCache({ stdTTL: 3600, checkperiod: 600 });

// Configuration Gemini (utiliser variables d'environnement)
const GEMINI_API_KEY = process.env.GEMINI_API_KEY;
const GEMINI_API_URL = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

// Fonction pour envoyer une notification à un utilisateur
exports.sendNotificationToUser = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { userId, notification, notificationData } = request.data;

  try {
    const result = await notificationService.sendToUser(userId, notification, notificationData);
    return { success: true, messageId: result };
  } catch (error) {
    console.error('Erreur lors de l\'envoi de notification:', error);
    throw new HttpsError('internal', 'Erreur lors de l\'envoi de notification');
  }
});

// Fonction pour envoyer une notification à plusieurs utilisateurs
exports.sendNotificationToMultipleUsers = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { userIds, notification, notificationData } = request.data;

  try {
    const result = await notificationService.sendToMultipleUsers(userIds, notification, notificationData);
    return { 
      success: true, 
      successCount: result.successCount,
      failureCount: result.failureCount
    };
  } catch (error) {
    console.error('Erreur lors de l\'envoi de notifications multiples:', error);
    throw new HttpsError('internal', 'Erreur lors de l\'envoi de notifications');
  }
});

// Fonction pour envoyer une notification à tous les utilisateurs d'un rôle
exports.sendNotificationToRole = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { role, notification, notificationData } = request.data;

  try {
    const result = await notificationService.sendToRole(role, notification, notificationData);
    return { 
      success: true, 
      successCount: result.successCount,
      failureCount: result.failureCount
    };
  } catch (error) {
    console.error('Erreur lors de l\'envoi de notification par rôle:', error);
    throw new HttpsError('internal', 'Erreur lors de l\'envoi de notification');
  }
});

// Fonction pour marquer une notification comme lue
exports.markNotificationAsRead = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { notificationId } = request.data;
  const userId = request.auth.uid;

  try {
    await notificationService.markAsRead(userId, notificationId);
    return { success: true };
  } catch (error) {
    console.error('Erreur lors du marquage de la notification:', error);
    throw new HttpsError('internal', 'Erreur lors du marquage de la notification');
  }
});

// Fonction pour supprimer une notification
exports.deleteNotification = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { notificationId } = request.data;
  const userId = request.auth.uid;

  try {
    await notificationService.deleteNotification(userId, notificationId);
    return { success: true };
  } catch (error) {
    console.error('Erreur lors de la suppression de la notification:', error);
    throw new HttpsError('internal', 'Erreur lors de la suppression de la notification');
  }
});

// Fonction pour récupérer les notifications d'un utilisateur
exports.getUserNotifications = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { limit = 50 } = request.data;
  const userId = request.auth.uid;

  try {
    const notifications = await notificationService.getUserNotifications(userId, limit);
    return { success: true, notifications };
  } catch (error) {
    console.error('Erreur lors de la récupération des notifications:', error);
    throw new HttpsError('internal', 'Erreur lors de la récupération des notifications');
  }
});

// NOUVELLE FONCTION: Tri et indexation des propriétés par quartier
exports.sortPropertiesByNeighborhood = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { ville, quartier, limit = 20 } = request.data;

  try {
    const db = admin.firestore();
    let query = db.collection('biens_immobiliers')
      .where('statut', '==', 'disponible');

    // Filtrer par ville si spécifiée
    if (ville) {
      query = query.where('adresse', '>=', ville)
                   .where('adresse', '<=', ville + '\uf8ff');
    }

    // Récupérer les documents
    const snapshot = await query.limit(limit * 2).get(); // Récupère plus pour filtrer côté serveur
    
    let properties = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data()
    }));

    // Filtrage par quartier côté serveur si spécifié
    if (quartier) {
      properties = properties.filter(prop => 
        prop.adresse?.toLowerCase().includes(quartier.toLowerCase())
      );
    }

    // Tri par quartier puis par prix
    properties.sort((a, b) => {
      // D'abord par correspondance de quartier (si quartier spécifié)
      if (quartier) {
        const aMatch = a.adresse?.toLowerCase().includes(quartier.toLowerCase()) ? 1 : 0;
        const bMatch = b.adresse?.toLowerCase().includes(quartier.toLowerCase()) ? 1 : 0;
        if (aMatch !== bMatch) return bMatch - aMatch;
      }
      
      // Puis par prix croissant
      return (a.loyer || 0) - (b.loyer || 0);
    });

    // Limiter les résultats finaux
    properties = properties.slice(0, limit);

    return { 
      success: true, 
      properties: properties,
      total: properties.length,
      filters: { ville, quartier }
    };
  } catch (error) {
    console.error('Erreur lors du tri des propriétés:', error);
    throw new HttpsError('internal', 'Erreur lors du tri des propriétés');
  }
});

// NOUVELLE FONCTION: Indexation automatique des nouvelles propriétés
exports.indexNewProperty = onDocumentCreated('biens_immobiliers/{propertyId}', (event) => {
  try {
    const propertyData = event.data.data();
    const propertyId = event.params.propertyId;
    
    // Extraire le quartier de l'adresse
    const adresse = propertyData.adresse || '';
    const quartierExtrait = extractQuartierFromAdresse(adresse);
    
    // Mettre à jour avec le quartier extrait
    return event.data.ref.update({
      quartierExtrait: quartierExtrait,
      indexedAt: admin.firestore.FieldValue.serverTimestamp()
    }).then(() => {
      console.log(`Propriété ${propertyId} indexée avec quartier: ${quartierExtrait}`);
      return null;
    }).catch(error => {
      console.error('Erreur lors de l\'indexation:', error);
      return null;
    });
  } catch (error) {
    console.error('Erreur lors de l\'indexation:', error);
    return null;
  }
});

// Fonction helper pour extraire le quartier de l'adresse
function extractQuartierFromAdresse(adresse) {
  const quartiersCameroun = [
    'bastos', 'essos', 'melen', 'ngousso', 'etoug-ebe', 'emana',
    'nlongkak', 'ekounou', 'odza', 'nsam', 'mvog-mbi', 'tsinga',
    'akwa', 'bonanjo', 'bonapriso', 'bali', 'makepe', 'logpom',
    'bonaberi', 'new-bell', 'bepanda', 'ndogpassi', 'nylon',
    'plateau', 'cocody', 'yopougon', 'treichville', 'adjame'
  ];
  
  const adresseLower = adresse.toLowerCase();
  for (const quartier of quartiersCameroun) {
    if (adresseLower.includes(quartier)) {
      return quartier;
    }
  }
  return 'autre';
}

// =================== NOUVELLES FONCTIONS IA AVANCÉES ===================

// Fonction IA principale: Traitement intelligent des requêtes avec cache
exports.processIntelligentQuery = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { query, userType = 'locataire', userId } = request.data;
  const cacheKey = `ai_query_${Buffer.from(query).toString('base64')}_${userType}`;

  try {
    // Vérifier le cache d'abord
    const cachedResponse = aiCache.get(cacheKey);
    if (cachedResponse) {
      console.log('Cache hit for query:', query);
      return { ...cachedResponse, fromCache: true };
    }

    // Classification intelligente de la requête
    const category = await classifyQuery(query);
    
    // Traitement spécialisé selon la catégorie
    let result;
    switch (category) {
      case 'property_search':
        result = await processPropertySearch(query, userType, userId);
        break;
      case 'price_analysis':
        result = await processPriceAnalysis(query, userType);
        break;
      case 'neighborhood_info':
        result = await processNeighborhoodInfo(query, userType);
        break;
      case 'investment_advice':
        result = await processInvestmentAdvice(query, userType);
        break;
      default:
        result = await processGeneralQuery(query, userType);
    }

    // Mettre en cache la réponse
    aiCache.set(cacheKey, result);
    
    return { ...result, fromCache: false };
  } catch (error) {
    console.error('Erreur traitement requête IA:', error);
    return getFallbackResponse(query, userType);
  }
});

// Recherche de propriétés ultra-rapide avec IA
exports.smartPropertySearch = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { query, limit = 10, priceRange, location } = request.data;
  
  try {
    const db = admin.firestore();
    
    // Extraction intelligente des critères avec IA
    const searchCriteria = await extractSearchCriteria(query);
    
    // Construction de la requête Firestore optimisée
    let firestoreQuery = db.collection('biens_immobiliers')
      .where('statut', '==', 'disponible');

    // Appliquer les filtres extraits
    if (searchCriteria.priceMin) {
      firestoreQuery = firestoreQuery.where('loyer', '>=', searchCriteria.priceMin);
    }
    if (searchCriteria.priceMax) {
      firestoreQuery = firestoreQuery.where('loyer', '<=', searchCriteria.priceMax);
    }
    if (searchCriteria.rooms) {
      firestoreQuery = firestoreQuery.where('nombreChambres', '==', searchCriteria.rooms);
    }

    const snapshot = await firestoreQuery.limit(limit * 2).get();
    
    let properties = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data(),
      relevanceScore: 0
    }));

    // Scoring IA pour la pertinence
    properties = await scorePropertyRelevance(properties, searchCriteria, query);
    
    // Tri par score de pertinence
    properties.sort((a, b) => b.relevanceScore - a.relevanceScore);
    
    const topProperties = properties.slice(0, limit);
    
    // Génération de réponse IA contextuelle
    const aiResponse = await generatePropertySearchResponse(
      query, 
      topProperties, 
      searchCriteria
    );

    return {
      success: true,
      properties: topProperties,
      totalFound: properties.length,
      aiResponse: aiResponse,
      searchCriteria: searchCriteria,
      responseTime: Date.now()
    };
    
  } catch (error) {
    console.error('Erreur recherche intelligente:', error);
    throw new HttpsError('internal', 'Erreur lors de la recherche');
  }
});

// Cache intelligent des réponses fréquentes
exports.getCachedAIResponse = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { queryHash } = request.data;
  
  const cached = aiCache.get(queryHash);
  return { 
    success: !!cached, 
    data: cached || null,
    cacheStats: aiCache.getStats()
  };
});

// Analyse prédictive des prix en temps réel
exports.predictPropertyPrices = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Utilisateur non authentifié');
  }

  const { quartier, typeLogement, nombreChambres } = request.data;
  
  try {
    const db = admin.firestore();
    
    // Récupération des données de marché
    const marketData = await db.collection('biens_immobiliers')
      .where('quartierExtrait', '==', quartier.toLowerCase())
      .where('statut', '==', 'disponible')
      .get();

    const prices = marketData.docs
      .map(doc => doc.data().loyer)
      .filter(price => price && price > 0);

    if (prices.length === 0) {
      throw new Error('Données insuffisantes pour cette zone');
    }

    // Calculs statistiques
    const avgPrice = prices.reduce((sum, price) => sum + price, 0) / prices.length;
    const minPrice = Math.min(...prices);
    const maxPrice = Math.max(...prices);
    const medianPrice = prices.sort((a, b) => a - b)[Math.floor(prices.length / 2)];

    // Prédiction IA avec Gemini
    const prediction = await callGeminiForPricePrediction({
      quartier,
      typeLogement,
      nombreChambres,
      marketStats: { avgPrice, minPrice, maxPrice, medianPrice, sampleSize: prices.length }
    });

    return {
      success: true,
      prediction: prediction,
      marketData: {
        avgPrice: Math.round(avgPrice),
        minPrice,
        maxPrice,
        medianPrice: Math.round(medianPrice),
        sampleSize: prices.length,
        quartier
      },
      confidence: prices.length >= 5 ? 'high' : prices.length >= 2 ? 'medium' : 'low'
    };
    
  } catch (error) {
    console.error('Erreur prédiction prix:', error);
    throw new HttpsError('internal', 'Erreur lors de la prédiction');
  }
});

// =================== FONCTIONS UTILITAIRES IA ===================

async function classifyQuery(query) {
  const queryLower = query.toLowerCase();
  
  // Classification basée sur mots-clés (rapide)
  if (queryLower.includes('prix') || queryLower.includes('coût') || queryLower.includes('fcfa')) {
    return 'price_analysis';
  }
  if (queryLower.includes('quartier') || queryLower.includes('zone') || queryLower.includes('services')) {
    return 'neighborhood_info';
  }
  if (queryLower.includes('investir') || queryLower.includes('rentabilité') || queryLower.includes('investissement')) {
    return 'investment_advice';
  }
  if (queryLower.includes('logement') || queryLower.includes('appartement') || queryLower.includes('chambre')) {
    return 'property_search';
  }
  
  return 'general_query';
}

async function extractSearchCriteria(query) {
  const criteria = {};
  const queryLower = query.toLowerCase();
  
  // Extraction du prix
  const priceMatch = queryLower.match(/(\d+)(?:\s*(?:k|000))?\s*(?:fcfa|francs?)/i);
  if (priceMatch) {
    const price = parseInt(priceMatch[1]) * (priceMatch[0].includes('k') ? 1000 : 1);
    
    if (queryLower.includes('moins de') || queryLower.includes('maximum') || queryLower.includes('max')) {
      criteria.priceMax = price;
    } else if (queryLower.includes('plus de') || queryLower.includes('minimum') || queryLower.includes('min')) {
      criteria.priceMin = price;
    } else {
      // Fourchette autour du prix mentionné (±20%)
      criteria.priceMin = Math.round(price * 0.8);
      criteria.priceMax = Math.round(price * 1.2);
    }
  }
  
  // Extraction des chambres
  const roomsMatch = queryLower.match(/(\d+)\s*chambre/);
  if (roomsMatch) {
    criteria.rooms = parseInt(roomsMatch[1]);
  }
  
  // Extraction de la localisation
  const locations = ['yaoundé', 'douala', 'bastos', 'essos', 'melen', 'makepe', 'bonanjo', 'akwa'];
  for (const loc of locations) {
    if (queryLower.includes(loc)) {
      criteria.location = loc;
      break;
    }
  }
  
  return criteria;
}

async function scorePropertyRelevance(properties, criteria, originalQuery) {
  return properties.map(property => {
    let score = 0;
    
    // Score basé sur le prix
    if (criteria.priceMin && criteria.priceMax) {
      const price = property.loyer || 0;
      if (price >= criteria.priceMin && price <= criteria.priceMax) {
        score += 30;
      } else {
        // Pénalité proportionnelle à l'écart
        const midRange = (criteria.priceMin + criteria.priceMax) / 2;
        const deviation = Math.abs(price - midRange) / midRange;
        score += Math.max(0, 30 - (deviation * 20));
      }
    }
    
    // Score basé sur les chambres
    if (criteria.rooms && property.nombreChambres === criteria.rooms) {
      score += 25;
    }
    
    // Score basé sur la localisation
    if (criteria.location) {
      const address = (property.adresse || '').toLowerCase();
      if (address.includes(criteria.location)) {
        score += 25;
      }
    }
    
    // Score textuel (correspondance avec la requête)
    const textScore = calculateTextRelevance(originalQuery, property);
    score += textScore * 20;
    
    property.relevanceScore = Math.round(score);
    return property;
  });
}

function calculateTextRelevance(query, property) {
  const queryWords = query.toLowerCase().split(' ');
  const propertyText = `${property.adresse} ${property.typeLogement} ${property.description || ''}`.toLowerCase();
  
  const matches = queryWords.filter(word => 
    word.length > 2 && propertyText.includes(word)
  );
  
  return matches.length / queryWords.length;
}

async function callGeminiAPI(prompt) {
  if (!GEMINI_API_KEY) {
    throw new Error('Clé API Gemini non configurée');
  }

  try {
    const response = await axios.post(
      `${GEMINI_API_URL}?key=${GEMINI_API_KEY}`,
      {
        contents: [{
          parts: [{ text: prompt }]
        }],
        generationConfig: {
          temperature: 0.7,
          topK: 40,
          topP: 0.95,
          maxOutputTokens: 1024
        }
      },
      {
        headers: { 'Content-Type': 'application/json' },
        timeout: 10000
      }
    );

    return response.data.candidates[0].content.parts[0].text;
  } catch (error) {
    console.error('Erreur API Gemini:', error);
    throw error;
  }
}

async function generatePropertySearchResponse(query, properties, criteria) {
  const prompt = `En tant qu'Horné, assistante IA immobilière camerounaise, répondez à cette recherche:

Requête: "${query}"
Nombre de résultats: ${properties.length}
Critères extraits: ${JSON.stringify(criteria)}

${properties.length > 0 ? 
  `Propriétés trouvées:
${properties.slice(0, 3).map(p => 
  `- ${p.typeLogement} à ${p.adresse}, ${p.loyer} FCFA/mois, ${p.nombreChambres} chambres`
).join('\n')}` 
  : 'Aucune propriété ne correspond exactement aux critères.'}

Réponse (max 150 mots, ton amical, signature "— Horné 💜"):`;

  return await callGeminiAPI(prompt);
}

async function callGeminiForPricePrediction(data) {
  const prompt = `Analyse de marché immobilier - ${data.quartier}, Cameroun:

Données actuelles:
- Quartier: ${data.quartier}
- Type: ${data.typeLogement}
- Chambres: ${data.nombreChambres}
- Prix moyen actuel: ${data.marketStats.avgPrice} FCFA
- Échantillon: ${data.marketStats.sampleSize} propriétés

Fournissez:
1. Prix recommandé pour ce type de bien
2. Fourchette de prix réaliste
3. Tendance du marché
4. Facteurs influençant le prix

Réponse structurée en 100 mots max:`;

  return await callGeminiAPI(prompt);
}

function getFallbackResponse(query, userType) {
  return {
    success: true,
    response: `Désolée, je rencontre un problème technique temporaire. 
    
Pouvez-vous reformuler votre question "${query}" ? Je ferai de mon mieux pour vous aider !

— **Horné** 💜`,
    category: 'technical_issue',
    confidence: 0.5
  };
}

// Fonctions de traitement spécialisées
async function processPropertySearch(query, userType, userId) {
  try {
    const db = admin.firestore();
    const searchCriteria = await extractSearchCriteria(query);
    
    // Construction de la requête Firestore
    let firestoreQuery = db.collection('biens_immobiliers')
      .where('statut', '==', 'disponible');

    // Appliquer les filtres si disponibles
    if (searchCriteria.priceMin) {
      firestoreQuery = firestoreQuery.where('loyer', '>=', searchCriteria.priceMin);
    }
    if (searchCriteria.priceMax) {
      firestoreQuery = firestoreQuery.where('loyer', '<=', searchCriteria.priceMax);
    }
    if (searchCriteria.rooms !== undefined) {
      firestoreQuery = firestoreQuery.where('nombreChambres', '==', searchCriteria.rooms);
    }

    const snapshot = await firestoreQuery.limit(20).get();
    
    let properties = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data(),
      relevanceScore: 0
    }));

    // Filtrage par localisation si spécifiée
    if (searchCriteria.location) {
      properties = properties.filter(prop => {
        const address = (prop.adresse || '').toLowerCase();
        return address.includes(searchCriteria.location.toLowerCase());
      });
    }

    // Scoring de pertinence simple
    properties = properties.map(property => {
      let score = 50; // Score de base
      
      // Bonus pour correspondance de prix
      if (searchCriteria.priceMin && searchCriteria.priceMax) {
        const price = property.loyer || 0;
        if (price >= searchCriteria.priceMin && price <= searchCriteria.priceMax) {
          score += 30;
        }
      }
      
      // Bonus pour correspondance de localisation
      if (searchCriteria.location) {
        const address = (property.adresse || '').toLowerCase();
        if (address.includes(searchCriteria.location.toLowerCase())) {
          score += 25;
        }
      }
      
      // Bonus pour correspondance de type
      if (searchCriteria.propertyType) {
        if (property.typeLogement === searchCriteria.propertyType) {
          score += 20;
        }
      }
      
      property.relevanceScore = score;
      return property;
    });

    // Tri par score de pertinence
    properties.sort((a, b) => b.relevanceScore - a.relevanceScore);
    const topProperties = properties.slice(0, 10);

    // Générer une réponse IA appropriée
    let aiResponse;
    if (topProperties.length > 0) {
      aiResponse = `🏠 **Parfait ! J'ai trouvé ${topProperties.length} logement${topProperties.length > 1 ? 's' : ''} à ${searchCriteria.location || 'votre zone'}**

${topProperties.slice(0, 3).map(p => 
  `• **${p.typeLogement}** à ${p.adresse} - **${p.loyer?.toLocaleString()} FCFA/mois**`
).join('\n')}

${topProperties.length > 3 ? `\n*Et ${topProperties.length - 3} autres options disponibles !*` : ''}

👆 **Cliquez ci-dessus pour voir tous les détails !**

— **Horné** 💜`;
    } else {
      aiResponse = `🔍 **Aucun logement trouvé pour "${query}"**

Je peux vous aider à :
• Élargir votre recherche
• Ajuster votre budget
• Explorer d'autres quartiers
• Vous notifier quand de nouveaux logements arrivent

Reformulez votre recherche ou donnez-moi plus de détails !

— **Horné** 💜`;
    }

    return {
      content: aiResponse,
      category: 'property_search',
      confidence: 0.9,
      metadata: {
        foundProperties: topProperties.length,
        searchCriteria: searchCriteria,
        properties: topProperties
      },
      suggestedActions: topProperties.length > 0 ? 
        ['Voir les détails', 'Affiner la recherche', 'Sauvegarder les favoris'] :
        ['Élargir la recherche', 'Modifier le budget', 'Autres quartiers'],
      hasPropertyResults: topProperties.length > 0
    };
  } catch (error) {
    console.error('Erreur dans processPropertySearch:', error);
    return {
      content: `Une erreur est survenue lors de la recherche. Pouvez-vous reformuler votre demande ?`,
      category: 'property_search',
      confidence: 0.3
    };
  }
}

async function processPriceAnalysis(query, userType) {
  return {
    content: `Analyse des prix en cours pour "${query}"...`,
    category: 'price_analysis', 
    confidence: 0.8
  };
}

async function processNeighborhoodInfo(query, userType) {
  return {
    content: `Informations sur le quartier demandé dans "${query}"...`,
    category: 'neighborhood_info',
    confidence: 0.8
  };
}

async function processInvestmentAdvice(query, userType) {
  return {
    content: `Conseils d'investissement pour "${query}"...`,
    category: 'investment_advice',
    confidence: 0.7
  };
}

async function processGeneralQuery(query, userType) {
  return {
    content: `Je traite votre demande "${query}". Comment puis-je vous aider davantage ?`,
    category: 'general_query',
    confidence: 0.6
  };
}