import 'dart:async';
import 'package:ztar/ui/widgets/error_flashcard.dart';

/// Functional domains across the Ztar PWA.
enum ErrorDomain {
  auth,
  network,
  ledger,
  notes,
  storage,
  general,
}

/// Typed application exception carrying a clean, user-safe message
/// and domain classification.
class DomainException implements Exception {
  final ErrorDomain domain;
  final String title;
  final String userMessage;
  final bool isWarning;
  final Object? cause;

  const DomainException({
    required this.domain,
    required this.title,
    required this.userMessage,
    this.isWarning = false,
    this.cause,
  });

  factory DomainException.auth(
    String message, {
    String title = 'AUTH ERROR',
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.auth,
      title: title,
      userMessage: message,
      cause: cause,
    );
  }

  factory DomainException.network(
    String message, {
    String title = 'NETWORK ERROR',
    bool isWarning = false,
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.network,
      title: title,
      userMessage: message,
      isWarning: isWarning,
      cause: cause,
    );
  }

  factory DomainException.ledger(
    String message, {
    String title = 'LEDGER ERROR',
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.ledger,
      title: title,
      userMessage: message,
      cause: cause,
    );
  }

  factory DomainException.notes(
    String message, {
    String title = 'NOTES ERROR',
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.notes,
      title: title,
      userMessage: message,
      cause: cause,
    );
  }

  factory DomainException.storage(
    String message, {
    String title = 'STORAGE ERROR',
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.storage,
      title: title,
      userMessage: message,
      cause: cause,
    );
  }

  factory DomainException.generic({
    String message = 'Something went wrong. Please try again.',
    String title = 'SYSTEM ERROR',
    Object? cause,
  }) {
    return DomainException(
      domain: ErrorDomain.general,
      title: title,
      userMessage: message,
      cause: cause,
    );
  }

  /// Normalizes any thrown error into a [DomainException], guaranteeing raw
  /// stack traces or browser interop strings never leak into the UI.
  static DomainException from(
    Object error, {
    ErrorDomain fallbackDomain = ErrorDomain.general,
    String? genericMessage,
  }) {
    if (error is DomainException) return error;

    if (error is TimeoutException) {
      return DomainException.network(
        'Server took too long to respond. Try again.',
        title: 'TIMEOUT',
        cause: error,
      );
    }

    if (error is FormatException) {
      return DomainException(
        domain: fallbackDomain,
        title: 'DATA ERROR',
        userMessage: 'Received malformed data from server.',
        cause: error,
      );
    }

    final raw = error.toString().toLowerCase();
    if (raw.contains('failed to fetch') ||
        raw.contains('clientexception') ||
        raw.contains('socketexception') ||
        raw.contains('networkerror') ||
        raw.contains('xmlhttprequest')) {
      return DomainException.network(
        'Unable to reach server. Check your connection.',
        title: 'OFFLINE',
        cause: error,
      );
    }

    return DomainException(
      domain: fallbackDomain,
      title: _defaultTitleFor(fallbackDomain),
      userMessage: genericMessage ?? 'Something went wrong. Please try again.',
      cause: error,
    );
  }

  static String _defaultTitleFor(ErrorDomain domain) {
    switch (domain) {
      case ErrorDomain.auth:
        return 'AUTH ERROR';
      case ErrorDomain.network:
        return 'NETWORK ERROR';
      case ErrorDomain.ledger:
        return 'LEDGER ERROR';
      case ErrorDomain.notes:
        return 'NOTES ERROR';
      case ErrorDomain.storage:
        return 'STORAGE ERROR';
      case ErrorDomain.general:
        return 'ERROR';
    }
  }

  @override
  String toString() => 'DomainException($domain): $userMessage';
}

/// Converts any caught error into a domain-classified flashcard notification.
void presentDomainError(
  Object error, {
  ErrorDomain fallbackDomain = ErrorDomain.general,
  String? genericMessage,
}) {
  final resolved = DomainException.from(
    error,
    fallbackDomain: fallbackDomain,
    genericMessage: genericMessage,
  );

  if (resolved.isWarning) {
    ErrorFlashcard.warning(resolved.userMessage, title: resolved.title);
  } else {
    ErrorFlashcard.error(resolved.userMessage, title: resolved.title);
  }
}
