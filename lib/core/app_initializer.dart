// lib/core/app_initializer.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/services.dart';
import '../utils/error_handler.dart';
import '../utils/app_logger.dart';

class AppInitializer {
  static bool _initialized = false;

  /// Initialise tous les services de l'application
  static Future<bool> initialize() async {
    if (_initialized) return true;

    try {
      AppLogger.info('Début initialisation application', 'AppInitializer');

      // 1. Initialiser Firebase
      await Firebase.initializeApp();
      AppLogger.info('Firebase initialisé', 'AppInitializer');

      // 2. Initialiser le gestionnaire d'erreurs
      await ErrorHandler.initialize();
      AppLogger.info('ErrorHandler initialisé', 'AppInitializer');

      // 3. Initialiser les services core
      await _initializeCoreServices();
      AppLogger.info('Services core initialisés', 'AppInitializer');

      // 4. Initialiser les services métier
      await _initializeBusinessServices();
      AppLogger.info('Services métier initialisés', 'AppInitializer');

      // 5. Démarrer les services automatiques
      await _startAutomaticServices();
      AppLogger.info('Services automatiques démarrés', 'AppInitializer');

      _initialized = true;
      AppLogger.info('Application entièrement initialisée', 'AppInitializer');
      return true;
    } catch (error, stackTrace) {
      await ErrorHandler.handleError(
        error,
        stackTrace: stackTrace,
        severity: ErrorSeverity.critical,
        context: 'AppInitializer',
      );
      return false;
    }
  }

  /// Initialise les services core (Firebase, etc.)
  static Future<void> _initializeCoreServices() async {
    await ErrorHandler.safeFirebaseCall(() async {
      // Configuration Firebase Messaging
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      // Handler pour les messages en background
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );
    }, operationName: 'Firebase Messaging Setup');
  }

  /// Initialise les services métier
  static Future<void> _initializeBusinessServices() async {
    // Les services singleton s'initialisent automatiquement
    // Mais on peut forcer l'initialisation ici si nécessaire

    await ErrorHandler.safeOperation(() {
      // Créer les instances pour forcer l'initialisation

      AnalyticsService();
      BailManagementService();
      EnhancedNotificationService();
      PaymentSchedulerService();
    }, operationName: 'Business Services Init');
  }

  /// Démarre les services qui doivent fonctionner en continu
  static Future<void> _startAutomaticServices() async {
    await ErrorHandler.safeOperation(() async {
      // Démarrer le scheduler de paiements
      await PaymentSchedulerService().start();

      // Initialiser les notifications
      await EnhancedNotificationService().initialize();
    }, operationName: 'Automatic Services Start');
  }

  /// Handler pour les messages Firebase en arrière-plan
  static Future<void> _firebaseMessagingBackgroundHandler(
    RemoteMessage message,
  ) async {
    await ErrorHandler.handleError(
      'Background message received: ${message.messageId}',
      severity: ErrorSeverity.low,
      context: 'Firebase Background',
    );
  }

  /// Arrête tous les services (cleanup)
  static Future<void> dispose() async {
    if (!_initialized) return;

    try {
      AppLogger.info('Début nettoyage application', 'AppInitializer');

      // Arrêter les services automatiques
      PaymentSchedulerService().stop();

      // Nettoyer le gestionnaire d'erreurs
      ErrorHandler.dispose();

      _initialized = false;
      AppLogger.info('Application nettoyée', 'AppInitializer');
    } catch (error, stackTrace) {
      AppLogger.error('Erreur lors du nettoyage: $error', 'AppInitializer');
    }
  }

  /// Vérifie si l'application est initialisée
  static bool get isInitialized => _initialized;

  /// Redémarre les services si nécessaire
  static Future<bool> restart() async {
    AppLogger.info('Redémarrage des services', 'AppInitializer');
    await dispose();
    return await initialize();
  }
}
