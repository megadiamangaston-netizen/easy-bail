// lib/services/notification_service.dart

import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Service de gestion des notifications (FCM et local)
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Plugin pour les notifications locales
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Callback pour gérer les notifications
  Function(Map<String, dynamic>)? _onNotificationReceived;
  Function(Map<String, dynamic>)? _onNotificationOpened;

  // Logs détaillés pour maintenance
  void _logInfo(String message) {
    print('🔔 [NotificationService] INFO: $message');
  }

  void _logError(String message, [dynamic error]) {
    print('❌ [NotificationService] ERROR: $message');
    if (error != null) {
      print('❌ [NotificationService] ERROR_DETAILS: $error');
    }
  }

  void _logWarning(String message) {
    print('⚠️ [NotificationService] WARNING: $message');
  }

  void _logSuccess(String message) {
    print('✅ [NotificationService] SUCCESS: $message');
  }

  /// Initialiser le service de notification
  Future<void> initialize() async {
    try {
      _logInfo('Début initialisation du service de notification');

      // Demander les permissions
      await _requestPermissions();

      // Configurer les notifications locales
      await _setupLocalNotifications();

      // Configurer les handlers FCM
      await _setupFCMHandlers();

      // Sauvegarder le token FCM
      await _saveFCMToken();

      _logSuccess('Service de notification initialisé avec succès');
    } catch (e, stackTrace) {
      _logError(
        'Erreur lors de l\'initialisation du service de notification',
        e,
      );
      _logError('StackTrace', stackTrace);
      rethrow;
    }
  }

  /// Demander les permissions de notification
  Future<void> _requestPermissions() async {
    try {
      _logInfo('Demande des permissions de notification');

      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      _logInfo('Permissions de notification: ${settings.authorizationStatus}');

      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        _logWarning('Permissions de notification non accordées');
      } else {
        _logSuccess('Permissions de notification accordées');
      }
    } catch (e) {
      _logError('Erreur lors de la demande de permissions', e);
      rethrow;
    }
  }

  /// Configurer les notifications locales
  Future<void> _setupLocalNotifications() async {
    try {
      _logInfo('Configuration des notifications locales');

      // Configuration Android
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // Configuration iOS
      const DarwinInitializationSettings initializationSettingsIOS =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      const InitializationSettings initializationSettings =
          InitializationSettings(
            android: initializationSettingsAndroid,
            iOS: initializationSettingsIOS,
          );

      await _localNotifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Créer le canal de notification pour Android
      await _createNotificationChannel();

      _logSuccess('Notifications locales configurées');
    } catch (e) {
      _logError('Erreur lors de la configuration des notifications locales', e);
      rethrow;
    }
  }

  /// Créer le canal de notification Android
  Future<void> _createNotificationChannel() async {
    try {
      _logInfo('Création du canal de notification Android');

      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'ebail_notifications',
        'eBail Notifications',
        description: 'Notifications de l\'application eBail Intelligent',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);

      _logSuccess('Canal de notification Android créé');
    } catch (e) {
      _logError('Erreur lors de la création du canal de notification', e);
      rethrow;
    }
  }

  /// Configurer les handlers FCM
  Future<void> _setupFCMHandlers() async {
    try {
      _logInfo('Configuration des handlers FCM');

      // Handler pour les notifications en premier plan
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // Handler pour les notifications en arrière-plan
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );

      // Handler pour les notifications ouvertes
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationOpened);

      // Handler pour les notifications initiales
      RemoteMessage? initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _logInfo(
          'Message initial trouvé: ${initialMessage.notification?.title}',
        );
        _handleNotificationOpened(initialMessage);
      }

      _logSuccess('Handlers FCM configurés');
    } catch (e) {
      _logError('Erreur lors de la configuration des handlers FCM', e);
      rethrow;
    }
  }

  /// Sauvegarder le token FCM - CORRIGÉ: utilise 'utilisateurs'
  Future<void> _saveFCMToken() async {
    try {
      _logInfo('Sauvegarde du token FCM');

      String? token = await _messaging.getToken();
      if (token != null) {
        _logInfo('Token FCM obtenu: ${token.substring(0, 20)}...');

        // Sauvegarder dans SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('fcm_token', token);
        _logInfo('Token FCM sauvegardé dans SharedPreferences');

        // Sauvegarder dans Firestore si l'utilisateur est connecté
        User? user = _auth.currentUser;
        if (user != null) {
          await _firestore
              .collection(AppConstants.collectionUsers)
              .doc(user.uid)
              .set({
                'fcmToken': token,
                'lastTokenUpdate': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));

          _logSuccess(
            'Token FCM sauvegardé dans Firestore pour utilisateur: ${user.uid}',
          );
        } else {
          _logWarning(
            'Utilisateur non connecté - token FCM non sauvegardé dans Firestore',
          );
        }
      } else {
        _logError('Impossible d\'obtenir le token FCM');
      }
    } catch (e) {
      _logError('Erreur lors de la sauvegarde du token FCM', e);
      rethrow;
    }
  }

  /// Gérer les notifications en premier plan
  void _handleForegroundMessage(RemoteMessage message) {
    try {
      _logInfo(
        'Notification reçue en premier plan: ${message.notification?.title}',
      );
      _logInfo('Données: ${message.data}');

      // Afficher une notification locale
      _showLocalNotification(message);

      // Appeler le callback si défini
      if (_onNotificationReceived != null) {
        _onNotificationReceived!({
          'title': message.notification?.title,
          'body': message.notification?.body,
          'data': message.data,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        _logInfo('Callback onNotificationReceived appelé');
      }
    } catch (e) {
      _logError(
        'Erreur lors du traitement de la notification en premier plan',
        e,
      );
    }
  }

  /// Gérer les notifications ouvertes
  void _handleNotificationOpened(RemoteMessage message) {
    try {
      _logInfo('Notification ouverte: ${message.notification?.title}');
      _logInfo('Données: ${message.data}');

      // Appeler le callback si défini
      if (_onNotificationOpened != null) {
        _onNotificationOpened!({
          'title': message.notification?.title,
          'body': message.notification?.body,
          'data': message.data,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        _logInfo('Callback onNotificationOpened appelé');
      }
    } catch (e) {
      _logError('Erreur lors du traitement de l\'ouverture de notification', e);
    }
  }

  /// Afficher une notification locale
  Future<void> _showLocalNotification(RemoteMessage message) async {
    try {
      _logInfo('Affichage notification locale: ${message.notification?.title}');

      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'ebail_notifications',
            'eBail Notifications',
            channelDescription:
                'Notifications de l\'application eBail Intelligent',
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
            enableVibration: true,
            playSound: true,
            icon: '@mipmap/ic_launcher',
          );

      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );

      final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
        100000,
      );

      await _localNotifications.show(
        notificationId,
        message.notification?.title ?? 'eBail Intelligent',
        message.notification?.body ?? '',
        platformChannelSpecifics,
        payload: json.encode(message.data),
      );

      _logSuccess('Notification locale affichée avec ID: $notificationId');
    } catch (e) {
      _logError('Erreur lors de l\'affichage de la notification locale', e);
    }
  }

  /// Gérer le tap sur une notification locale
  void _onNotificationTapped(NotificationResponse response) {
    try {
      _logInfo('Notification tapée: ${response.payload}');

      if (response.payload != null) {
        Map<String, dynamic> data = json.decode(response.payload!);
        _handleNotificationOpened(RemoteMessage(data: data));
      }
    } catch (e) {
      _logError('Erreur lors du traitement du tap sur notification', e);
    }
  }

  /// Définir les callbacks
  void setNotificationCallbacks({
    Function(Map<String, dynamic>)? onReceived,
    Function(Map<String, dynamic>)? onOpened,
  }) {
    _logInfo('Configuration des callbacks de notification');
    _onNotificationReceived = onReceived;
    _onNotificationOpened = onOpened;
  }

  /// Créer une notification dans Firestore - NOUVEAU: remplace Cloud Functions
  Future<bool> createNotificationInFirestore({
    required String userId,
    required String title,
    required String body,
    String? imageUrl,
    Map<String, dynamic>? data,
    String type = 'general',
  }) async {
    try {
      _logInfo('Création notification Firestore pour utilisateur: $userId');
      _logInfo('Titre: $title');

      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(userId)
          .collection(AppConstants.collectionNotifications)
          .add({
            'title': title,
            'body': body,
            'imageUrl': imageUrl,
            'data': data ?? {},
            'type': type,
            'isRead': false,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
            'userId': userId,
          });

      _logSuccess('Notification créée dans Firestore');
      return true;
    } catch (e) {
      _logError('Erreur lors de la création de notification Firestore', e);
      return false;
    }
  }

  /// Envoyer une notification à un utilisateur - via Cloud Functions
  Future<bool> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) async {
    try {
      _logInfo('Envoi notification via Cloud Function à utilisateur: $userId');
      final callable = FirebaseFunctions.instance.httpsCallable(
        'sendNotificationToUser',
      );
      final response = await callable.call({
        'userId': userId,
        'notification': {
          'title': title,
          'body': body,
          if (imageUrl != null) 'imageUrl': imageUrl,
        },
        'notificationData': data ?? {},
      });
      final result = response.data;
      final success = result is Map && result['success'] == true;
      if (success) {
        _logSuccess('Notification envoyée (Cloud Function) à: $userId');
      } else {
        _logError('Échec Cloud Function: $result');
      }
      return success;
    } catch (e) {
      _logError('Erreur Cloud Function sendNotificationToUser', e);
      return false;
    }
  }

  /// Marquer une notification comme lue - via Cloud Function
  Future<bool> markNotificationAsRead(String notificationId) async {
    try {
      _logInfo(
        'Marquage notification (Cloud Function) comme lue: $notificationId',
      );
      final callable = FirebaseFunctions.instance.httpsCallable(
        'markNotificationAsRead',
      );
      final response = await callable.call({'notificationId': notificationId});
      final result = response.data;
      final success = result is Map && result['success'] == true;
      if (success) {
        _logSuccess('Notification marquée comme lue (Cloud Function)');
      } else {
        _logError('Échec Cloud Function markNotificationAsRead: $result');
      }
      return success;
    } catch (e) {
      _logError('Erreur Cloud Function markNotificationAsRead', e);
      return false;
    }
  }

  /// Supprimer une notification - via Cloud Function
  Future<bool> deleteNotification(String notificationId) async {
    try {
      _logInfo('Suppression notification (Cloud Function): $notificationId');
      final callable = FirebaseFunctions.instance.httpsCallable(
        'deleteNotification',
      );
      final response = await callable.call({'notificationId': notificationId});
      final result = response.data;
      final success = result is Map && result['success'] == true;
      if (success) {
        _logSuccess('Notification supprimée (Cloud Function)');
      } else {
        _logError('Échec Cloud Function deleteNotification: $result');
      }
      return success;
    } catch (e) {
      _logError('Erreur Cloud Function deleteNotification', e);
      return false;
    }
  }

  /// Stream des notifications en temps réel - CORRIGÉ
  Stream<List<Map<String, dynamic>>> getNotificationsStream({int limit = 50}) {
    User? user = _auth.currentUser;
    if (user == null) {
      _logWarning('Utilisateur non connecté pour stream notifications');
      return Stream.value([]);
    }

    _logInfo('Création stream notifications pour utilisateur: ${user.uid}');

    return _firestore
        .collection(AppConstants.collectionUsers)
        .doc(user.uid)
        .collection(AppConstants.collectionNotifications)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          _logInfo(
            'Stream notifications: ${snapshot.docs.length} notifications',
          );
          return snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .toList();
        });
  }

  /// Obtenir le nombre de notifications non lues - OPTIMISÉ
  Stream<int> getUnreadNotificationsCount() {
    User? user = _auth.currentUser;
    if (user == null) {
      _logWarning('Utilisateur non connecté pour compteur notifications');
      return Stream.value(0);
    }

    _logInfo('Création stream compteur notifications non lues');

    return _firestore
        .collection(AppConstants.collectionUsers)
        .doc(user.uid)
        .collection(AppConstants.collectionNotifications)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
          final count = snapshot.docs.length;
          _logInfo('Notifications non lues: $count');
          return count;
        });
  }

  /// Marquer toutes les notifications comme lues - CORRIGÉ
  Future<bool> markAllNotificationsAsRead() async {
    try {
      _logInfo('Marquage de toutes les notifications comme lues');

      User? user = _auth.currentUser;
      if (user == null) {
        _logError('Utilisateur non connecté');
        return false;
      }

      final notificationsQuery =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .doc(user.uid)
              .collection(AppConstants.collectionNotifications)
              .where('isRead', isEqualTo: false)
              .get();

      if (notificationsQuery.docs.isEmpty) {
        _logInfo('Aucune notification non lue trouvée');
        return true;
      }

      final batch = _firestore.batch();
      int count = 0;

      for (final doc in notificationsQuery.docs) {
        batch.update(doc.reference, {
          'isRead': true,
          'read': true,
          'readAt': FieldValue.serverTimestamp(),
        });
        count++;
      }

      await batch.commit();
      _logSuccess('$count notifications marquées comme lues');
      return true;
    } catch (e) {
      _logError('Erreur lors du marquage de toutes les notifications', e);
      return false;
    }
  }

  /// Supprimer toutes les notifications - CORRIGÉ
  Future<bool> deleteAllNotifications() async {
    try {
      _logInfo('Suppression de toutes les notifications');

      User? user = _auth.currentUser;
      if (user == null) {
        _logError('Utilisateur non connecté');
        return false;
      }

      final notificationsQuery =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .doc(user.uid)
              .collection(AppConstants.collectionNotifications)
              .get();

      if (notificationsQuery.docs.isEmpty) {
        _logInfo('Aucune notification à supprimer');
        return true;
      }

      final batch = _firestore.batch();
      int count = 0;

      for (final doc in notificationsQuery.docs) {
        batch.delete(doc.reference);
        count++;
      }

      await batch.commit();
      _logSuccess('$count notifications supprimées');
      return true;
    } catch (e) {
      _logError('Erreur lors de la suppression de toutes les notifications', e);
      return false;
    }
  }

  /// Obtenir le token FCM actuel
  Future<String?> getFCMToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        _logInfo('Token FCM récupéré: ${token.substring(0, 20)}...');
      } else {
        _logWarning('Token FCM non disponible');
      }
      return token;
    } catch (e) {
      _logError('Erreur lors de la récupération du token FCM', e);
      return null;
    }
  }

  /// Supprimer le token FCM
  Future<void> deleteFCMToken() async {
    try {
      _logInfo('Suppression du token FCM');

      await _messaging.deleteToken();

      // Supprimer du stockage local
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('fcm_token');

      // Supprimer de Firestore
      User? user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection(AppConstants.collectionUsers)
            .doc(user.uid)
            .set({'fcmToken': FieldValue.delete()}, SetOptions(merge: true));
      }

      _logSuccess('Token FCM supprimé');
    } catch (e) {
      _logError('Erreur lors de la suppression du token FCM', e);
    }
  }

  /// Stream des notifications complètes - SIMPLIFIÉ et OPTIMISÉ
  Stream<List<Map<String, dynamic>>> getCompleteNotificationsStream({
    int limit = 50,
  }) {
    User? user = _auth.currentUser;
    if (user == null) {
      _logWarning('Utilisateur non connecté pour stream complet');
      return Stream.value([]);
    }

    _logInfo('Création stream notifications complètes');

    // Utiliser seulement les notifications Firestore pour simplifier
    return getNotificationsStream(limit: limit);
  }
}

/// Handler pour les notifications en arrière-plan
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print(
    '🔔 [BackgroundHandler] Notification reçue en arrière-plan: ${message.notification?.title}',
  );
  print('🔔 [BackgroundHandler] Données: ${message.data}');
}
