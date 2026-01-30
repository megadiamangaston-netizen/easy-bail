// lib/models/bien_immobilier.dart

import 'package:cloud_firestore/cloud_firestore.dart';

class Propriete {
  final String id;
  final String titre;
  final String description;
  final List<String> imageUrls;
  final String type; // 'appartement', 'maison', 'studio', 'villa'
  final String adresse;
  final double loyer;
  final String bailleurUid;
  final String? locataireUid; // null si disponible
  final String statut; // 'disponible', 'en_attente', 'occupe'
  final int nombreChambres;
  final int nombreSallesBain;
  final bool meuble;
  final double moisAvance;
  final double caution;
  final List<String> demandesLocatairesUid;
  final double? latitude;
  final double? longitude;
  final bool isCertified;
  final Timestamp createdAt;
  final Timestamp? updatedAt;

  Propriete({
    required this.id,
    required this.titre,
    required this.description,
    required this.imageUrls,
    required this.type,
    required this.adresse,
    required this.loyer,
    required this.bailleurUid,
    this.locataireUid,
    required this.statut,
    required this.nombreChambres,
    required this.nombreSallesBain,
    required this.meuble,
    required this.moisAvance,
    required this.caution,
    required this.demandesLocatairesUid,
    this.latitude,
    this.longitude,
    required this.isCertified,
    required this.createdAt,
    this.updatedAt,
  });

  factory Propriete.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Propriete(
      id: doc.id,
      titre: data['titre'] ?? '',
      description: data['description'] ?? '',
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      type: data['type'] ?? 'appartement',
      adresse: data['adresse'] ?? '',
      loyer: (data['loyer'] as num?)?.toDouble() ?? 0.0,
      bailleurUid: data['bailleurUid'] ?? '',
      locataireUid: data['locataireUid'],
      statut: data['statut'] ?? 'disponible',
      nombreChambres: (data['nombreChambres'] as num?)?.toInt() ?? 1,
      nombreSallesBain: (data['nombreSallesBain'] as num?)?.toInt() ?? 1,
      meuble: data['meuble'] ?? false,
      moisAvance: (data['moisAvance'] as num?)?.toDouble() ?? 0.0,
      caution: (data['caution'] as num?)?.toDouble() ?? 0.0,
      demandesLocatairesUid: List<String>.from(
        data['demandesLocatairesUid'] ?? [],
      ),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      isCertified: data['isCertified'] ?? false,
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updatedAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'titre': titre,
      'description': description,
      'imageUrls': imageUrls,
      'type': type,
      'adresse': adresse,
      'loyer': loyer,
      'bailleurUid': bailleurUid,
      'locataireUid': locataireUid,
      'statut': statut,
      'nombreChambres': nombreChambres,
      'nombreSallesBain': nombreSallesBain,
      'meuble': meuble,
      'moisAvance': moisAvance,
      'caution': caution,
      'demandesLocatairesUid': demandesLocatairesUid,
      'latitude': latitude,
      'longitude': longitude,
      'isCertified': isCertified,
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? Timestamp.now(),
    };
  }

  Propriete copyWith({
    String? titre,
    String? description,
    List<String>? imageUrls,
    String? type,
    String? adresse,
    double? loyer,
    String? bailleurUid,
    String? locataireUid,
    String? statut,
    int? nombreChambres,
    int? nombreSallesBain,
    bool? meuble,
    double? moisAvance,
    double? caution,
    List<String>? demandesLocatairesUid,
    double? latitude,
    double? longitude,
    bool? isCertified,
  }) {
    return Propriete(
      id: id,
      titre: titre ?? this.titre,
      description: description ?? this.description,
      imageUrls: imageUrls ?? this.imageUrls,
      type: type ?? this.type,
      adresse: adresse ?? this.adresse,
      loyer: loyer ?? this.loyer,
      bailleurUid: bailleurUid ?? this.bailleurUid,
      locataireUid: locataireUid ?? this.locataireUid,
      statut: statut ?? this.statut,
      nombreChambres: nombreChambres ?? this.nombreChambres,
      nombreSallesBain: nombreSallesBain ?? this.nombreSallesBain,
      meuble: meuble ?? this.meuble,
      moisAvance: moisAvance ?? this.moisAvance,
      caution: caution ?? this.caution,
      demandesLocatairesUid:
          demandesLocatairesUid ?? this.demandesLocatairesUid,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isCertified: isCertified ?? this.isCertified,
      createdAt: createdAt,
      updatedAt: Timestamp.now(),
    );
  }
}
