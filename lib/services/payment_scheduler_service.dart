// lib/services/payment_scheduler_service.dart

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/app_logger.dart';
import 'enhanced_notification_service.dart';

class PaymentSchedulerService {
  static final PaymentSchedulerService _instance =
      PaymentSchedulerService._internal();
  factory PaymentSchedulerService() => _instance;
  PaymentSchedulerService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final EnhancedNotificationService _notificationService =
      EnhancedNotificationService();

  Timer? _schedulerTimer;
  bool _isRunning = false;

  /// Démarre le service de gestion automatique des échéances
  Future<void> start() async {
    if (_isRunning) return;

    _isRunning = true;
    AppLogger.info(
      'Démarrage du service d\'échéances automatiques',
      'PaymentSchedulerService',
    );

    // Exécuter immédiatement puis toutes les heures
    await _processPaymentSchedules();
    _schedulerTimer = Timer.periodic(const Duration(hours: 1), (timer) {
      _processPaymentSchedules();
    });
  }

  /// Arrête le service
  void stop() {
    _schedulerTimer?.cancel();
    _isRunning = false;
    AppLogger.info('Arrêt du service d\'échéances', 'PaymentSchedulerService');
  }

  /// Traite toutes les échéances automatiques
  Future<void> _processPaymentSchedules() async {
    try {
      await Future.wait([
        _sendPaymentReminders(),
        _markOverduePayments(),
        _generateMonthlyReports(),
        _updatePaymentStatuses(),
      ]);
    } catch (e) {
      AppLogger.error(
        'Erreur traitement échéances: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Envoie des rappels de paiement automatiques
  Future<void> _sendPaymentReminders() async {
    try {
      final now = DateTime.now();

      // Rappels à 7 jours
      await _sendRemindersForDays(7, 'Rappel: Échéance dans 7 jours');

      // Rappels à 3 jours
      await _sendRemindersForDays(3, 'Urgent: Échéance dans 3 jours');

      // Rappels à 1 jour
      await _sendRemindersForDays(1, '⚠️ Urgent: Échéance demain');

      // Rappels jour J
      await _sendRemindersForDays(0, '🚨 URGENT: Échéance aujourd\'hui');

      AppLogger.info('Rappels de paiement envoyés', 'PaymentSchedulerService');
    } catch (e) {
      AppLogger.error('Erreur envoi rappels: $e', 'PaymentSchedulerService');
    }
  }

  /// Envoie des rappels pour un nombre de jours donné
  Future<void> _sendRemindersForDays(
    int daysFromNow,
    String urgencyMessage,
  ) async {
    try {
      final targetDate = DateTime.now().add(Duration(days: daysFromNow));
      final startOfDay = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
      );
      final endOfDay = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        23,
        59,
        59,
      );

      final query =
          await _firestore
              .collection('echeances')
              .where('statut', isEqualTo: 'En attente')
              .where(
                'dateEcheance',
                isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
              )
              .where(
                'dateEcheance',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfDay),
              )
              .get();

      for (final doc in query.docs) {
        final data = doc.data();
        final bailId = data['bailId'] as String?;
        final montant = (data['montant'] as num?)?.toDouble() ?? 0;

        if (bailId == null) continue;

        // Récupérer les détails du bail
        final bailDoc = await _firestore.collection('baux').doc(bailId).get();
        if (!bailDoc.exists) continue;

        final bailData = bailDoc.data() as Map<String, dynamic>;
        final locataireUid = bailData['locataireUid'] as String?;
        final bienId = bailData['bienImmobilierId'] as String?;

        if (locataireUid == null || bienId == null) continue;

        // Récupérer le titre de la propriété
        final bienDoc =
            await _firestore.collection('biens_immobiliers').doc(bienId).get();
        if (!bienDoc.exists) continue;

        final bienData = bienDoc.data() as Map<String, dynamic>;
        final titre = bienData['titre'] as String? ?? 'Propriété';

        // Vérifier si un rappel n'a pas déjà été envoyé aujourd'hui
        final reminderKey = '${doc.id}_${daysFromNow}_${DateTime.now().day}';
        final reminderDoc =
            await _firestore
                .collection('payment_reminders')
                .doc(reminderKey)
                .get();

        if (!reminderDoc.exists) {
          // Envoyer la notification
          await _notificationService.sendPaymentReminder(
            userId: locataireUid,
            propertyTitle: titre,
            amount: montant,
            dueDate: targetDate,
          );

          // Marquer comme envoyé
          await _firestore
              .collection('payment_reminders')
              .doc(reminderKey)
              .set({
                'echeanceId': doc.id,
                'locataireUid': locataireUid,
                'daysFromDue': daysFromNow,
                'sentAt': Timestamp.now(),
                'message': urgencyMessage,
              });
        }
      }
    } catch (e) {
      AppLogger.error(
        'Erreur rappels $daysFromNow jours: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Marque les paiements en retard
  Future<void> _markOverduePayments() async {
    try {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));

      final query =
          await _firestore
              .collection('echeances')
              .where('statut', isEqualTo: 'En attente')
              .where('dateEcheance', isLessThan: Timestamp.fromDate(yesterday))
              .get();

      final batch = _firestore.batch();

      for (final doc in query.docs) {
        batch.update(doc.reference, {
          'statut': 'En retard',
          'markedOverdueAt': Timestamp.now(),
        });

        // Envoyer notification de retard
        final data = doc.data();
        final bailId = data['bailId'] as String?;

        if (bailId != null) {
          await _sendOverdueNotification(doc.id, bailId, data);
        }
      }

      await batch.commit();
      AppLogger.info(
        '${query.docs.length} paiements marqués en retard',
        'PaymentSchedulerService',
      );
    } catch (e) {
      AppLogger.error('Erreur marquage retards: $e', 'PaymentSchedulerService');
    }
  }

  /// Envoie une notification de retard de paiement
  Future<void> _sendOverdueNotification(
    String echeanceId,
    String bailId,
    Map<String, dynamic> echeanceData,
  ) async {
    try {
      final bailDoc = await _firestore.collection('baux').doc(bailId).get();
      if (!bailDoc.exists) return;

      final bailData = bailDoc.data() as Map<String, dynamic>;
      final locataireUid = bailData['locataireUid'] as String?;
      final bailleurUid = bailData['bailleurUid'] as String?;
      final bienId = bailData['bienImmobilierId'] as String?;

      if (locataireUid == null || bailleurUid == null || bienId == null) return;

      // Récupérer les détails de la propriété et des utilisateurs
      final futures = await Future.wait([
        _firestore.collection('biens_immobiliers').doc(bienId).get(),
        _firestore.collection('users').doc(locataireUid).get(),
      ]);

      final bienDoc = futures[0];
      final locataireDoc = futures[1];

      if (!bienDoc.exists || !locataireDoc.exists) return;

      final bienData = bienDoc.data() as Map<String, dynamic>;
      final locataireData = locataireDoc.data() as Map<String, dynamic>;

      final titre = bienData['titre'] as String? ?? 'Propriété';
      final nomLocataire =
          locataireData['displayName'] as String? ?? 'Locataire';
      final montant = (echeanceData['montant'] as num?)?.toDouble() ?? 0;

      // Notification au locataire
      await _notificationService.sendNotificationToUser(
        userId: locataireUid,
        title: '🚨 Paiement en Retard',
        body: 'Votre loyer de $titre (${montant.toInt()} FCFA) est en retard',
        data: {
          'type': 'overdue_payment',
          'echeanceId': echeanceId,
          'bailId': bailId,
          'amount': montant.toString(),
        },
      );

      // Notification au bailleur
      await _notificationService.sendNotificationToUser(
        userId: bailleurUid,
        title: '⚠️ Retard de Paiement',
        body:
            '$nomLocataire est en retard pour $titre (${montant.toInt()} FCFA)',
        data: {
          'type': 'tenant_overdue',
          'echeanceId': echeanceId,
          'bailId': bailId,
          'tenantUid': locataireUid,
          'amount': montant.toString(),
        },
      );
    } catch (e) {
      AppLogger.error(
        'Erreur notification retard: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Génère des rapports mensuels automatiques
  Future<void> _generateMonthlyReports() async {
    try {
      final now = DateTime.now();

      // Vérifier si on est le 1er du mois
      if (now.day != 1) return;

      // Récupérer tous les bailleurs
      final bailleursQuery =
          await _firestore
              .collection('users')
              .where('role', isEqualTo: 'bailleur')
              .get();

      for (final bailleurDoc in bailleursQuery.docs) {
        await _generateBailleurMonthlyReport(bailleurDoc.id, now);
      }

      AppLogger.info('Rapports mensuels générés', 'PaymentSchedulerService');
    } catch (e) {
      AppLogger.error(
        'Erreur génération rapports: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Génère un rapport mensuel pour un bailleur
  Future<void> _generateBailleurMonthlyReport(
    String bailleurUid,
    DateTime reportDate,
  ) async {
    try {
      final lastMonth = DateTime(reportDate.year, reportDate.month - 1, 1);
      final endLastMonth = DateTime(reportDate.year, reportDate.month, 0);

      // Calculer les statistiques du mois précédent
      final paiementsQuery =
          await _firestore
              .collection('echeances')
              .where('bailleurUid', isEqualTo: bailleurUid)
              .where(
                'datePaiement',
                isGreaterThanOrEqualTo: Timestamp.fromDate(lastMonth),
              )
              .where(
                'datePaiement',
                isLessThanOrEqualTo: Timestamp.fromDate(endLastMonth),
              )
              .where('statut', isEqualTo: 'Payé')
              .get();

      double totalRevenus = 0;
      for (final doc in paiementsQuery.docs) {
        totalRevenus += (doc.data()['montant'] as num?)?.toDouble() ?? 0;
      }

      // Sauvegarder le rapport
      await _firestore.collection('monthly_reports').add({
        'bailleurUid': bailleurUid,
        'mois': lastMonth.month,
        'annee': lastMonth.year,
        'totalRevenus': totalRevenus,
        'nombrePaiements': paiementsQuery.docs.length,
        'genereLe': Timestamp.now(),
      });

      // Envoyer notification au bailleur
      await _notificationService.sendNotificationToUser(
        userId: bailleurUid,
        title: '📊 Rapport Mensuel Disponible',
        body:
            'Votre rapport de ${_getMonthName(lastMonth.month)} est prêt: ${totalRevenus.toInt()} FCFA',
        data: {
          'type': 'monthly_report',
          'month': lastMonth.month.toString(),
          'year': lastMonth.year.toString(),
          'revenue': totalRevenus.toString(),
        },
      );
    } catch (e) {
      AppLogger.error('Erreur rapport bailleur: $e', 'PaymentSchedulerService');
    }
  }

  /// Met à jour automatiquement les statuts de paiement
  Future<void> _updatePaymentStatuses() async {
    try {
      // Passer les paiements "En retard" à "Très en retard" après 30 jours
      final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));

      final veryOverdueQuery =
          await _firestore
              .collection('echeances')
              .where('statut', isEqualTo: 'En retard')
              .where(
                'dateEcheance',
                isLessThan: Timestamp.fromDate(thirtyDaysAgo),
              )
              .get();

      final batch = _firestore.batch();

      for (final doc in veryOverdueQuery.docs) {
        batch.update(doc.reference, {
          'statut': 'Très en retard',
          'markedVeryOverdueAt': Timestamp.now(),
        });
      }

      await batch.commit();

      if (veryOverdueQuery.docs.isNotEmpty) {
        AppLogger.info(
          '${veryOverdueQuery.docs.length} paiements marqués très en retard',
          'PaymentSchedulerService',
        );
      }
    } catch (e) {
      AppLogger.error(
        'Erreur mise à jour statuts: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Traite manuellement les échéances (pour debug)
  Future<void> processNow() async {
    AppLogger.info(
      'Traitement manuel des échéances',
      'PaymentSchedulerService',
    );
    await _processPaymentSchedules();
  }

  /// Planifie des rappels personnalisés
  Future<void> scheduleCustomReminder({
    required String echeanceId,
    required DateTime reminderDate,
    required String message,
  }) async {
    try {
      await _firestore.collection('custom_reminders').add({
        'echeanceId': echeanceId,
        'reminderDate': Timestamp.fromDate(reminderDate),
        'message': message,
        'status': 'scheduled',
        'createdAt': Timestamp.now(),
      });

      AppLogger.info(
        'Rappel personnalisé planifié: $echeanceId',
        'PaymentSchedulerService',
      );
    } catch (e) {
      AppLogger.error(
        'Erreur rappel personnalisé: $e',
        'PaymentSchedulerService',
      );
    }
  }

  /// Récupère les statistiques du scheduler
  Future<Map<String, dynamic>> getSchedulerStats() async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Compter les rappels envoyés aujourd'hui
      final remindersToday =
          await _firestore
              .collection('payment_reminders')
              .where(
                'sentAt',
                isGreaterThanOrEqualTo: Timestamp.fromDate(today),
              )
              .get();

      // Compter les paiements en retard
      final overduePayments =
          await _firestore
              .collection('echeances')
              .where('statut', whereIn: ['En retard', 'Très en retard'])
              .get();

      return {
        'isRunning': _isRunning,
        'rappelsAujourdhui': remindersToday.docs.length,
        'paiementsEnRetard': overduePayments.docs.length,
        'dernierTraitement': Timestamp.now(),
      };
    } catch (e) {
      AppLogger.error('Erreur stats scheduler: $e', 'PaymentSchedulerService');
      return {'isRunning': _isRunning};
    }
  }

  /// Obtient le nom du mois
  String _getMonthName(int month) {
    const months = [
      '',
      'Janvier',
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre',
    ];
    return months[month];
  }

  /// Nettoie les anciens rappels (à exécuter périodiquement)
  Future<void> cleanupOldReminders() async {
    try {
      final oneMonthAgo = DateTime.now().subtract(const Duration(days: 30));

      final oldReminders =
          await _firestore
              .collection('payment_reminders')
              .where('sentAt', isLessThan: Timestamp.fromDate(oneMonthAgo))
              .get();

      final batch = _firestore.batch();
      for (final doc in oldReminders.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      AppLogger.info(
        '${oldReminders.docs.length} anciens rappels nettoyés',
        'PaymentSchedulerService',
      );
    } catch (e) {
      AppLogger.error(
        'Erreur nettoyage rappels: $e',
        'PaymentSchedulerService',
      );
    }
  }
}
