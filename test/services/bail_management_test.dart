// test/services/bail_management_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../lib/services/bail_management_service.dart';
import '../../lib/models/models.dart';

void main() {
  group('BailManagementService Tests', () {
    late FakeFirebaseFirestore fakeFirestore;
    late MockFirebaseAuth mockAuth;
    late BailManagementService service;

    setUp(() {
      fakeFirestore = FakeFirebaseFirestore();
      mockAuth = MockFirebaseAuth();
      service = BailManagementService();
    });

    test('Création de bail automatique', () async {
      // Arrange
      const bienId = 'bien123';
      const locataireUid = 'locataire123';
      const bailleurUid = 'bailleur123';
      const montantLoyer = 150000.0;

      // Créer des données de test
      await fakeFirestore.collection('biens_immobiliers').doc(bienId).set({
        'id': bienId,
        'titre': 'Appartement Test',
        'bailleurUid': bailleurUid,
        'statut': 'disponible',
        'prix': montantLoyer,
      });

      // Act
      final bailId = await service.createBail(
        bienImmobilierId: bienId,
        bailleurUid: bailleurUid,
        locataireUid: locataireUid,
        montantLoyer: montantLoyer,
        dateDebut: DateTime.now(),
        dureeMois: 12,
      );

      // Assert
      expect(bailId, isNotNull);

      final bailDoc = await fakeFirestore.collection('baux').doc(bailId!).get();
      expect(bailDoc.exists, true);
      expect(bailDoc.data()!['locataireUid'], equals(locataireUid));
      expect(bailDoc.data()!['montantLoyer'], equals(montantLoyer));
    });

    test('Création automatique des échéances lors de création bail', () async {
      // Arrange
      const bienId = 'bien123';
      const locataireUid = 'locataire123';
      const bailleurUid = 'bailleur123';
      const montantLoyer = 100000.0;

      await fakeFirestore.collection('biens_immobiliers').doc(bienId).set({
        'id': bienId,
        'titre': 'Appartement Test',
        'bailleurUid': bailleurUid,
        'statut': 'disponible',
        'prix': montantLoyer,
      });

      // Act - Créer un bail (qui génère automatiquement les échéances)
      final bailId = await service.createBail(
        bienImmobilierId: bienId,
        bailleurUid: bailleurUid,
        locataireUid: locataireUid,
        montantLoyer: montantLoyer,
        dateDebut: DateTime.now(),
        dureeMois: 12,
      );

      // Assert
      expect(bailId, isNotNull);

      final echeances =
          await fakeFirestore
              .collection('echeances')
              .where('bailId', isEqualTo: bailId!)
              .get();

      expect(echeances.docs.length, equals(12)); // 12 mois

      for (final doc in echeances.docs) {
        expect(doc.data()['montant'], equals(montantLoyer));
        expect(doc.data()['statut'], equals('En attente'));
      }
    });

    test('Terminaison de bail', () async {
      // Arrange
      const bailId = 'bail123';
      const bienId = 'bien123';

      await fakeFirestore.collection('baux').doc(bailId).set({
        'id': bailId,
        'bienImmobilierId': bienId,
        'statut': 'actif',
      });

      await fakeFirestore.collection('biens_immobiliers').doc(bienId).set({
        'id': bienId,
        'statut': 'loue',
        'locataireUid': 'locataire123',
      });

      // Créer des échéances futures
      await fakeFirestore.collection('echeances').add({
        'bailId': bailId,
        'dateEcheance': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 30)),
        ),
        'statut': 'En attente',
      });

      // Act
      await service.terminateBail(bailId, reason: 'Fin de contrat');

      // Assert
      final bailDoc = await fakeFirestore.collection('baux').doc(bailId).get();
      expect(bailDoc.data()!['statut'], equals('Terminé'));

      final bienDoc =
          await fakeFirestore.collection('biens_immobiliers').doc(bienId).get();
      expect(bienDoc.data()!['statut'], equals('disponible'));
      expect(bienDoc.data()!['locataireUid'], isNull);
    });

    test('Calcul des statistiques bailleur', () async {
      // Arrange
      const bailleurUid = 'bailleur123';

      // Créer des paiements de test
      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'Payé',
        'montant': 100000.0,
        'datePaiement': Timestamp.now().subtract(const Duration(days: 15)),
      });

      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'En retard',
        'montant': 100000.0,
        'dateEcheance': Timestamp.now().subtract(const Duration(days: 5)),
      });

      // Act
      final stats = await service.getBailleurStats(bailleurUid);

      // Assert
      expect(stats['totalPaiementsRecus'], equals(1));
      expect(stats['montantTotalRecu'], equals(100000.0));
      expect(stats['paiementsEnRetard'], equals(1));
    });

    test('Recherche de baux par locataire', () async {
      // Arrange
      const locataireUid = 'locataire123';

      await fakeFirestore.collection('baux').add({
        'locataireUid': locataireUid,
        'statut': 'actif',
        'bienImmobilierId': 'bien1',
      });

      await fakeFirestore.collection('baux').add({
        'locataireUid': locataireUid,
        'statut': 'terminé',
        'bienImmobilierId': 'bien2',
      });

      // Act
      final bauxStream = service.getBauxByUser(locataireUid, 'locataire');
      final baux = await bauxStream.first;

      // Assert
      expect(baux.length, equals(2));
      expect(baux.every((b) => b.locataireUid == locataireUid), true);
    });
  });

  group('Bail Model Tests', () {
    test('Sérialisation/Désérialisation Firestore', () async {
      // Arrange
      final bail = Bail(
        id: 'bail123',
        bienImmobilierId: 'bien123',
        bailleurUid: 'bailleur123',
        locataireUid: 'locataire123',
        montantLoyer: 150000.0,
        dateDebut: DateTime.now(),
        dateFin: DateTime.now().add(const Duration(days: 365)),
        statut: 'actif',
        clauses: ['Clause 1', 'Clause 2'],
      );

      // Act
      final data = bail.toFirestore();
      final reconstructedBail = Bail.fromFirestore(data, 'bail123');

      // Assert
      expect(reconstructedBail.id, equals(bail.id));
      expect(reconstructedBail.bienImmobilierId, equals(bail.bienImmobilierId));
      expect(reconstructedBail.montantLoyer, equals(bail.montantLoyer));
      expect(reconstructedBail.statut, equals(bail.statut));
      expect(reconstructedBail.clauses.length, equals(2));
    });
  });
}
