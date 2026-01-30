// lib/models/result_wrapper.dart

/// Wrapper générique pour encapsuler les résultats d'opérations avec gestion d'erreurs
sealed class Result<T> {
  const Result();

  /// Résultat de succès
  const factory Result.success(T data) = Success<T>;

  /// Résultat d'erreur
  const factory Result.error(String message, [Exception? exception]) = Error<T>;

  /// Résultat de chargement
  const factory Result.loading([String? message]) = Loading<T>;

  /// Vérifie si le résultat est un succès
  bool get isSuccess => this is Success<T>;

  /// Vérifie si le résultat est une erreur
  bool get isError => this is Error<T>;

  /// Vérifie si le résultat est en chargement
  bool get isLoading => this is Loading<T>;

  /// Récupère les données si succès, null sinon
  T? get data => switch (this) {
    Success<T>(data: final data) => data,
    _ => null,
  };

  /// Récupère le message d'erreur si erreur, null sinon
  String? get errorMessage => switch (this) {
    Error<T>(message: final message) => message,
    _ => null,
  };

  /// Exécute une fonction selon le type de résultat
  R when<R>({
    required R Function(T data) success,
    required R Function(String message, Exception? exception) error,
    required R Function(String? message) loading,
  }) {
    return switch (this) {
      Success<T>(data: final data) => success(data),
      Error<T>(message: final message, exception: final exception) => error(
        message,
        exception,
      ),
      Loading<T>(message: final message) => loading(message),
    };
  }

  /// Transforme les données si succès
  Result<R> map<R>(R Function(T) transform) {
    return switch (this) {
      Success<T>(data: final data) => Result.success(transform(data)),
      Error<T>(message: final message, exception: final exception) =>
        Result.error(message, exception),
      Loading<T>(message: final message) => Result.loading(message),
    };
  }
}

/// Implémentation du résultat de succès
final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Success<T> &&
          runtimeType == other.runtimeType &&
          data == other.data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'Success(data: $data)';
}

/// Implémentation du résultat d'erreur
final class Error<T> extends Result<T> {
  const Error(this.message, [this.exception]);
  final String message;
  final Exception? exception;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Error<T> &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          exception == other.exception;

  @override
  int get hashCode => Object.hash(message, exception);

  @override
  String toString() => 'Error(message: $message, exception: $exception)';
}

/// Implémentation du résultat de chargement
final class Loading<T> extends Result<T> {
  const Loading([this.message]);
  final String? message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Loading<T> &&
          runtimeType == other.runtimeType &&
          message == other.message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'Loading(message: $message)';
}

/// Extensions utilitaires pour Result
extension ResultExtensions<T> on Result<T> {
  /// Exécute une action si le résultat est un succès
  Result<T> onSuccess(void Function(T data) action) {
    if (this is Success<T>) {
      action((this as Success<T>).data);
    }
    return this;
  }

  /// Exécute une action si le résultat est une erreur
  Result<T> onError(
    void Function(String message, Exception? exception) action,
  ) {
    if (this is Error<T>) {
      final error = this as Error<T>;
      action(error.message, error.exception);
    }
    return this;
  }

  /// Retourne une valeur par défaut si erreur ou chargement
  T orElse(T defaultValue) => data ?? defaultValue;
}
