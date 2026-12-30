import 'package:gym_log/core/constants/app_strings.dart';

/// Překlad technických chybových hlášek autentizace na české věty
/// pro uživatele.
///
/// Přednost má strojový kód chyby ze Supabase Auth ([code], např.
/// `weak_password`) — je přesný a nezmění se s formulací anglické zprávy.
/// U slabého hesla server posílá i důvody ([weakPasswordReasons]:
/// `length`, `characters`, `pwned`). Starší odpovědi a síťové výpadky kód
/// nemají, ty se rozpoznají podle textu: Supabase je balí do `AuthException`
/// s textem typu `ClientException with SocketException: Failed host lookup`.
String czechAuthMessage(
  String rawMessage, {
  int? statusCode,
  String? code,
  List<String> weakPasswordReasons = const [],
}) {
  final message = rawMessage.toLowerCase();

  if (isNetworkErrorMessage(rawMessage)) {
    return AppStrings.errorNoConnection;
  }

  final byCode = _messageForCode(code, weakPasswordReasons);
  if (byCode != null) return byCode;

  if (message.contains('invalid login credentials') ||
      message.contains('invalid credentials')) {
    return AppStrings.errorInvalidCredentials;
  }

  if (message.contains('email not confirmed') ||
      message.contains('email_not_confirmed')) {
    return AppStrings.errorEmailNotConfirmed;
  }

  if (message.contains('already registered') ||
      message.contains('already been registered') ||
      message.contains('user_already_exists')) {
    return AppStrings.errorEmailTaken;
  }

  if (message.contains('unable to validate email') ||
      message.contains('invalid email') ||
      message.contains('invalid format')) {
    return AppStrings.errorInvalidEmail;
  }

  if (message.contains('email address') && message.contains('is invalid')) {
    return AppStrings.errorEmailRejected;
  }

  if (message.contains('password should contain')) {
    return AppStrings.errorPasswordCharacters;
  }

  if (message.contains('password should be at least') ||
      message.contains('password is too short')) {
    return AppStrings.errorPasswordTooShort;
  }

  if (message.contains('password should be') ||
      message.contains('weak_password') ||
      message.contains('weak password')) {
    return AppStrings.errorWeakPassword;
  }

  if (statusCode == 429 ||
      message.contains('rate limit') ||
      message.contains('too many requests') ||
      message.contains('for security purposes')) {
    return AppStrings.errorTooManyRequests;
  }

  if (statusCode != null && statusCode >= 500) {
    return AppStrings.errorServerUnavailable;
  }

  return AppStrings.errorGeneric;
}

/// Hláška podle kódu chyby Supabase Auth; null = kód neznámý nebo chybí.
String? _messageForCode(String? code, List<String> weakPasswordReasons) {
  switch (code) {
    case 'weak_password':
      if (weakPasswordReasons.contains('length')) {
        return AppStrings.errorPasswordTooShort;
      }
      if (weakPasswordReasons.contains('characters')) {
        return AppStrings.errorPasswordCharacters;
      }
      if (weakPasswordReasons.contains('pwned')) {
        return AppStrings.errorPasswordPwned;
      }
      return AppStrings.errorWeakPassword;
    case 'invalid_credentials':
      return AppStrings.errorInvalidCredentials;
    case 'email_not_confirmed':
      return AppStrings.errorEmailNotConfirmed;
    case 'email_exists':
    case 'user_already_exists':
    case 'identity_already_exists':
      return AppStrings.errorEmailTaken;
    case 'email_address_invalid':
      return AppStrings.errorEmailRejected;
    case 'email_address_not_authorized':
      return AppStrings.errorEmailNotAuthorized;
    case 'signup_disabled':
    case 'email_provider_disabled':
      return AppStrings.errorSignupDisabled;
    case 'user_banned':
      return AppStrings.errorUserBanned;
    case 'over_email_send_rate_limit':
      return AppStrings.errorEmailRateLimit;
    case 'over_request_rate_limit':
      return AppStrings.errorTooManyRequests;
    case 'request_timeout':
    case 'hook_timeout':
    case 'hook_timeout_after_retry':
      return AppStrings.errorServerTimeout;
  }
  return null;
}

/// Rozpozná výpadek sítě podle textu výjimky.
///
/// Pokrývá `SocketException` (bez internetu i neexistující doména),
/// `ClientException` z balíčku http, timeouty a selhání TLS.
bool isNetworkErrorMessage(String rawMessage) {
  final message = rawMessage.toLowerCase();
  return message.contains('socketexception') ||
      message.contains('clientexception') ||
      message.contains('failed host lookup') ||
      message.contains('connection refused') ||
      message.contains('connection closed') ||
      message.contains('connection reset') ||
      message.contains('network is unreachable') ||
      message.contains('handshakeexception') ||
      message.contains('timeoutexception') ||
      message.contains('timed out');
}
