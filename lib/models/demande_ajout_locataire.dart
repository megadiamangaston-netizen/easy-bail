import 'package:cloud_firestore/cloud_firestore.dart';

class DemandeAjoutLocataire {
  final String id;
  final String bailleurUid;
  final String locataireUid;
  final String bienImmobilierId;
  final String bienAdresse;
  final double loyer;
  final String statut; // 'en_attente', 'acceptee', 'refusee'
  final DateTime dateCreation;
  final DateTime? dateReponse;
  final String? messagePersonnalise;

  DemandeAjoutLocataire({
    required this.id,
    required this.bailleurUid,
    required this.locataireUid,
    required this.bienImmobilierId,
    required this.bienAdresse,
    required this.loyer,
    required this.statut,
    required this.dateCreation,
    this.dateReponse,
    this.messagePersonnalise,
  });

  factory DemandeAjoutLocataire.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return DemandeAjoutLocataire(
      id: doc.id,
      bailleurUid: data['bailleurUid'] ?? '',
      locataireUid: data['locataireUid'] ?? '',
      bienImmobilierId: data['bienImmobilierId'] ?? '',
      bienAdresse: data['bienAdresse'] ?? '',
      loyer: (data['loyer'] ?? 0).toDouble(),
      statut: data['statut'] ?? 'en_attente',
      dateCreation: (data['dateCreation'] as Timestamp).toDate(),
      dateReponse:
          data['dateReponse'] != null
              ? (data['dateReponse'] as Timestamp).toDate()
              : null,
      messagePersonnalise: data['messagePersonnalise'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'bailleurUid': bailleurUid,
      'locataireUid': locataireUid,
      'bienImmobilierId': bienImmobilierId,
      'bienAdresse': bienAdresse,
      'loyer': loyer,
      'statut': statut,
      'dateCreation': Timestamp.fromDate(dateCreation),
      'dateReponse':
          dateReponse != null ? Timestamp.fromDate(dateReponse!) : null,
      'messagePersonnalise': messagePersonnalise,
    };
  }

  DemandeAjoutLocataire copyWith({
    String? id,
    String? bailleurUid,
    String? locataireUid,
    String? bienImmobilierId,
    String? bienAdresse,
    double? loyer,
    String? statut,
    DateTime? dateCreation,
    DateTime? dateReponse,
    String? messagePersonnalise,
  }) {
    return DemandeAjoutLocataire(
      id: id ?? this.id,
      bailleurUid: bailleurUid ?? this.bailleurUid,
      locataireUid: locataireUid ?? this.locataireUid,
      bienImmobilierId: bienImmobilierId ?? this.bienImmobilierId,
      bienAdresse: bienAdresse ?? this.bienAdresse,
      loyer: loyer ?? this.loyer,
      statut: statut ?? this.statut,
      dateCreation: dateCreation ?? this.dateCreation,
      dateReponse: dateReponse ?? this.dateReponse,
      messagePersonnalise: messagePersonnalise ?? this.messagePersonnalise,
    );
  }
}
