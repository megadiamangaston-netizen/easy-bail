// lib/services/enhanced_notification_service.dart

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import '../utils/app_logger.dart';

class EnhancedNotificationService {
  static final EnhancedNotificationService _instance =
      EnhancedNotificationService._internal();
  factory EnhancedNotificationService() => _instance;
  EnhancedNotificationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  /// Initialise le service de notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Configuration Firebase Messaging
      await _initializeFirebaseMessaging();

      // Configuration notifications locales
      await _initializeLocalNotifications();

      // Configuration des listeners
      _setupNotificationListeners();

      _isInitialized = true;
      AppLogger.info(
        'Service de notifications initialisé',
        'EnhancedNotificationService',
      );
    } catch (e) {
      AppLogger.error(
        'Erreur d\'initialisation des notifications: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Initialise Firebase Messaging
  Future<void> _initializeFirebaseMessaging() async {
    // Demander la permission
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Obtenir le token FCM
      final token = await _messaging.getToken();
      if (token != null) {
        await _saveTokenToFirestore(token);
      }

      // Écouter les changements de token
      _messaging.onTokenRefresh.listen(_saveTokenToFirestore);
    }
  }

  /// Initialise les notifications locales
  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings();

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
  }

  /// Configure les listeners pour les notifications
  void _setupNotificationListeners() {
    // Messages en arrière-plan
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Messages quand l'app est ouverte
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Messages quand l'app est ouverte via notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationOpenedApp);
  }

  /// Sauvegarde le token FCM dans Firestore
  Future<void> _saveTokenToFirestore(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _firestore.collection('users').doc(user.uid).update({
        'fcmToken': token,
        'lastTokenUpdate': Timestamp.now(),
      });
      AppLogger.info('Token FCM sauvegardé', 'EnhancedNotificationService');
    } catch (e) {
      AppLogger.error(
        'Erreur sauvegarde token: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification de rappel d'échéance
  Future<void> sendPaymentReminder({
    required String userId,
    required String propertyTitle,
    required double amount,
    required DateTime dueDate,
  }) async {
    try {
      await sendNotificationToUser(
        userId: userId,
        title: '💰 Rappel de Paiement',
        body:
            'Loyer de $propertyTitle: ${amount.toInt()} FCFA dû le ${_formatDate(dueDate)}',
        data: {
          'type': 'payment_reminder',
          'propertyTitle': propertyTitle,
          'amount': amount.toString(),
          'dueDate': dueDate.toIso8601String(),
        },
      );
    } catch (e) {
      AppLogger.error(
        'Erreur envoi rappel paiement: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification de paiement reçu (pour bailleurs)
  Future<void> sendPaymentReceived({
    required String bailleurId,
    required String tenantName,
    required String propertyTitle,
    required double amount,
  }) async {
    try {
      await sendNotificationToUser(
        userId: bailleurId,
        title: '✅ Paiement Reçu',
        body: '$tenantName a payé ${amount.toInt()} FCFA pour $propertyTitle',
        data: {
          'type': 'payment_received',
          'tenantName': tenantName,
          'propertyTitle': propertyTitle,
          'amount': amount.toString(),
        },
      );
    } catch (e) {
      AppLogger.error(
        'Erreur envoi notification paiement reçu: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification de nouvelle demande de logement
  Future<void> sendNewRentalRequest({
    required String bailleurId,
    required String tenantName,
    required String propertyTitle,
  }) async {
    try {
      await sendNotificationToUser(
        userId: bailleurId,
        title: '🏠 Nouvelle Demande',
        body: '$tenantName souhaite louer $propertyTitle',
        data: {
          'type': 'rental_request',
          'tenantName': tenantName,
          'propertyTitle': propertyTitle,
        },
      );
    } catch (e) {
      AppLogger.error(
        'Erreur envoi notification demande: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification de signalement de problème
  Future<void> sendProblemReport({
    required String bailleurId,
    required String tenantName,
    required String propertyTitle,
    required String problemDescription,
  }) async {
    try {
      await sendNotificationToUser(
        userId: bailleurId,
        title: '⚠️ Problème Signalé',
        body: '$tenantName a signalé un problème dans $propertyTitle',
        data: {
          'type': 'problem_report',
          'tenantName': tenantName,
          'propertyTitle': propertyTitle,
          'description': problemDescription,
        },
      );
    } catch (e) {
      AppLogger.error(
        'Erreur envoi notification problème: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification personnalisée
  Future<void> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      // Récupérer le token FCM de l'utilisateur
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return;

      final userData = userDoc.data() as Map<String, dynamic>;
      final fcmToken = userData['fcmToken'] as String?;

      if (fcmToken == null) {
        AppLogger.warning(
          'Pas de token FCM pour l\'utilisateur $userId',
          'EnhancedNotificationService',
        );
        return;
      }

      // Sauvegarder la notification en base
      await _saveNotificationToFirestore(
        userId: userId,
        title: title,
        body: body,
        data: data,
      );

      // Envoyer via FCM
      await _sendFCMNotification(
        token: fcmToken,
        title: title,
        body: body,
        data: data ?? {},
      );
    } catch (e) {
      AppLogger.error(
        'Erreur envoi notification: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Sauvegarde la notification dans Firestore
  Future<void> _saveNotificationToFirestore({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': title,
        'body': body,
        'data': data ?? {},
        'isRead': false,
        'createdAt': Timestamp.now(),
      });
    } catch (e) {
      AppLogger.error(
        'Erreur sauvegarde notification: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Envoie une notification FCM
  Future<void> _sendFCMNotification({
    required String token,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      const serverKey = 'YOUR_SERVER_KEY'; // À remplacer par votre clé serveur

      final response = await http.post(
        Uri.parse('https://fcm.googleapis.com/fcm/send'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'key=$serverKey',
        },
        body: jsonEncode({
          'to': token,
          'notification': {'title': title, 'body': body, 'sound': 'default'},
          'data': data,
          'priority': 'high',
        }),
      );

      if (response.statusCode == 200) {
        AppLogger.info(
          'Notification FCM envoyée',
          'EnhancedNotificationService',
        );
      } else {
        AppLogger.error(
          'Erreur FCM: ${response.statusCode}',
          'EnhancedNotificationService',
        );
      }
    } catch (e) {
      AppLogger.error('Erreur envoi FCM: $e', 'EnhancedNotificationService');
    }
  }

  /// Programme des rappels automatiques
  Future<void> schedulePaymentReminders() async {
    try {
      // Récupérer les échéances à venir (7 jours)
      final sevenDaysFromNow = DateTime.now().add(const Duration(days: 7));

      final query =
          await _firestore
              .collection('echeances')
              .where('statut', isEqualTo: 'En attente')
              .where(
                'dateEcheance',
                isLessThanOrEqualTo: Timestamp.fromDate(sevenDaysFromNow),
              )
              .where('dateEcheance', isGreaterThanOrEqualTo: Timestamp.now())
              .get();

      for (final doc in query.docs) {
        final data = doc.data();
        final bailId = data['bailId'] as String;

        // Récupérer les détails du bail
        final bailDoc = await _firestore.collection('baux').doc(bailId).get();
        if (!bailDoc.exists) continue;

        final bailData = bailDoc.data() as Map<String, dynamic>;
        final locataireUid = bailData['locataireUid'] as String;
        final montant = (data['montant'] as num).toDouble();
        final dateEcheance = (data['dateEcheance'] as Timestamp).toDate();

        // Récupérer les détails de la propriété
        final bienDoc =
            await _firestore
                .collection('biens_immobiliers')
                .doc(bailData['bienImmobilierId'])
                .get();
        if (!bienDoc.exists) continue;

        final bienData = bienDoc.data() as Map<String, dynamic>;
        final titre = bienData['titre'] as String;

        await sendPaymentReminder(
          userId: locataireUid,
          propertyTitle: titre,
          amount: montant,
          dueDate: dateEcheance,
        );
      }
    } catch (e) {
      AppLogger.error(
        'Erreur programmation rappels: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Marque une notification comme lue
  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
        'readAt': Timestamp.now(),
      });
    } catch (e) {
      AppLogger.error(
        'Erreur marquage lecture: $e',
        'EnhancedNotificationService',
      );
    }
  }

  /// Récupère les notifications d'un utilisateur
  Stream<QuerySnapshot> getUserNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();
  }

  /// Formate une date
  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  /// Gère le tap sur une notification
  void _onNotificationTapped(NotificationResponse response) {
    // Logique de navigation selon le type de notification
    AppLogger.info(
      'Notification tappée: ${response.payload}',
      'EnhancedNotificationService',
    );
  }

  /// Gère les messages en arrière-plan
  static Future<void> _firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    AppLogger.info(
      'Message reçu en arrière-plan: ${message.messageId}',
      'EnhancedNotificationService',
    );
  }

  /// Gère les messages quand l'app est ouverte
  void _handleForegroundMessage(RemoteMessage message) {
    AppLogger.info(
      'Message reçu au premier plan: ${message.messageId}',
      'EnhancedNotificationService',
    );

    // Afficher une notification locale
    _showLocalNotification(message);
  }

  /// Gère l'ouverture de l'app via notification
  void _handleNotificationOpenedApp(RemoteMessage message) {
    AppLogger.info(
      'App ouverte via notification: ${message.messageId}',
      'EnhancedNotificationService',
    );
    // Logique de navigation
  }

  /// Affiche une notification locale
  Future<void> _showLocalNotification(RemoteMessage message) async {
    const androidDetails = AndroidNotificationDetails(
      'ebail_channel',
      'eBail Notifications',
      channelDescription: 'Notifications de l\'application eBail Intelligent',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );

    const iosDetails = DarwinNotificationDetails();

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      message.hashCode,
      message.notification?.title,
      message.notification?.body,
      details,
      payload: jsonEncode(message.data),
    );
  }
}
