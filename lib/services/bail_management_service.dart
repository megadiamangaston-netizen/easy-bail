// lib/services/bail_management_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/bail.dart';
import '../models/propriete.dart';
import '../utils/app_logger.dart';

class BailManagementService {
  static final BailManagementService _instance =
      BailManagementService._internal();
  factory BailManagementService() => _instance;
  BailManagementService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Crée automatiquement un bail lors de l'acceptation d'une demande
  Future<String?> createBail({
    required String bienImmobilierId,
    required String bailleurUid,
    required String locataireUid,
    required double montantLoyer,
    required DateTime dateDebut,
    required int dureeMois,
    String? clauses,
  }) async {
    try {
      final dateFin = DateTime(
        dateDebut.year,
        dateDebut.month + dureeMois,
        dateDebut.day,
      );

      final bailData = {
        'bienImmobilierId': bienImmobilierId,
        'bailleurUid': bailleurUid,
        'locataireUid': locataireUid,
        'montantLoyer': montantLoyer,
        'dateDebut': Timestamp.fromDate(dateDebut),
        'dateFin': Timestamp.fromDate(dateFin),
        'clauses': clauses ?? _getDefaultClauses(),
        'statut': 'Actif',
        'createdAt': Timestamp.now(),
      };

      final docRef = await _firestore.collection('baux').add(bailData);

      // Mettre à jour le statut de la propriété
      await _firestore
          .collection('biens_immobiliers')
          .doc(bienImmobilierId)
          .update({
            'statut': 'occupé',
            'locataireUid': locataireUid,
            'updatedAt': Timestamp.now(),
          });

      // Créer les échéances de paiement
      await _createPaymentSchedule(docRef.id, dateDebut, dateFin, montantLoyer);

      AppLogger.info(
        'Bail créé avec succès: ${docRef.id}',
        'BailManagementService',
      );
      return docRef.id;
    } catch (e) {
      AppLogger.error(
        'Erreur lors de la création du bail: $e',
        'BailManagementService',
      );
      return null;
    }
  }

  /// Crée un planning de paiement automatique
  Future<void> _createPaymentSchedule(
    String bailId,
    DateTime dateDebut,
    DateTime dateFin,
    double montantLoyer,
  ) async {
    try {
      final echeances = <Map<String, dynamic>>[];
      DateTime currentDate = DateTime(
        dateDebut.year,
        dateDebut.month,
        dateDebut.day,
      );

      while (currentDate.isBefore(dateFin)) {
        echeances.add({
          'bailId': bailId,
          'montant': montantLoyer,
          'dateEcheance': Timestamp.fromDate(currentDate),
          'statut': 'En attente',
          'createdAt': Timestamp.now(),
        });

        // Passer au mois suivant
        currentDate = DateTime(
          currentDate.month == 12 ? currentDate.year + 1 : currentDate.year,
          currentDate.month == 12 ? 1 : currentDate.month + 1,
          currentDate.day,
        );
      }

      // Créer toutes les échéances en batch
      final batch = _firestore.batch();
      for (final echeance in echeances) {
        final docRef = _firestore.collection('echeances').doc();
        batch.set(docRef, echeance);
      }
      await batch.commit();

      AppLogger.info(
        '${echeances.length} échéances créées pour le bail $bailId',
        'BailManagementService',
      );
    } catch (e) {
      AppLogger.error(
        'Erreur lors de la création des échéances: $e',
        'BailManagementService',
      );
    }
  }

  /// Termine un bail
  Future<bool> terminateBail(String bailId, {String? reason}) async {
    try {
      // Récupérer le bail
      final bailDoc = await _firestore.collection('baux').doc(bailId).get();
      if (!bailDoc.exists) return false;

      final bailData = bailDoc.data() as Map<String, dynamic>;
      final bienId = bailData['bienImmobilierId'];

      // Mettre à jour le bail
      await _firestore.collection('baux').doc(bailId).update({
        'statut': 'Terminé',
        'dateTermination': Timestamp.now(),
        'raisonTermination': reason,
        'updatedAt': Timestamp.now(),
      });

      // Libérer la propriété
      await _firestore.collection('biens_immobiliers').doc(bienId).update({
        'statut': 'disponible',
        'locataireUid': null,
        'updatedAt': Timestamp.now(),
      });

      // Annuler les échéances futures
      await _cancelFuturePayments(bailId);

      AppLogger.info('Bail terminé: $bailId', 'BailManagementService');
      return true;
    } catch (e) {
      AppLogger.error(
        'Erreur lors de la terminaison du bail: $e',
        'BailManagementService',
      );
      return false;
    }
  }

  /// Annule les paiements futurs
  Future<void> _cancelFuturePayments(String bailId) async {
    try {
      final query =
          await _firestore
              .collection('echeances')
              .where('bailId', isEqualTo: bailId)
              .where('statut', isEqualTo: 'En attente')
              .where('dateEcheance', isGreaterThan: Timestamp.now())
              .get();

      final batch = _firestore.batch();
      for (final doc in query.docs) {
        batch.update(doc.reference, {
          'statut': 'Annulé',
          'updatedAt': Timestamp.now(),
        });
      }
      await batch.commit();
    } catch (e) {
      AppLogger.error(
        'Erreur lors de l\'annulation des paiements: $e',
        'BailManagementService',
      );
    }
  }

  /// Récupère les baux d'un utilisateur
  Stream<List<Bail>> getBauxByUser(String userId, String userRole) {
    final field = userRole == 'bailleur' ? 'bailleurUid' : 'locataireUid';

    return _firestore
        .collection('baux')
        .where(field, isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Bail.fromFirestore(doc)).toList(),
        );
  }

  /// Récupère les échéances en retard
  Stream<QuerySnapshot> getOverduePayments(String userId, String userRole) {
    final field = userRole == 'bailleur' ? 'bailleurUid' : 'locataireUid';

    return _firestore
        .collection('echeances')
        .where(field, isEqualTo: userId)
        .where('statut', isEqualTo: 'En attente')
        .where('dateEcheance', isLessThan: Timestamp.now())
        .snapshots();
  }

  /// Marque un paiement comme effectué
  Future<bool> markPaymentAsPaid(
    String echeanceId,
    String paymentMethod,
    String? transactionId,
  ) async {
    try {
      await _firestore.collection('echeances').doc(echeanceId).update({
        'statut': 'Payé',
        'datePaiement': Timestamp.now(),
        'methodePaiement': paymentMethod,
        'referenceTransaction': transactionId,
        'updatedAt': Timestamp.now(),
      });

      AppLogger.info(
        'Paiement marqué comme payé: $echeanceId',
        'BailManagementService',
      );
      return true;
    } catch (e) {
      AppLogger.error(
        'Erreur lors de la mise à jour du paiement: $e',
        'BailManagementService',
      );
      return false;
    }
  }

  /// Récupère les statistiques d'un bailleur
  Future<Map<String, dynamic>> getBailleurStats(String bailleurUid) async {
    try {
      // Nombre de baux actifs
      final bauxActifs =
          await _firestore
              .collection('baux')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'Actif')
              .get();

      // Revenus du mois en cours
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0);

      final revenusMois =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'Payé')
              .where(
                'datePaiement',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
              )
              .where(
                'datePaiement',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth),
              )
              .get();

      double totalRevenusMois = 0;
      for (final doc in revenusMois.docs) {
        final data = doc.data() as Map<String, dynamic>;
        totalRevenusMois += (data['montant'] as num?)?.toDouble() ?? 0;
      }

      // Paiements en retard
      final retards =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'En attente')
              .where('dateEcheance', isLessThan: Timestamp.now())
              .get();

      return {
        'bauxActifs': bauxActifs.docs.length,
        'revenusMoisActuel': totalRevenusMois,
        'paiementsEnRetard': retards.docs.length,
        'derniereMiseAJour': Timestamp.now(),
      };
    } catch (e) {
      AppLogger.error(
        'Erreur lors de la récupération des stats: $e',
        'BailManagementService',
      );
      return {};
    }
  }

  /// Clauses par défaut
  String _getDefaultClauses() {
    return '''
CLAUSES STANDARD DU BAIL:

1. DURÉE ET RENOUVELLEMENT
   - Le présent bail est conclu pour la durée convenue
   - Renouvellement tacite sauf préavis

2. LOYER ET CHARGES
   - Paiement mensuel à terme échu
   - Révision annuelle selon l'indice légal

3. OBLIGATIONS DU LOCATAIRE
   - Usage paisible et conforme à la destination
   - Entretien courant du logement
   - Assurance habitation obligatoire

4. OBLIGATIONS DU BAILLEUR
   - Délivrer le logement en bon état
   - Effectuer les grosses réparations
   - Garantir la jouissance paisible

5. RÉSILIATION
   - Préavis selon la législation en vigueur
   - État des lieux de sortie obligatoire
''';
  }
}
