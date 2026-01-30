// lib/utils/error_handler.dart

import 'package:flutter/foundation.dart';
// import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'app_logger.dart';

enum ErrorSeverity { low, medium, high, critical }

class ErrorHandler {
  static final ErrorHandler _instance = ErrorHandler._internal();
  factory ErrorHandler() => _instance;
  ErrorHandler._internal();

  static bool _initialized = false;

  /// Initialise le gestionnaire d'erreurs global
  static Future<void> initialize() async {
    if (_initialized) return;

    // Configuration Crashlytics pour production
    if (!kDebugMode) {
      FlutterError.onError = (FlutterErrorDetails details) {
        // FirebaseCrashlytics.instance.recordFlutterFatalError(details);
        _logError(details.exception, details.stack, ErrorSeverity.high);
      };

      PlatformDispatcher.instance.onError = (error, stack) {
        // FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        _logError(error, stack, ErrorSeverity.critical);
        return true;
      };
    }

    _initialized = true;
    AppLogger.info('Gestionnaire d\'erreurs initialisé', 'ErrorHandler');
  }

  /// Gère une erreur avec contexte et sévérité
  static Future<void> handleError(
    dynamic error, {
    StackTrace? stackTrace,
    ErrorSeverity severity = ErrorSeverity.medium,
    String? context,
    Map<String, dynamic>? metadata,
    bool shouldReport = true,
  }) async {
    try {
      // Log local
      _logError(error, stackTrace, severity, context);

      // Métadonnées enrichies
      final enrichedMetadata = {
        'severity': severity.name,
        'context': context ?? 'unknown',
        'timestamp': DateTime.now().toIso8601String(),
        ...?metadata,
      };

      // Rapport Crashlytics en production
      if (!kDebugMode && shouldReport) {
        // await FirebaseCrashlytics.instance.recordError(
        //   error,
        //   stackTrace,
        //   fatal: severity == ErrorSeverity.critical,
        //   information:
        //       enrichedMetadata.entries
        //           .map((e) => DiagnosticsProperty(e.key, e.value))
        //           .toList(),
        // );
      }

      // Actions selon la sévérité
      await _handleBySeverity(error, severity, context, enrichedMetadata);
    } catch (handlerError) {
      // Failsafe: si le gestionnaire lui-même échoue
      AppLogger.error(
        'Erreur dans ErrorHandler: $handlerError',
        'ErrorHandler',
      );
      if (kDebugMode) {
        print('CRITICAL: ErrorHandler failed: $handlerError');
      }
    }
  }

  /// Actions spécifiques par sévérité
  static Future<void> _handleBySeverity(
    dynamic error,
    ErrorSeverity severity,
    String? context,
    Map<String, dynamic> metadata,
  ) async {
    switch (severity) {
      case ErrorSeverity.low:
        // Log seulement
        break;

      case ErrorSeverity.medium:
        // Log + métriques
        await _recordMetrics(error, context);
        break;

      case ErrorSeverity.high:
        // Log + métriques + notification admin
        await _recordMetrics(error, context);
        await _notifyAdmins(error, context, metadata);
        break;

      case ErrorSeverity.critical:
        // Tout + mesures d'urgence
        await _recordMetrics(error, context);
        await _notifyAdmins(error, context, metadata);
        await _takeCriticalActions(error, context);
        break;
    }
  }

  /// Log standardisé des erreurs
  static void _logError(
    dynamic error,
    StackTrace? stackTrace,
    ErrorSeverity severity, [
    String? context,
  ]) {
    final errorMsg =
        'ERROR [${severity.name.toUpperCase()}]'
        '${context != null ? ' [$context]' : ''}: $error';

    AppLogger.error(errorMsg, 'ErrorHandler');

    if (kDebugMode && stackTrace != null) {
      AppLogger.error('Stack trace: $stackTrace', 'ErrorHandler');
    }
  }

  /// Enregistre des métriques d'erreurs
  static Future<void> _recordMetrics(dynamic error, String? context) async {
    try {
      // Ici vous pourriez intégrer des services comme Firebase Analytics
      // ou des métriques personnalisées
      AppLogger.info(
        'Métrique erreur enregistrée: ${error.runtimeType} in $context',
        'ErrorHandler',
      );
    } catch (e) {
      AppLogger.error('Échec enregistrement métrique: $e', 'ErrorHandler');
    }
  }

  /// Notifie les administrateurs d'erreurs critiques
  static Future<void> _notifyAdmins(
    dynamic error,
    String? context,
    Map<String, dynamic> metadata,
  ) async {
    try {
      // Ici vous pourriez envoyer des notifications push aux admins
      // ou des emails d'alerte
      AppLogger.info('Admins notifiés pour: $error', 'ErrorHandler');
    } catch (e) {
      AppLogger.error('Échec notification admins: $e', 'ErrorHandler');
    }
  }

  /// Actions critiques d'urgence
  static Future<void> _takeCriticalActions(
    dynamic error,
    String? context,
  ) async {
    try {
      // Actions d'urgence comme:
      // - Sauvegarder l'état de l'app
      // - Déclencher des fallbacks
      // - Rediriger vers un mode dégradé
      AppLogger.info(
        'Actions critiques déclenchées pour: $error',
        'ErrorHandler',
      );
    } catch (e) {
      AppLogger.error('Échec actions critiques: $e', 'ErrorHandler');
    }
  }

  /// Wrapper pour les appels Firebase avec gestion d'erreurs
  static Future<T?> safeFirebaseCall<T>(
    Future<T> Function() operation, {
    String? operationName,
    T? fallbackValue,
    ErrorSeverity severity = ErrorSeverity.medium,
  }) async {
    try {
      return await operation();
    } catch (error, stackTrace) {
      await handleError(
        error,
        stackTrace: stackTrace,
        severity: severity,
        context: 'Firebase:${operationName ?? 'unknown'}',
      );
      return fallbackValue;
    }
  }

  /// Wrapper pour les appels API avec gestion d'erreurs
  static Future<T?> safeApiCall<T>(
    Future<T> Function() operation, {
    String? apiName,
    T? fallbackValue,
    ErrorSeverity severity = ErrorSeverity.medium,
    int maxRetries = 3,
  }) async {
    int attempts = 0;

    while (attempts <= maxRetries) {
      try {
        return await operation();
      } catch (error, stackTrace) {
        attempts++;

        if (attempts > maxRetries) {
          await handleError(
            error,
            stackTrace: stackTrace,
            severity: severity,
            context: 'API:${apiName ?? 'unknown'}',
            metadata: {'attempts': attempts},
          );
          return fallbackValue;
        }

        // Délai exponentiel entre les tentatives
        await Future.delayed(Duration(seconds: attempts * 2));
      }
    }

    return fallbackValue;
  }

  /// Wrapper pour les opérations UI avec gestion d'erreurs
  static Future<T?> safeUIOperation<T>(
    Future<T> Function() operation, {
    String? operationName,
    T? fallbackValue,
  }) async {
    try {
      return await operation();
    } catch (error, stackTrace) {
      await handleError(
        error,
        stackTrace: stackTrace,
        severity: ErrorSeverity.low,
        context: 'UI:${operationName ?? 'unknown'}',
      );
      return fallbackValue;
    }
  }

  /// Wrapper synchrone pour les opérations simples
  static T? safeOperation<T>(
    T Function() operation, {
    String? operationName,
    T? fallbackValue,
    ErrorSeverity severity = ErrorSeverity.low,
  }) {
    try {
      return operation();
    } catch (error, stackTrace) {
      handleError(
        error,
        stackTrace: stackTrace,
        severity: severity,
        context: operationName ?? 'SyncOperation',
      );
      return fallbackValue;
    }
  }

  /// Nettoie les ressources (si nécessaire)
  static void dispose() {
    _initialized = false;
    AppLogger.info('ErrorHandler dispose', 'ErrorHandler');
  }
}
