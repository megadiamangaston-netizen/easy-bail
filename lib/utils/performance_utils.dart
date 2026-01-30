// lib/utils/performance_utils.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'app_logger.dart';

class PerformanceUtils {
  static final Map<String, Stopwatch> _timers = {};
  static final List<double> _frameTimes = [];
  static Timer? _memoryMonitor;

  /// Démarre un timer de performance
  static void startTimer(String name) {
    _timers[name] = Stopwatch()..start();
  }

  /// Arrête un timer et log la durée
  static Duration? stopTimer(String name) {
    final timer = _timers[name];
    if (timer != null) {
      timer.stop();
      final duration = timer.elapsed;
      AppLogger.info(
        'Performance [$name]: ${duration.inMilliseconds}ms',
        'Performance',
      );
      _timers.remove(name);
      return duration;
    }
    return null;
  }

  /// Mesure le temps d'exécution d'une fonction
  static Future<T> measureAsync<T>(
    String name,
    Future<T> Function() operation,
  ) async {
    startTimer(name);
    try {
      final result = await operation();
      return result;
    } finally {
      stopTimer(name);
    }
  }

  /// Mesure le temps d'exécution d'une fonction synchrone
  static T measureSync<T>(String name, T Function() operation) {
    startTimer(name);
    try {
      return operation();
    } finally {
      stopTimer(name);
    }
  }

  /// Débounce une fonction pour éviter les appels trop fréquents
  static Timer debounce(Duration delay, VoidCallback callback) {
    Timer? timer;
    return Timer(delay, () {
      timer?.cancel();
      callback();
    });
  }

  /// Throttle une fonction pour limiter la fréquence d'appels
  static Function throttle(Duration delay, Function callback) {
    Timer? timer;
    bool isThrottled = false;

    return (args) {
      if (!isThrottled) {
        callback(args);
        isThrottled = true;
        timer = Timer(delay, () {
          isThrottled = false;
        });
      }
    };
  }

  /// Monitore les performances des frames
  static void startFrameMonitoring() {
    if (!kDebugMode) return;

    SchedulerBinding.instance.addTimingsCallback((timings) {
      for (final timing in timings) {
        final frameTime = timing.totalSpan.inMicroseconds / 1000.0;
        _frameTimes.add(frameTime);

        if (_frameTimes.length > 60) {
          _frameTimes.removeAt(0);
        }

        // Log des frames lentes (> 16.67ms = 60fps)
        if (frameTime > 16.67) {
          AppLogger.warning(
            'Frame lente détectée: ${frameTime.toStringAsFixed(2)}ms',
            'Performance',
          );
        }
      }
    });
  }

  /// Obtient les statistiques de performance des frames
  static Map<String, double> getFrameStats() {
    if (_frameTimes.isEmpty) return {};

    final avgFrameTime =
        _frameTimes.reduce((a, b) => a + b) / _frameTimes.length;
    final maxFrameTime = _frameTimes.reduce((a, b) => a > b ? a : b);
    final minFrameTime = _frameTimes.reduce((a, b) => a < b ? a : b);

    return {
      'avgFrameTime': avgFrameTime,
      'maxFrameTime': maxFrameTime,
      'minFrameTime': minFrameTime,
      'avgFPS': 1000 / avgFrameTime,
      'frameCount': _frameTimes.length.toDouble(),
    };
  }

  /// Démarre le monitoring mémoire
  static void startMemoryMonitoring() {
    if (!kDebugMode) return;

    _memoryMonitor = Timer.periodic(const Duration(seconds: 30), (timer) {
      // Note: Pour le monitoring mémoire réel, vous pourriez utiliser
      // des packages comme process_run ou des APIs natives
      AppLogger.info(
        'Memory check - Active timers: ${_timers.length}',
        'Performance',
      );
    });
  }

  /// Arrête le monitoring mémoire
  static void stopMemoryMonitoring() {
    _memoryMonitor?.cancel();
    _memoryMonitor = null;
  }

  /// Optimise une liste pour la performance
  static List<T> optimizeList<T>(List<T> list, {int? maxItems}) {
    if (maxItems == null || list.length <= maxItems) {
      return list;
    }
    return list.take(maxItems).toList();
  }

  /// Cache simple avec expiration
  static final Map<String, _CacheEntry> _cache = {};

  static T? getCached<T>(String key) {
    final entry = _cache[key];
    if (entry != null && !entry.isExpired) {
      return entry.value as T?;
    }
    _cache.remove(key);
    return null;
  }

  static void setCache<T>(String key, T value, {Duration? expiry}) {
    _cache[key] = _CacheEntry(
      value,
      expiry != null ? DateTime.now().add(expiry) : null,
    );
  }

  static void clearCache() {
    _cache.clear();
  }

  /// Nettoie les ressources de performance
  static void dispose() {
    _timers.clear();
    _frameTimes.clear();
    stopMemoryMonitoring();
    clearCache();
  }
}

class _CacheEntry {
  final dynamic value;
  final DateTime? expiry;

  _CacheEntry(this.value, this.expiry);

  bool get isExpired => expiry != null && DateTime.now().isAfter(expiry!);
}

/// Widget pour mesurer les performances de rendu
class PerformanceWrapper extends StatefulWidget {
  final Widget child;
  final String name;
  final bool enableLogging;

  const PerformanceWrapper({
    Key? key,
    required this.child,
    required this.name,
    this.enableLogging = false,
  }) : super(key: key);

  @override
  State<PerformanceWrapper> createState() => _PerformanceWrapperState();
}

class _PerformanceWrapperState extends State<PerformanceWrapper> {
  @override
  void initState() {
    super.initState();
    if (widget.enableLogging && kDebugMode) {
      PerformanceUtils.startTimer('${widget.name}_build');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enableLogging && kDebugMode) {
      PerformanceUtils.stopTimer('${widget.name}_build');
    }
    return widget.child;
  }
}
