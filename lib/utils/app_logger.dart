// lib/utils/app_logger.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Système de logging professionnel pour l'application eBail Intelligent
class AppLogger {
  static const String _tag = 'eBailIntelligent';

  /// Log d'information
  static void info(String message, [String? tag]) {
    _log('ℹ️', message, tag);
  }

  /// Log de succès
  static void success(String message, [String? tag]) {
    _log('✅', message, tag);
  }

  /// Log d'avertissement
  static void warning(String message, [String? tag]) {
    _log('⚠️', message, tag);
  }

  /// Log d'erreur
  static void error(
    String message, [
    dynamic error,
    StackTrace? stackTrace,
    String? tag,
  ]) {
    final errorMessage = error != null ? '$message: $error' : message;
    _log('❌', errorMessage, tag);

    if (stackTrace != null && kDebugMode) {
      debugPrint('Stack trace: $stackTrace');
    }

    // En production, envoyer à un service de crash reporting
    if (kReleaseMode && error != null) {
      _reportCrash(message, error, stackTrace);
    }
  }

  /// Log de debug (uniquement en mode debug)
  static void debug(String message, [String? tag]) {
    if (kDebugMode) {
      _log('🔍', message, tag);
    }
  }

  /// Log d'opération en cours
  static void loading(String message, [String? tag]) {
    _log('🔄', message, tag);
  }

  /// Log de base
  static void _log(String emoji, String message, String? tag) {
    if (kDebugMode) {
      final timestamp = DateTime.now().toIso8601String();
      final logTag = tag ?? _tag;
      debugPrint('[$timestamp] $emoji [$logTag] $message');
    }
  }

  /// Reporter les crashes en production
  static void _reportCrash(
    String message,
    dynamic error,
    StackTrace? stackTrace,
  ) {
    // TODO: Intégrer avec Firebase Crashlytics ou autre service
    // FirebaseCrashlytics.instance.recordError(error, stackTrace, reason: message);
  }

  /// Log spécialisé pour les services
  static void service(
    String serviceName,
    String operation, {
    bool success = true,
    dynamic error,
  }) {
    if (success) {
      info('$serviceName: $operation completed successfully', 'SERVICE');
    } else {
      AppLogger.error(
        '$serviceName: $operation failed',
        error,
        null,
        'SERVICE',
      );
    }
  }

  /// Log spécialisé pour les requêtes réseau
  static void network(
    String method,
    String url, {
    int? statusCode,
    dynamic error,
  }) {
    if (error != null) {
      AppLogger.error('Network $method $url failed', error, null, 'NETWORK');
    } else {
      info(
        'Network $method $url - Status: ${statusCode ?? 'Unknown'}',
        'NETWORK',
      );
    }
  }

  /// Log spécialisé pour l'IA
  static void ai(
    String operation, {
    String? query,
    int? resultsCount,
    dynamic error,
  }) {
    if (error != null) {
      AppLogger.error('AI $operation failed', error, null, 'AI');
    } else {
      final details = [
        if (query != null) 'Query: "$query"',
        if (resultsCount != null) 'Results: $resultsCount',
      ].join(', ');
      info('AI $operation${details.isNotEmpty ? ' - $details' : ''}', 'AI');
    }
  }

  /// Log spécialisé pour Firestore
  static void firestore(
    String operation,
    String collection, {
    String? docId,
    dynamic error,
  }) {
    if (error != null) {
      AppLogger.error(
        'Firestore $operation on $collection${docId != null ? '/$docId' : ''} failed',
        error,
        null,
        'FIRESTORE',
      );
    } else {
      info(
        'Firestore $operation on $collection${docId != null ? '/$docId' : ''} successful',
        'FIRESTORE',
      );
    }
  }
}

/// Extension pour faciliter l'utilisation du logger dans les classes
extension LoggerExtension on Object {
  void logInfo(String message) =>
      AppLogger.info(message, runtimeType.toString());
  void logSuccess(String message) =>
      AppLogger.success(message, runtimeType.toString());
  void logWarning(String message) =>
      AppLogger.warning(message, runtimeType.toString());
  void logError(String message, [dynamic error, StackTrace? stackTrace]) =>
      AppLogger.error(message, error, stackTrace, runtimeType.toString());
  void logDebug(String message) =>
      AppLogger.debug(message, runtimeType.toString());
  void logLoading(String message) =>
      AppLogger.loading(message, runtimeType.toString());
}
