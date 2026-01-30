// lib/models/bail.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class Bail {
  final String id; // ID du document Firestore
  final String bienImmobilierId; // ID du bien associé
  final String bailleurUid; // UID du bailleur
  final String locataireUid; // UID du locataire
  final double montantLoyer;
  final Timestamp dateDebut;
  final Timestamp dateFin;
  final String? clauses; // Clauses spécifiques du bail
  final String? statut; // Ex: 'Actif', 'Terminé', 'En attente'
  final Timestamp createdAt;

  Bail({
    required this.id,
    required this.bienImmobilierId,
    required this.bailleurUid,
    required this.locataireUid,
    required this.montantLoyer,
    required this.dateDebut,
    required this.dateFin,
    this.clauses,
    this.statut,
    required this.createdAt,
  });

  factory Bail.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Bail(
      id: doc.id,
      bienImmobilierId: data['bienImmobilierId'] ?? '',
      bailleurUid: data['bailleurUid'] ?? '',
      locataireUid: data['locataireUid'] ?? '',
      montantLoyer: (data['montantLoyer'] as num?)?.toDouble() ?? 0.0,
      dateDebut: data['dateDebut'] as Timestamp? ?? Timestamp.now(),
      dateFin: data['dateFin'] as Timestamp? ?? Timestamp.now(),
      clauses: data['clauses'],
      statut: data['statut'],
      createdAt: data['createdAt'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'bienImmobilierId': bienImmobilierId,
      'bailleurUid': bailleurUid,
      'locataireUid': locataireUid,
      'montantLoyer': montantLoyer,
      'dateDebut': dateDebut,
      'dateFin': dateFin,
      'clauses': clauses,
      'statut': statut,
      'createdAt': createdAt,
    };
  }
}