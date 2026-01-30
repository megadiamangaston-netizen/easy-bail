import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:cloud_functions/cloud_functions.dart';

class FirebaseNotificationService {
  static final FirebaseNotificationService _instance =
      FirebaseNotificationService._internal();
  factory FirebaseNotificationService() => _instance;
  FirebaseNotificationService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Context global pour afficher les alertes
  static BuildContext? _context;

  static void setContext(BuildContext context) {
    _context = context;
  }

  /// Initialise le service de notifications
  Future<void> initialize() async {
    try {
      // Initialiser les notifications locales d'abord
      await _initializeLocalNotifications();

      // Demander les permissions
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('✅ Permissions de notification accordées');

        // Obtenir le token FCM
        String? token = await _messaging.getToken();
        if (token != null) {
          debugPrint('✅ Token FCM obtenu: ${token.substring(0, 20)}...');
          await _saveTokenToFirestore(token);
        }

        // Écouter les changements de token
        _messaging.onTokenRefresh.listen(_saveTokenToFirestore);

        // Configurer les handlers de messages
        _setupMessageHandlers();
      } else {
        debugPrint('❌ Permissions de notification refusées');
      }
    } catch (e) {
      debugPrint('❌ Erreur lors de l\'initialisation des notifications: $e');
    }
  }

  /// Initialise les notifications locales
  Future<void> _initializeLocalNotifications() async {
    try {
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
      debugPrint('✅ Notifications locales initialisées');
    } catch (e) {
      debugPrint(
        '❌ Erreur lors de la configuration des notifications locales: $e',
      );
    }
  }

  /// Créer le canal de notification Android
  Future<void> _createNotificationChannel() async {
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
  }

  /// Callback pour les notifications tapées
  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Notification tapée: ${response.payload}');
    // Ajouter navigation si nécessaire
  }

  /// Sauvegarde le token FCM dans Firestore
  Future<void> _saveTokenToFirestore(String token) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _firestore.collection('utilisateurs').doc(user.uid).set({
          'fcmToken': token,
          'tokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint('✅ Token FCM sauvegardé: ${token.substring(0, 20)}...');
      }
    } catch (e) {
      debugPrint('❌ Erreur lors de la sauvegarde du token: $e');
    }
  }

  /// Configure les handlers pour les messages
  void _setupMessageHandlers() {
    // Message reçu quand l'app est en foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint(
        '📱 Message reçu en foreground: ${message.notification?.title}',
      );
      _handleMessage(message);
      _showLocalNotification(
        message.notification?.title ?? 'Notification',
        message.notification?.body ?? '',
      );
    });

    // Message reçu quand l'app est en background mais pas fermée
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint(
        '📱 Message ouvert depuis background: ${message.notification?.title}',
      );
      _handleMessage(message);
    });

    // Message reçu quand l'app était fermée
    FirebaseMessaging.instance.getInitialMessage().then((
      RemoteMessage? message,
    ) {
      if (message != null) {
        debugPrint(
          '📱 Message ouvert depuis app fermée: ${message.notification?.title}',
        );
        _handleMessage(message);
      }
    });
  }

  /// Affiche une notification locale
  Future<void> _showLocalNotification(String title, String body) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
            'ebail_notifications',
            'eBail Notifications',
            channelDescription:
                'Notifications de l\'application eBail Intelligent',
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
            icon: '@mipmap/ic_launcher',
          );

      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
      );

      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title,
        body,
        platformChannelSpecifics,
      );
    } catch (e) {
      debugPrint('❌ Erreur affichage notification locale: $e');
    }
  }

  /// Traite les messages reçus
  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type'];
    final title = message.notification?.title ?? 'Nouvelle notification';
    final body = message.notification?.body ?? '';

    // Afficher alerte in-app si l'app est ouverte
    _showInAppAlert(title, body);

    switch (type) {
      case 'tenant_invitation':
        _handleTenantInvitation(data);
        break;
      case 'invitation_response':
        _handleInvitationResponse(data);
        break;
      case 'signalement':
        _handleSignalementNotification(data);
        break;
      case 'tenant_assignment':
        _handleTenantAssignment(data);
        break;
      default:
        debugPrint('Type de notification non géré: $type');
    }
  }

  /// Affiche une alerte in-app
  void _showInAppAlert(String title, String body) {
    if (_context != null) {
      showDialog(
        context: _context!,
        builder:
            (context) => AlertDialog(
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
      );
    }
  }

  void _handleTenantInvitation(Map<String, dynamic> data) {
    debugPrint('🏠 Invitation de locataire reçue: ${data['propertyAddress']}');
  }

  void _handleInvitationResponse(Map<String, dynamic> data) {
    debugPrint('📝 Réponse à l\'invitation reçue: ${data['response']}');
  }

  void _handleSignalementNotification(Map<String, dynamic> data) {
    debugPrint('⚠️ Signalement reçu: ${data['propertyAddress']}');
  }

  void _handleTenantAssignment(Map<String, dynamic> data) {
    debugPrint('🏡 Assignation locataire reçue: ${data['propertyAddress']}');
  }

  /// Envoie une notification à un utilisateur spécifique
  Future<bool> sendNotificationToUser({
    required String userUid,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'sendNotificationToUser',
      );
      final response = await callable.call({
        'userId': userUid,
        'notification': {'title': title, 'body': body},
        'notificationData': data ?? {},
      });
      final result = response.data;
      final success = result is Map && result['success'] == true;
      if (success) {
        debugPrint('✅ Notification envoyée via Cloud Function');
      } else {
        debugPrint('❌ Échec Cloud Function: $result');
      }
      return success;
    } catch (e) {
      debugPrint('❌ Erreur Cloud Function sendNotificationToUser: $e');
      return false;
    }
  }

  /// Legacy FCM HTTP sender (disabled)
  Future<bool> _sendFCMMessage({
    required String token,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    debugPrint(
      '⚠️ Legacy FCM HTTP send is disabled. Use Cloud Functions instead.',
    );
    return false;
  }
}
