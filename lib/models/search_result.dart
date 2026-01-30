import 'package:e_bail_intelligent/models/propriete.dart';

class SearchResult {
  final Propriete property;
  final double relevanceScore; // Score de pertinence entre 0.0 et 1.0
  final List<String> matchReasons; // Raisons de la correspondance

  SearchResult({
    required this.property,
    required this.relevanceScore,
    required this.matchReasons,
  });

  // Méthode pour créer un SearchResult à partir d'une Propriete
  factory SearchResult.fromProperty(Propriete property, {
    double relevanceScore = 1.0,
    List<String> matchReasons = const [],
  }) {
    return SearchResult(
      property: property,
      relevanceScore: relevanceScore.clamp(0.0, 1.0),
      matchReasons: matchReasons,
    );
  }

  // Méthode pour convertir en Map (utile pour le stockage)
  Map<String, dynamic> toMap() {
    return {
      'property': property.toFirestore(),
      'relevanceScore': relevanceScore,
      'matchReasons': matchReasons,
    };
  }

  // Méthode pour créer depuis une Map
  factory SearchResult.fromMap(Map<String, dynamic> map) {
    return SearchResult(
      property: Propriete.fromFirestore(map['property']),
      relevanceScore: (map['relevanceScore'] as num).toDouble(),
      matchReasons: List<String>.from(map['matchReasons'] ?? []),
    );
  }
}
