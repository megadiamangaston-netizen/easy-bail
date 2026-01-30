import 'package:cloud_firestore/cloud_firestore.dart';

class Utilisateur {
  final String uid; // L'ID utilisateur de Firebase Auth
  final String email;
  final String role; // 'bailleur' ou 'locataire'
  final String? nom; // Nom de famille
  final String? prenom; // Prénom
  final String? displayName; // Nom d'affichage de Google
  final String? photoUrl; // URL de la photo de profil de Google
  final List<String> favoriteProperties; // Liste des IDs des propriétés favorites

  // NOUVEAUX CHAMPS pour le contrat de bail
  final String? cni; // Numéro de la carte nationale d'identité
  final String? dateNaissance; // Date de naissance
  final String? lieuNaissance; // Lieu de naissance
  final String? nationalite; // Nationalité
  final String? statutMatrimonial; // Statut matrimonial
  final String? adresseDomicile; // Adresse de domicile
  final String? telephone; // Numéro de téléphone

  Utilisateur({
    required this.uid,
    required this.email,
    required this.role,
    this.nom,
    this.prenom,
    this.displayName,
    this.photoUrl,
    this.favoriteProperties = const [],
    this.cni,
    this.dateNaissance,
    this.lieuNaissance,
    this.nationalite,
    this.statutMatrimonial,
    this.adresseDomicile,
    this.telephone,
  });

  // Méthode pour convertir un document Firestore en objet Utilisateur
  factory Utilisateur.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Utilisateur(
      uid: doc.id,
      email: data['email'] ?? '',
      role: data['role'] ?? 'locataire',
      nom: data['nom'],
      prenom: data['prenom'],
      displayName: data['displayName'],
      photoUrl: data['photoUrl'],
      favoriteProperties: List<String>.from(data['favoriteProperties'] ?? []),
      cni: data['cni'],
      dateNaissance: data['dateNaissance'],
      lieuNaissance: data['lieuNaissance'],
      nationalite: data['nationalite'],
      statutMatrimonial: data['statutMatrimonial'],
      adresseDomicile: data['adresseDomicile'],
      telephone: data['telephone'],
    );
  }

  // Méthode pour convertir l'objet Utilisateur en Map pour Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'role': role,
      'nom': nom,
      'prenom': prenom,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'favoriteProperties': favoriteProperties,
      'cni': cni,
      'dateNaissance': dateNaissance,
      'lieuNaissance': lieuNaissance,
      'nationalite': nationalite,
      'statutMatrimonial': statutMatrimonial,
      'adresseDomicile': adresseDomicile,
      'telephone': telephone,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
