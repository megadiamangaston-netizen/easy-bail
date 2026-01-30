// test/services/analytics_service_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../lib/services/analytics_service.dart';

void main() {
  group('AnalyticsService Tests', () {
    late FakeFirebaseFirestore fakeFirestore;
    late AnalyticsService service;

    setUp(() {
      fakeFirestore = FakeFirebaseFirestore();
      service = AnalyticsService();
    });

    test('Calcul du dashboard financier', () async {
      // Arrange
      const bailleurUid = 'bailleur123';
      final thisMonth = DateTime.now();
      final startOfMonth = DateTime(thisMonth.year, thisMonth.month, 1);
      final endOfMonth = DateTime(thisMonth.year, thisMonth.month + 1, 0);

      // Créer des échéances payées ce mois
      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'Payé',
        'montant': 100000.0,
        'datePaiement': Timestamp.fromDate(thisMonth),
      });

      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'Payé',
        'montant': 150000.0,
        'datePaiement': Timestamp.fromDate(thisMonth),
      });

      // Créer des propriétés
      await fakeFirestore.collection('biens_immobiliers').add({
        'bailleurUid': bailleurUid,
        'statut': 'occupé',
        'loyer': 100000.0,
      });

      await fakeFirestore.collection('biens_immobiliers').add({
        'bailleurUid': bailleurUid,
        'statut': 'disponible',
        'loyer': 120000.0,
      });

      // Act
      final dashboard = await service.getBailleurFinancialDashboard(bailleurUid);

      // Assert
      expect(dashboard['revenusMois']['totalAnnuel'], equals(250000.0));
      expect(dashboard['proprietesStats']['total'], equals(2));
      expect(dashboard['proprietesStats']['occupees'], equals(1));
      expect(dashboard['tauxOccupation']['taux'], equals(50.0));
    });

    test('Évolution des revenus sur 6 mois', () async {
      // Arrange
      const bailleurUid = 'bailleur123';
      final now = DateTime.now();

      // Créer des paiements sur plusieurs mois
      for (int i = 0; i < 6; i++) {
        final month = DateTime(now.year, now.month - i, 15);
        await fakeFirestore.collection('echeances').add({
          'bailleurUid': bailleurUid,
          'statut': 'Payé',
          'montant': 100000.0 * (i + 1),
          'datePaiement': Timestamp.fromDate(month),
        });
      }

      // Act
      final evolution = await service.getRevenueEvolution(bailleurUid, 6);

      // Assert
      expect(evolution.length, equals(6));
      expect(evolution[0]['revenus'], equals(100000.0));
    });

    test('Rapport détaillé des paiements', () async {
      // Arrange
      const bailleurUid = 'bailleur123';
      final startDate = DateTime.now().subtract(const Duration(days: 30));
      final endDate = DateTime.now();

      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'Payé',
        'montant': 100000.0,
        'datePaiement': Timestamp.fromDate(DateTime.now()),
        'bailId': 'bail1',
      });

      await fakeFirestore.collection('echeances').add({
        'bailleurUid': bailleurUid,
        'statut': 'En attente',
        'montant': 120000.0,
        'dateEcheance': Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 5)),
        ),
        'bailId': 'bail2',
      });

      // Act
      final rapport = await service.generateFinancialReport(
        bailleurUid: bailleurUid,
        startDate: startDate,
        endDate: endDate,
      );

      // Assert
      expect(rapport['resume']['nombrePaiements'], equals(1));
      expect(rapport['resume']['totalRevenus'], equals(100000.0));
      expect(rapport['details'].length, equals(1));
    });

    test('Prédiction des revenus', () async {
      // Arrange
      const bailleurUid = 'bailleur123';

      // Créer des propriétés occupées
      await fakeFirestore.collection('biens_immobiliers').add({
        'bailleurUid': bailleurUid,
        'statut': 'occupé',
        'loyer': 100000.0,
      });

      await fakeFirestore.collection('biens_immobiliers').add({
        'bailleurUid': bailleurUid,
        'statut': 'occupé',
        'loyer': 150000.0,
      });

      // Act
      final predictions = await service.getRevenuePredictions(bailleurUid);

      // Assert
      expect(predictions['revenuMensuelPotentiel'], equals(250000.0));
      expect(predictions['revenuAnnuelPotentiel'], equals(3000000.0));
      expect(predictions['previsions'].length, equals(12));
    });
  });
}
