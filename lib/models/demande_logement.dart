// lib/models/demande_logement.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class DemandeLogement {
  final String id;
  final String locataireUid;
  final String bailleurUid;
  final String bienImmobilierId;
  final String statut; // "En attente", "Acceptée", "Refusée"
  final Timestamp dateDemande;

  // Nouveaux champs pour la dénormalisation
  final String? locataireDisplayName;
  final String? locatairePhotoUrl;
  final String? locataireFcmToken;

  DemandeLogement({
    required this.id,
    required this.locataireUid,
    required this.bailleurUid,
    required this.bienImmobilierId,
    required this.statut,
    required this.dateDemande,
    // Les nouveaux champs sont inclus dans le constructeur
    this.locataireDisplayName,
    this.locatairePhotoUrl,
    this.locataireFcmToken,
  });

  // Méthode pour convertir un document Firestore en objet DemandeLogement
  factory DemandeLogement.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return DemandeLogement(
      id: doc.id,
      locataireUid: data['locataireUid'] ?? '',
      bailleurUid: data['bailleurUid'] ?? '',
      bienImmobilierId: data['bienImmobilierId'] ?? '',
      statut: data['statut'] ?? 'En attente',
      dateDemande: data['dateDemande'] ?? Timestamp.now(),
      // Les nouveaux champs sont lus depuis le document
      locataireDisplayName: data['locataireDisplayName'],
      locatairePhotoUrl: data['locatairePhotoUrl'],
      locataireFcmToken: data['locataireFcmToken'],
    );
  }

  // Méthode pour convertir l'objet DemandeLogement en Map pour Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'locataireUid': locataireUid,
      'bailleurUid': bailleurUid,
      'bienImmobilierId': bienImmobilierId,
      'statut': statut,
      'dateDemande': dateDemande,
      // Les nouveaux champs sont inclus dans le Map
      'locataireDisplayName': locataireDisplayName,
      'locatairePhotoUrl': locatairePhotoUrl,
      'locataireFcmToken': locataireFcmToken,
    };
  }
}
