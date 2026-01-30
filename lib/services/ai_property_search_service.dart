import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/result_wrapper.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';
import 'dart:convert';

class AIPropertySearchService {
  static final AIPropertySearchService _instance =
      AIPropertySearchService._internal();
  factory AIPropertySearchService() => _instance;
  AIPropertySearchService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Exécute une recherche basée sur une requête en langage naturel.
  Future<Result<List<Propriete>>> intelligentSearch(String query) async {
    try {
      AppLogger.ai('Search started', query: query);

      final searchContext = _analyzeQuery(query);
      final properties = await _executeSearch(searchContext);

      AppLogger.ai(
        'Search completed',
        query: query,
        resultsCount: properties.length,
      );

      return Result.success(properties);
    } catch (e, stackTrace) {
      AppLogger.ai('Search failed', query: query, error: e);
      return Result.error(
        'Erreur lors de la recherche.',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Analyse la requête pour extraire les filtres.
  SearchContext _analyzeQuery(String query) {
    final context = SearchContext();
    final queryLower = query.toLowerCase().trim();

    context.priceRange = _extractPriceRange(queryLower);
    context.location = _extractLocation(queryLower);
    context.propertyType = _extractPropertyType(queryLower);
    context.bedrooms = _extractBedrooms(queryLower);
    context.furnished = _extractFurnished(queryLower);
    context.keywords = _extractKeywords(queryLower);

    return context;
  }

  /// Extrait la fourchette de prix.
  PriceRange? _extractPriceRange(String query) {
    final pricePatterns = [
      RegExp(r'(\d+)\s*(?:fcfa|f|cfa|francs?)', caseSensitive: false),
      RegExp(r'(?:prix|loyer|coût|budget).*?(\d+)', caseSensitive: false),
      RegExp(r'(\d+)\s*(?:mille|k)', caseSensitive: false),
      RegExp(r'entre\s*(\d+)\s*et\s*(\d+)', caseSensitive: false),
      RegExp(r'moins\s*de\s*(\d+)', caseSensitive: false),
      RegExp(r'plus\s*de\s*(\d+)', caseSensitive: false),
      RegExp(r'maximum\s*(\d+)', caseSensitive: false),
      RegExp(r'minimum\s*(\d+)', caseSensitive: false),
    ];

    for (final pattern in pricePatterns) {
      final match = pattern.firstMatch(query);
      if (match != null) {
        if (pattern.pattern.contains('entre')) {
          final min = int.tryParse(match.group(1) ?? '0') ?? 0;
          final max = int.tryParse(match.group(2) ?? '0') ?? 0;
          return PriceRange(min: min.toDouble(), max: max.toDouble());
        } else if (pattern.pattern.contains('moins')) {
          final price = int.tryParse(match.group(1) ?? '0') ?? 0;
          return PriceRange(max: price.toDouble());
        } else if (pattern.pattern.contains('plus') ||
            pattern.pattern.contains('minimum')) {
          final price = int.tryParse(match.group(1) ?? '0') ?? 0;
          return PriceRange(min: price.toDouble());
        } else {
          var price = int.tryParse(match.group(1) ?? '0') ?? 0;

          if (pattern.pattern.contains('mille|k')) {
            price *= 1000;
          }

          // Marge de ±20%
          final margin = price * 0.2;
          return PriceRange(
            min: (price - margin).clamp(0, double.infinity),
            max: price + margin,
          );
        }
      }
    }
    return null;
  }

  /// Extrait la localisation de la requête
  String? _extractLocation(String query) {
    final lowerQuery = query.toLowerCase();

    // Villes principales du Cameroun
    final cities = [
      'yaoundé',
      'yaounde',
      'yde',
      'douala',
      'dla',
      'bamenda',
      'bafoussam',
      'garoua',
      'maroua',
      'ngaoundéré',
      'bertoua',
      'ebolowa',
      'kribi',
      'limbe',
      'buea',
      'kumba',
      'edéa',
    ];

    // Quartiers de Yaoundé
    final ydeQuartiers = [
      'bastos',
      'mvan',
      'ekounou',
      'nkolbisson',
      'mendong',
      'nlongkak',
      'emana',
      'biyem-assi',
      'essos',
      'mokolo',
      'mvog-mbi',
      'mvog-ada',
      'elig-edzoa',
      'tsinga',
      'mimboman',
      'nkol-eton',
      'ahala',
      'nkomo',
      'etoug-ebe',
      'djoungolo',
    ];

    // Quartiers de Douala
    final dlaQuartiers = [
      'akwa',
      'bonanjo',
      'bonapriso',
      'deido',
      'bassa',
      'new-bell',
      'makepe',
      'logpom',
      'pk8',
      'pk10',
      'pk12',
      'pk14',
      'pk17',
      'sodiko',
      'kotto',
      'cite-sic',
      'ndogpassi',
    ];

    final allLocations = [...cities, ...ydeQuartiers, ...dlaQuartiers];

    // Recherche directe dans la requête
    for (final location in allLocations) {
      if (lowerQuery.contains(location)) {
        return location;
      }
    }

    // Recherche de patterns géographiques plus flexibles
    final locationPatterns = [
      RegExp(
        r'(?:à|dans|sur|vers|proche|près de?)\s+([a-zA-ZÀ-ÿ\-\s]{2,20})',
        caseSensitive: false,
      ),
      RegExp(r'quartier\s+([a-zA-ZÀ-ÿ\-\s]{2,15})', caseSensitive: false),
      RegExp(r'ville\s+([a-zA-ZÀ-ÿ\-\s]{2,15})', caseSensitive: false),
    ];

    for (final pattern in locationPatterns) {
      final match = pattern.firstMatch(lowerQuery);
      if (match != null) {
        final location = match.group(1)?.trim().toLowerCase();
        if (location != null && location.length > 2) {
          // Vérifier si c'est une localisation connue
          for (final knownLocation in allLocations) {
            if (knownLocation.contains(location) ||
                location.contains(knownLocation)) {
              return knownLocation;
            }
          }
          return location;
        }
      }
    }

    return null;
  }

  /// Extrait le type de propriété
  String? _extractPropertyType(String query) {
    final typeMap = {
      'appartement': ['appartement', 'appart', 'app'],
      'maison': ['maison', 'villa', 'résidence'],
      'studio': ['studio', 'chambre salon'],
      'chambre': ['chambre', 'room'],
      'bureau': ['bureau', 'office', 'local commercial'],
      'local commercial': ['commerce', 'boutique', 'magasin', 'local'],
    };

    for (final entry in typeMap.entries) {
      for (final keyword in entry.value) {
        if (query.contains(keyword)) {
          return entry.key;
        }
      }
    }
    return null;
  }

  /// Extrait le nombre de chambres
  int? _extractBedrooms(String query) {
    final bedroomPatterns = [
      RegExp(r'(\d+)\s*(?:chambres?|ch|bedroom)', caseSensitive: false),
      RegExp(r'(?:chambres?|ch)\s*(\d+)', caseSensitive: false),
      RegExp(r'(\d+)\s*pièces?', caseSensitive: false),
    ];

    for (final pattern in bedroomPatterns) {
      final match = pattern.firstMatch(query);
      if (match != null) {
        return int.tryParse(match.group(1) ?? '0');
      }
    }
    return null;
  }

  /// Détermine si l'utilisateur cherche un logement meublé
  bool? _extractFurnished(String query) {
    if (query.contains('meublé') || query.contains('furnished')) {
      return true;
    }
    if (query.contains('non meublé') || query.contains('vide')) {
      return false;
    }
    return null;
  }

  /// Extrait les mots-clés généraux
  List<String> _extractKeywords(String query) {
    final keywords = <String>[];
    final words = query.split(' ');

    final importantWords =
        words
            .where(
              (word) =>
                  word.length > 3 &&
                  !_isStopWord(word) &&
                  !RegExp(r'^\d+$').hasMatch(word),
            )
            .toList();

    keywords.addAll(importantWords);
    return keywords;
  }

  /// Vérifie si un mot est un mot vide
  bool _isStopWord(String word) {
    final stopWords = [
      'le',
      'la',
      'les',
      'un',
      'une',
      'des',
      'du',
      'de',
      'et',
      'ou',
      'dans',
      'sur',
      'avec',
      'pour',
      'par',
      'je',
      'tu',
      'il',
      'elle',
      'nous',
      'vous',
      'ils',
      'elles',
      'ce',
      'cette',
      'ces',
      'mon',
      'ma',
      'mes',
      'ton',
      'ta',
      'tes',
      'son',
      'sa',
      'ses',
      'notre',
      'votre',
      'leur',
      'leurs',
      'qui',
      'que',
      'dont',
      'où',
      'quand',
      'comment',
      'pourquoi',
      'est',
      'sont',
      'était',
      'étaient',
      'sera',
      'seront',
      'avoir',
      'être',
      'faire',
      'aller',
      'venir',
      'voir',
      'savoir',
      'pouvoir',
      'vouloir',
      'devoir',
      'falloir',
      'cherche',
      'recherche',
      'trouve',
      'besoin',
      'veux',
      'voudrais',
      'aimerais',
    ];
    return stopWords.contains(word.toLowerCase());
  }

  /// Exécute la requête Firestore et applique les filtres
  Future<List<Propriete>> _executeSearch(SearchContext context) async {
    Query<Map<String, dynamic>> query = _firestore.collection(
      'biens_immobiliers',
    );

    query = query.where('statut', isEqualTo: 'disponible');

    // Filtrer directement par adresse si une localisation est présente
    if (context.location != null) {
      AppLogger.ai('Recherche localisation', query: context.location!);
      
      final locationVariants = _getLocationVariants(context.location!);
      
      // Firestore ne supporte pas le OR complexe, donc on fait plusieurs requêtes
      var allResults = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      
      for (final variant in locationVariants) {
        final locationQuery = query
            .where('adresse', isGreaterThanOrEqualTo: variant)
            .where('adresse', isLessThan: '$variant\uf8ff')
            .limit(20);
            
        try {
          final locationSnapshot = await locationQuery.get();
          allResults.addAll(locationSnapshot.docs);
        } catch (e) {
          AppLogger.error('Erreur recherche "$variant": $e');
        }
      }
      
      // Déduplication
      final uniqueResults = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
      for (final doc in allResults) {
        uniqueResults[doc.id] = doc;
      }
      allResults = uniqueResults.values.toList();
      
      var results = allResults.map((doc) => Propriete.fromFirestore(doc)).toList();
      
      // Filtres mémoire
      results = _applyMemoryFilters(results, context);
      
      // Ranking
      results = _rankResults(results, context);
      
      return results;
    }

    // Recherche classique (sans localisation spécifique)
    if (context.priceRange != null) {
      if (context.priceRange!.min != null) {
        query = query.where(
          'loyer',
          isGreaterThanOrEqualTo: context.priceRange!.min,
        );
      }
      if (context.priceRange!.max != null) {
        query = query.where(
          'loyer',
          isLessThanOrEqualTo: context.priceRange!.max,
        );
      }
    }

    if (context.propertyType != null) {
      query = query.where('type', isEqualTo: context.propertyType);
    }

    if (context.bedrooms != null) {
      query = query.where('nombreChambres', isEqualTo: context.bedrooms);
    }

    if (context.furnished != null) {
      query = query.where('meuble', isEqualTo: context.furnished);
    }

    final snapshot = await query.get();
    var results = snapshot.docs.map((doc) => Propriete.fromFirestore(doc)).toList();

    results = _rankResults(results, context);

    return results;
  }

  /// Classe les résultats par pertinence
  List<Propriete> _rankResults(
    List<Propriete> properties,
    SearchContext context,
  ) {
    final scored =
        properties.map((property) {
          double score = 0.0;

          // Score basé sur la correspondance de prix
          if (context.priceRange != null) {
            final min = context.priceRange!.min ?? 0.0;
            final max = context.priceRange!.max ?? double.infinity;
            final targetPrice = (min + max) / 2;
            final priceDiff = (property.loyer - targetPrice).abs();
            score += (1000000 - priceDiff) / 1000000 * 30; // Max 30 points
          }

          // Score basé sur la localisation
          if (context.location != null) {
            if (property.adresse.toLowerCase().contains(
              context.location!.toLowerCase(),
            )) {
              score += 25; // 25 points pour correspondance exacte
            }
          }

          // Score basé sur le type
          if (context.propertyType != null &&
              property.type.toLowerCase() ==
                  context.propertyType!.toLowerCase()) {
            score += 20; // 20 points
          }

          // Score basé sur les chambres
          if (context.bedrooms != null &&
              property.nombreChambres == context.bedrooms) {
            score += 15; // 15 points
          }

          // Score basé sur meublé
          if (context.furnished != null &&
              property.meuble == context.furnished) {
            score += 10; // 10 points
          }

          return PropertyScore(property: property, score: score);
        }).toList();

    // Trier par score décroissant
    scored.sort((a, b) => b.score.compareTo(a.score));

    return scored.map((ps) => ps.property).toList();
  }

  /// Générer les variantes de localisation pour la recherche Firestore
  List<String> _getLocationVariants(String location) {
    final variants = <String>[];
    final locationLower = location.toLowerCase();
    
    // Ajouter la localisation originale avec différentes casses
    variants.add(location);
    variants.add(location.toLowerCase());
    variants.add(_capitalizeFirst(location.toLowerCase()));
    
    // Variantes spécifiques pour les villes principales
    if (locationLower.contains('yaound') || locationLower == 'yde') {
      variants.addAll(['Yaoundé', 'yaoundé', 'Yaounde', 'yaounde', 'YDE', 'yde']);
    }
    
    if (locationLower.contains('douala') || locationLower == 'dla') {
      variants.addAll(['Douala', 'douala', 'DLA', 'dla']);
    }
    
    if (locationLower.contains('bafoussam')) {
      variants.addAll(['Bafoussam', 'bafoussam']);
    }
    
    // Quartiers de Yaoundé
    final ydeQuartiers = {
      'bastos': ['Bastos', 'bastos'],
      'essos': ['Essos', 'essos'],  
      'melen': ['Melen', 'melen'],
      'mvog': ['Mvog-Mbi', 'mvog-mbi', 'Mvog Mbi'],
      'tsinga': ['Tsinga', 'tsinga'],
      'emana': ['Emana', 'emana'],
      'nlongkak': ['Nlongkak', 'nlongkak'],
    };
    
    for (final entry in ydeQuartiers.entries) {
      if (locationLower.contains(entry.key)) {
        variants.addAll(entry.value);
      }
    }
    
    // Quartiers de Douala
    final dlaQuartiers = {
      'akwa': ['Akwa', 'akwa'],
      'bonanjo': ['Bonanjo', 'bonanjo'],
      'makepe': ['Makepe', 'makepe'],
      'bonapriso': ['Bonapriso', 'bonapriso'],
      'new-bell': ['New-Bell', 'new-bell', 'New Bell'],
    };
    
    for (final entry in dlaQuartiers.entries) {
      if (locationLower.contains(entry.key)) {
        variants.addAll(entry.value);
      }
    }
    
    // Supprimer les doublons et retourner
    return variants.toSet().toList();
  }
  
  /// Capitaliser la première lettre
  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
  
  /// Appliquer les filtres en mémoire après récupération Firestore
  List<Propriete> _applyMemoryFilters(List<Propriete> properties, SearchContext context) {
    var filtered = properties;
    
    // Filtrage secondaire par localisation (recherche flexible dans adresse)
    if (context.location != null) {
      final locationLower = context.location!.toLowerCase();
      filtered = filtered.where((property) {
        final adresseLower = property.adresse.toLowerCase();
        // Recherche flexible: contient la localisation quelque part dans l'adresse
        return adresseLower.contains(locationLower) ||
               _matchesLocationVariants(adresseLower, locationLower);
      }).toList();
    }
    
    // Filtrage par prix
    if (context.priceRange != null) {
      if (context.priceRange!.min != null) {
        filtered = filtered.where((p) => p.loyer >= context.priceRange!.min!).toList();
      }
      if (context.priceRange!.max != null) {
        filtered = filtered.where((p) => p.loyer <= context.priceRange!.max!).toList();
      }
    }
    
    // Filtrage par type
    if (context.propertyType != null) {
      filtered = filtered.where((p) => 
        p.type.toLowerCase() == context.propertyType!.toLowerCase()
      ).toList();
    }
    
    // Filtrage par chambres
    if (context.bedrooms != null) {
      filtered = filtered.where((p) => p.nombreChambres == context.bedrooms).toList();
    }
    
    // Filtrage par meublé
    if (context.furnished != null) {
      filtered = filtered.where((p) => p.meuble == context.furnished).toList();
    }
    
    return filtered;
  }
  
  /// Vérifier si l'adresse correspond aux variantes de localisation
  bool _matchesLocationVariants(String adresse, String location) {
    final variants = _getLocationVariants(location);
    return variants.any((variant) => 
      adresse.contains(variant.toLowerCase())
    );
  }

  /// Obtient des suggestions de recherche basées sur l'historique
  Future<List<String>> getSearchSuggestions(String partialQuery) async {
    final suggestions = <String>[];

    // Suggestions basées sur les villes populaires
    if (partialQuery.length >= 2) {
      final cities = ['Yaoundé', 'Douala', 'Bafoussam', 'Bamenda'];
      suggestions.addAll(
        cities.where(
          (city) => city.toLowerCase().startsWith(partialQuery.toLowerCase()),
        ),
      );
    }

    // Suggestions de prix populaires
    final priceRanges = [
      'moins de 50000 FCFA',
      'entre 50000 et 100000 FCFA',
      'entre 100000 et 200000 FCFA',
      'plus de 200000 FCFA',
    ];
    suggestions.addAll(priceRanges);

    // Suggestions de types
    final types = [
      'appartement meublé',
      'studio à Yaoundé',
      'maison 3 chambres',
      'chambre étudiant',
    ];
    suggestions.addAll(types);

    return suggestions.take(8).toList();
  }
}

/// Contexte de recherche extrait de la requête utilisateur
class SearchContext {
  PriceRange? priceRange;
  String? location;
  String? propertyType;
  int? bedrooms;
  bool? furnished;
  List<String> keywords = [];
}

/// Fourchette de prix
class PriceRange {
  final double? min;
  final double? max;

  PriceRange({this.min, this.max});
}

/// Score d'une propriété
class PropertyScore {
  final Propriete property;
  final double score;

  PropertyScore({required this.property, required this.score});
}
