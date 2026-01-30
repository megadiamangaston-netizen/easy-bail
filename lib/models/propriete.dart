// lib/models/propriete.dart

import 'package:cloud_firestore/cloud_firestore.dart';

class Propriete {
  final String id;
  final String titre;
  final String description;
  final List<String> imageUrls;
  final String type;
  final String adresse;
  final double loyer;
  final String bailleurUid;
  String? locataireUid; // locataire accepté (null si aucun)
  String? locataireDisplayName; // NOUVEAU: Nom d'affichage du locataire
  String? locatairePhotoUrl; // NOUVEAU: URL de la photo du locataire
  String statut; // 'disponible', 'en attente', 'occupé'
  final int nombreChambres;
  final int nombreSallesBain; // Ajout de la propriété manquante
  final bool meuble;
  final double moisAvance;
  final double caution;
  final List<String> demandesLocatairesUid; // Liste des demandes locataires (UID)
  String? contractUrl; // NOUVEAU: URL du contrat de location

  // Champs pour la latitude et la longitude
  final double? latitude;
  final double? longitude;

  // Champ pour le statut certifié
  final bool isCertified;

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
    this.locataireDisplayName,
    this.locatairePhotoUrl,
    required this.statut,
    required this.nombreChambres,
    required this.nombreSallesBain,
    required this.meuble,
    required this.moisAvance,
    required this.caution,
    required this.demandesLocatairesUid,
    this.contractUrl,
    this.latitude,
    this.longitude,
    this.isCertified = false,
  });

  factory Propriete.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;

    if (data == null) {
      throw StateError('Document Firestore invalide pour ID: ${doc.id}');
    }

    double parseDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is String) return double.tryParse(value) ?? 0.0;
      if (value is num) return value.toDouble();
      return 0.0;
    }

    List<String> loadedImageUrls = [];
    if (data['imageUrls'] is List) {
      loadedImageUrls = List<String>.from(
        data['imageUrls'].map((e) => e.toString()),
      );
    } else if (data['imageUrl'] is String && data['imageUrl'].isNotEmpty) {
      loadedImageUrls = [data['imageUrl']];
    }

    List<String> demandes = [];
    if (data['demandesLocatairesUid'] is List) {
      demandes = List<String>.from(
        data['demandesLocatairesUid'].map((e) => e.toString()),
      );
    }

    return Propriete(
      id: doc.id,
      titre: data['titre'] ?? 'Titre inconnu',
      description: data['description'] ?? 'Pas de description.',
      imageUrls: loadedImageUrls,
      type: data['type'] ?? data['typeDeBien'] ?? 'Non spécifié',
      adresse: data['adresse'] ?? 'Adresse inconnue',
      loyer: parseDouble(data['loyer'] ?? data['loyerMensuel']),
      bailleurUid: data['bailleurUid'] ?? 'UID Bailleur Inconnu',
      locataireUid: data['locataireUid'],
      locataireDisplayName: data['locataireDisplayName'],
      locatairePhotoUrl: data['locatairePhotoUrl'],
      statut: data['statut'] ?? 'disponible',
      nombreChambres:
      (data['nombreChambres'] is num)
          ? (data['nombreChambres'] as num).toInt()
          : 0,
      nombreSallesBain:
      (data['nombreSallesBain'] is num)
          ? (data['nombreSallesBain'] as num).toInt()
          : 0,
      meuble: data['meuble'] ?? false,
      moisAvance: parseDouble(data['moisAvance']),
      caution: parseDouble(data['caution']),
      demandesLocatairesUid: demandes,
      contractUrl: data['contractUrl'] as String?,
      latitude:
      (data['latitude'] is num)
          ? (data['latitude'] as num).toDouble()
          : null,
      longitude:
      (data['longitude'] is num)
          ? (data['longitude'] as num).toDouble()
          : null,
      isCertified: data['isCertified'] ?? false,
    );
  }

  // Factory constructor fromMap pour la compatibilité avec les Maps
  factory Propriete.fromMap(Map<String, dynamic> data, {required String id}) {
    double parseDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is String) return double.tryParse(value) ?? 0.0;
      if (value is num) return value.toDouble();
      return 0.0;
    }

    List<String> loadedImageUrls = [];
    if (data['imageUrls'] is List) {
      loadedImageUrls = List<String>.from(
        data['imageUrls'].map((e) => e.toString()),
      );
    } else if (data['imageUrl'] is String && data['imageUrl'].isNotEmpty) {
      loadedImageUrls = [data['imageUrl']];
    }

    List<String> demandes = [];
    if (data['demandesLocatairesUid'] is List) {
      demandes = List<String>.from(
        data['demandesLocatairesUid'].map((e) => e.toString()),
      );
    }

    return Propriete(
      id: id,
      titre: data['titre'] ?? 'Titre inconnu',
      description: data['description'] ?? 'Pas de description.',
      imageUrls: loadedImageUrls,
      type: data['type'] ?? data['typeDeBien'] ?? 'Non spécifié',
      adresse: data['adresse'] ?? 'Adresse inconnue',
      loyer: parseDouble(data['loyer'] ?? data['loyerMensuel']),
      bailleurUid: data['bailleurUid'] ?? 'UID Bailleur Inconnu',
      locataireUid: data['locataireUid'],
      locataireDisplayName: data['locataireDisplayName'],
      locatairePhotoUrl: data['locatairePhotoUrl'],
      statut: data['statut'] ?? 'disponible',
      nombreChambres:
      (data['nombreChambres'] is num)
          ? (data['nombreChambres'] as num).toInt()
          : 0,
      nombreSallesBain:
      (data['nombreSallesBain'] is num)
          ? (data['nombreSallesBain'] as num).toInt()
          : 0,
      meuble: data['meuble'] ?? false,
      moisAvance: parseDouble(data['moisAvance']),
      caution: parseDouble(data['caution']),
      demandesLocatairesUid: demandes,
      contractUrl: data['contractUrl'] as String?,
      latitude:
      (data['latitude'] is num)
          ? (data['latitude'] as num).toDouble()
          : null,
      longitude:
      (data['longitude'] is num)
          ? (data['longitude'] as num).toDouble()
          : null,
      isCertified: data['isCertified'] ?? false,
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
      'locataireDisplayName': locataireDisplayName,
      'locatairePhotoUrl': locatairePhotoUrl,
      'statut': statut,
      'nombreChambres': nombreChambres,
      'nombreSallesBain': nombreSallesBain,
      'meuble': meuble,
      'moisAvance': moisAvance,
      'caution': caution,
      'demandesLocatairesUid': demandesLocatairesUid,
      'contractUrl': contractUrl,
      'latitude': latitude,
      'longitude': longitude,
      'isCertified': isCertified,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'titre': titre,
      'description': description,
      'imageUrls': imageUrls,
      'type': type,
      'adresse': adresse,
      'loyer': loyer,
      'bailleurUid': bailleurUid,
      'locataireUid': locataireUid,
      'locataireDisplayName': locataireDisplayName,
      'locatairePhotoUrl': locatairePhotoUrl,
      'statut': statut,
      'nombreChambres': nombreChambres,
      'nombreSallesBain': nombreSallesBain,
      'meuble': meuble,
      'moisAvance': moisAvance,
      'caution': caution,
      'demandesLocatairesUid': demandesLocatairesUid,
      'contractUrl': contractUrl,
      'latitude': latitude,
      'longitude': longitude,
      'isCertified': isCertified,
    };
  }
}
