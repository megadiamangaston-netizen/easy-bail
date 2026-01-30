// lib/services/analytics_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/app_logger.dart';

class AnalyticsService {
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Récupère le dashboard financier complet d'un bailleur
  Future<Map<String, dynamic>> getBailleurFinancialDashboard(
    String bailleurUid,
  ) async {
    try {
      final now = DateTime.now();
      final currentYear = now.year;
      final currentMonth = now.month;

      // Récupération des données en parallèle
      final results = await Future.wait([
        _getRevenusParMois(bailleurUid, currentYear),
        _getTotalProprietesStats(bailleurUid),
        _getPaiementsEnRetard(bailleurUid),
        _getTauxOccupation(bailleurUid),
        _getRevenusMoyenParPropriete(bailleurUid),
        _getEvolutionRevenus(bailleurUid, 12), // 12 derniers mois
      ]);

      return {
        'revenusMois': results[0],
        'proprietesStats': results[1],
        'paiementsRetard': results[2],
        'tauxOccupation': results[3],
        'revenusMoyens': results[4],
        'evolutionRevenus': results[5],
        'genereLe': Timestamp.now(),
      };
    } catch (e) {
      AppLogger.error('Erreur dashboard financier: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Calcule les revenus par mois pour l'année courante
  Future<Map<String, dynamic>> _getRevenusParMois(
    String bailleurUid,
    int annee,
  ) async {
    try {
      final startYear = DateTime(annee, 1, 1);
      final endYear = DateTime(annee + 1, 1, 1);

      final query =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'Payé')
              .where(
                'datePaiement',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startYear),
              )
              .where('datePaiement', isLessThan: Timestamp.fromDate(endYear))
              .get();

      final revenusMois = <int, double>{};
      double totalAnnuel = 0;

      for (final doc in query.docs) {
        final data = doc.data();
        final montant = (data['montant'] as num?)?.toDouble() ?? 0;
        final datePaiement = (data['datePaiement'] as Timestamp).toDate();
        final mois = datePaiement.month;

        revenusMois[mois] = (revenusMois[mois] ?? 0) + montant;
        totalAnnuel += montant;
      }

      return {
        'parMois': revenusMois,
        'totalAnnuel': totalAnnuel,
        'moyenneMensuelle': totalAnnuel / 12,
        'annee': annee,
      };
    } catch (e) {
      AppLogger.error('Erreur calcul revenus: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Statistiques des propriétés
  Future<Map<String, dynamic>> _getTotalProprietesStats(
    String bailleurUid,
  ) async {
    try {
      final query =
          await _firestore
              .collection('biens_immobiliers')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .get();

      int total = 0;
      int occupees = 0;
      int disponibles = 0;
      double loyerMoyenOccupe = 0;
      double loyerMoyenDisponible = 0;
      double loyerTotal = 0;

      for (final doc in query.docs) {
        final data = doc.data();
        final statut = data['statut'] as String?;
        final loyer = (data['loyer'] as num?)?.toDouble() ?? 0;

        total++;
        loyerTotal += loyer;

        if (statut == 'occupé') {
          occupees++;
          loyerMoyenOccupe += loyer;
        } else if (statut == 'disponible') {
          disponibles++;
          loyerMoyenDisponible += loyer;
        }
      }

      return {
        'total': total,
        'occupees': occupees,
        'disponibles': disponibles,
        'loyerMoyenOccupe': occupees > 0 ? loyerMoyenOccupe / occupees : 0,
        'loyerMoyenDisponible':
            disponibles > 0 ? loyerMoyenDisponible / disponibles : 0,
        'loyerTotalPotentiel': loyerTotal,
        'tauxOccupation': total > 0 ? (occupees / total * 100) : 0,
      };
    } catch (e) {
      AppLogger.error('Erreur stats propriétés: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Paiements en retard
  Future<Map<String, dynamic>> _getPaiementsEnRetard(String bailleurUid) async {
    try {
      final query =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'En attente')
              .where('dateEcheance', isLessThan: Timestamp.now())
              .get();

      double montantTotal = 0;
      int nombreEcheances = query.docs.length;
      final Map<String, int> retardParPropriete = {};

      for (final doc in query.docs) {
        final data = doc.data();
        final montant = (data['montant'] as num?)?.toDouble() ?? 0;
        final bailId = data['bailId'] as String?;

        montantTotal += montant;

        if (bailId != null) {
          // Récupérer le nom de la propriété via le bail
          try {
            final bailDoc =
                await _firestore.collection('baux').doc(bailId).get();
            if (bailDoc.exists) {
              final bailData = bailDoc.data() as Map<String, dynamic>;
              final bienId = bailData['bienImmobilierId'] as String?;

              if (bienId != null) {
                final bienDoc =
                    await _firestore
                        .collection('biens_immobiliers')
                        .doc(bienId)
                        .get();
                if (bienDoc.exists) {
                  final bienData = bienDoc.data() as Map<String, dynamic>;
                  final titre =
                      bienData['titre'] as String? ?? 'Propriété inconnue';
                  retardParPropriete[titre] =
                      (retardParPropriete[titre] ?? 0) + 1;
                }
              }
            }
          } catch (e) {
            AppLogger.warning(
              'Erreur récupération propriété pour retard: $e',
              'AnalyticsService',
            );
          }
        }
      }

      return {
        'montantTotal': montantTotal,
        'nombreEcheances': nombreEcheances,
        'parPropriete': retardParPropriete,
      };
    } catch (e) {
      AppLogger.error('Erreur paiements retard: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Taux d'occupation détaillé
  Future<Map<String, dynamic>> _getTauxOccupation(String bailleurUid) async {
    try {
      final proprietesStats = await _getTotalProprietesStats(bailleurUid);
      final total = proprietesStats['total'] as int? ?? 0;
      final occupees = proprietesStats['occupees'] as int? ?? 0;

      if (total == 0) {
        return {
          'taux': 0.0,
          'proprietes': {'total': 0, 'occupees': 0, 'disponibles': 0},
          'evolution': [],
        };
      }

      // Évolution sur 6 mois
      final evolution = <Map<String, dynamic>>[];
      final now = DateTime.now();

      for (int i = 5; i >= 0; i--) {
        final targetDate = DateTime(now.year, now.month - i, 1);
        // Pour une implémentation complète, il faudrait traquer l'historique
        // Ici on simule avec des données actuelles
        evolution.add({
          'mois': targetDate.month,
          'annee': targetDate.year,
          'taux': (occupees / total * 100).roundToDouble(),
        });
      }

      return {
        'taux': (occupees / total * 100).roundToDouble(),
        'proprietes': proprietesStats,
        'evolution': evolution,
      };
    } catch (e) {
      AppLogger.error('Erreur taux occupation: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Revenus moyens par propriété
  Future<Map<String, dynamic>> _getRevenusMoyenParPropriete(
    String bailleurUid,
  ) async {
    try {
      // Récupérer toutes les propriétés du bailleur
      final proprietesQuery =
          await _firestore
              .collection('biens_immobiliers')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .get();

      final revenusProprietes = <String, Map<String, dynamic>>{};

      for (final propDoc in proprietesQuery.docs) {
        final propData = propDoc.data();
        final titre = propData['titre'] as String? ?? 'Sans titre';

        // Récupérer les baux pour cette propriété
        final bauxQuery =
            await _firestore
                .collection('baux')
                .where('bienImmobilierId', isEqualTo: propDoc.id)
                .get();

        double revenus = 0;
        int paiements = 0;

        for (final bailDoc in bauxQuery.docs) {
          // Récupérer les paiements pour ce bail
          final paiementsQuery =
              await _firestore
                  .collection('echeances')
                  .where('bailId', isEqualTo: bailDoc.id)
                  .where('statut', isEqualTo: 'Payé')
                  .get();

          for (final paiementDoc in paiementsQuery.docs) {
            final paiementData = paiementDoc.data();
            revenus += (paiementData['montant'] as num?)?.toDouble() ?? 0;
            paiements++;
          }
        }

        revenusProprietes[titre] = {
          'revenus': revenus,
          'paiements': paiements,
          'loyerMensuel': propData['loyer'] as double? ?? 0,
          'statut': propData['statut'] as String? ?? 'inconnu',
        };
      }

      return {
        'parPropriete': revenusProprietes,
        'proprietesPlusRentables': _getTopProprietes(revenusProprietes, true),
        'proprietesMoinsRentables': _getTopProprietes(revenusProprietes, false),
      };
    } catch (e) {
      AppLogger.error('Erreur revenus par propriété: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Évolution des revenus sur N mois
  Future<List<Map<String, dynamic>>> _getEvolutionRevenus(
    String bailleurUid,
    int nombreMois,
  ) async {
    try {
      final evolution = <Map<String, dynamic>>[];
      final now = DateTime.now();

      for (int i = nombreMois - 1; i >= 0; i--) {
        final targetDate = DateTime(now.year, now.month - i, 1);
        final nextMonth = DateTime(targetDate.year, targetDate.month + 1, 1);

        final query =
            await _firestore
                .collection('echeances')
                .where('bailleurUid', isEqualTo: bailleurUid)
                .where('statut', isEqualTo: 'Payé')
                .where(
                  'datePaiement',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(targetDate),
                )
                .where(
                  'datePaiement',
                  isLessThan: Timestamp.fromDate(nextMonth),
                )
                .get();

        double revenus = 0;
        for (final doc in query.docs) {
          revenus += (doc.data()['montant'] as num?)?.toDouble() ?? 0;
        }

        evolution.add({
          'mois': targetDate.month,
          'annee': targetDate.year,
          'revenus': revenus,
          'date': targetDate.toIso8601String(),
        });
      }

      return evolution;
    } catch (e) {
      AppLogger.error('Erreur évolution revenus: $e', 'AnalyticsService');
      return [];
    }
  }

  /// Récupère le top des propriétés par rentabilité
  List<Map<String, dynamic>> _getTopProprietes(
    Map<String, Map<String, dynamic>> proprietes,
    bool plusRentables,
  ) {
    final sorted =
        proprietes.entries.map((entry) {
          return {
            'nom': entry.key,
            'revenus': entry.value['revenus'] as double,
            'loyerMensuel': entry.value['loyerMensuel'] as double,
            'paiements': entry.value['paiements'] as int,
          };
        }).toList();

    sorted.sort((a, b) {
      final comparison = (b['revenus'] as double).compareTo(
        a['revenus'] as double,
      );
      return plusRentables ? comparison : -comparison;
    });

    return sorted.take(5).toList();
  }

  /// Génère un rapport financier PDF (données structurées)
  Future<Map<String, dynamic>> generateFinancialReport({
    required String bailleurUid,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      // Récupérer tous les paiements dans la période
      final paiementsQuery =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where(
                'datePaiement',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startDate),
              )
              .where(
                'datePaiement',
                isLessThanOrEqualTo: Timestamp.fromDate(endDate),
              )
              .get();

      double totalRevenus = 0;
      final paiementsDetails = <Map<String, dynamic>>[];

      for (final doc in paiementsQuery.docs) {
        final data = doc.data();
        final montant = (data['montant'] as num?)?.toDouble() ?? 0;
        totalRevenus += montant;

        paiementsDetails.add({
          'date': (data['datePaiement'] as Timestamp).toDate(),
          'montant': montant,
          'bailId': data['bailId'],
          'statut': data['statut'],
        });
      }

      return {
        'periode': {'debut': startDate, 'fin': endDate},
        'resume': {
          'totalRevenus': totalRevenus,
          'nombrePaiements': paiementsDetails.length,
          'revenuMoyen':
              paiementsDetails.isNotEmpty
                  ? totalRevenus / paiementsDetails.length
                  : 0,
        },
        'details': paiementsDetails,
        'genereLe': DateTime.now(),
      };
    } catch (e) {
      AppLogger.error('Erreur génération rapport: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Statistiques pour locataires
  Future<Map<String, dynamic>> getLocataireStats(String locataireUid) async {
    try {
      // Récupérer les baux du locataire
      final bauxQuery =
          await _firestore
              .collection('baux')
              .where('locataireUid', isEqualTo: locataireUid)
              .get();

      double totalPaye = 0;
      int paiementsEffectues = 0;
      int paiementsEnRetard = 0;
      final historiquePaiements = <Map<String, dynamic>>[];

      for (final bailDoc in bauxQuery.docs) {
        final echeancesQuery =
            await _firestore
                .collection('echeances')
                .where('bailId', isEqualTo: bailDoc.id)
                .orderBy('dateEcheance', descending: true)
                .get();

        for (final echeanceDoc in echeancesQuery.docs) {
          final data = echeanceDoc.data();
          final montant = (data['montant'] as num?)?.toDouble() ?? 0;
          final statut = data['statut'] as String?;
          final dateEcheance = (data['dateEcheance'] as Timestamp).toDate();

          if (statut == 'Payé') {
            totalPaye += montant;
            paiementsEffectues++;
          } else if (statut == 'En attente' &&
              dateEcheance.isBefore(DateTime.now())) {
            paiementsEnRetard++;
          }

          historiquePaiements.add({
            'date': dateEcheance,
            'montant': montant,
            'statut': statut,
            'bailId': bailDoc.id,
          });
        }
      }

      return {
        'totalPaye': totalPaye,
        'paiementsEffectues': paiementsEffectues,
        'paiementsEnRetard': paiementsEnRetard,
        'moyennePaiement':
            paiementsEffectues > 0 ? totalPaye / paiementsEffectues : 0,
        'historique': historiquePaiements.take(10).toList(),
      };
    } catch (e) {
      AppLogger.error('Erreur stats locataire: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Récupère l'évolution des revenus sur N mois (méthode publique)
  Future<List<Map<String, dynamic>>> getRevenueEvolution(
    String bailleurUid,
    int nombreMois,
  ) async {
    return await _getEvolutionRevenus(bailleurUid, nombreMois);
  }

  /// Méthode publique pour les rapports de paiements détaillés
  Future<Map<String, dynamic>> getDetailedPaymentReport(String bailleurUid) async {
    try {
      final now = DateTime.now();
      
      // Récupérer tous les paiements
      final paiementsQuery = await _firestore
          .collection('echeances')
          .where('bailleurUid', isEqualTo: bailleurUid)
          .get();

      int totalPaiements = 0;
      double totalMontantPaye = 0;
      int paiementsEnRetard = 0;
      double montantEnRetard = 0;

      for (final doc in paiementsQuery.docs) {
        final data = doc.data();
        final statut = data['statut'] as String?;
        final montant = (data['montant'] as num?)?.toDouble() ?? 0;
        final dateEcheance = data['dateEcheance'] as Timestamp?;

        if (statut == 'Payé') {
          totalPaiements++;
          totalMontantPaye += montant;
        } else if (statut == 'En retard' || 
                  (statut == 'En attente' && dateEcheance != null && 
                   dateEcheance.toDate().isBefore(now))) {
          paiementsEnRetard++;
          montantEnRetard += montant;
        }
      }

      return {
        'totalPaiements': totalPaiements,
        'totalMontantPaye': totalMontantPaye,
        'paiementsEnRetard': paiementsEnRetard,
        'montantEnRetard': montantEnRetard,
      };
    } catch (e) {
      AppLogger.error('Erreur rapport paiements: $e', 'AnalyticsService');
      return {};
    }
  }

  /// Prédit les revenus mensuels basés sur les propriétés occupées
  Future<double> predictMonthlyRevenue(String bailleurUid) async {
    try {
      final proprietesQuery = await _firestore
          .collection('biens_immobiliers')
          .where('bailleurUid', isEqualTo: bailleurUid)
          .where('statut', isEqualTo: 'loue')
          .get();

      double revenuMensuel = 0;
      for (final doc in proprietesQuery.docs) {
        final data = doc.data();
        revenuMensuel += (data['prix'] as num?)?.toDouble() ?? 0;
      }

      return revenuMensuel;
    } catch (e) {
      AppLogger.error('Erreur prédiction revenus: $e', 'AnalyticsService');
      return 0;
    }
  }

  /// Calcule les prévisions de revenus
  Future<Map<String, dynamic>> getRevenuePredictions(String bailleurUid) async {
    try {
      // Récupérer les propriétés occupées
      final proprietesQuery =
          await _firestore
              .collection('biens_immobiliers')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where('statut', isEqualTo: 'occupé')
              .get();

      double revenuMensuelPotentiel = 0;
      for (final doc in proprietesQuery.docs) {
        final data = doc.data();
        revenuMensuelPotentiel += (data['loyer'] as num?)?.toDouble() ?? 0;
      }

      // Calcul des prévisions sur 12 mois
      final previsions = <Map<String, dynamic>>[];
      final now = DateTime.now();

      for (int i = 1; i <= 12; i++) {
        final targetDate = DateTime(now.year, now.month + i, 1);
        previsions.add({
          'mois': targetDate.month,
          'annee': targetDate.year,
          'revenuPrevu': revenuMensuelPotentiel,
          'date': targetDate.toIso8601String(),
        });
      }

      return {
        'revenuMensuelPotentiel': revenuMensuelPotentiel,
        'revenuAnnuelPotentiel': revenuMensuelPotentiel * 12,
        'previsions': previsions,
      };
    } catch (e) {
      AppLogger.error('Erreur prévisions: $e', 'AnalyticsService');
      return {};
    }
  }
}
