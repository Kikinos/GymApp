import '../constants/app_strings.dart';

/// Překlad technických chybových hlášek autentizace na české věty pro uživatele.
///
/// Supabase vrací anglické zprávy a síťové výpadky balí do `AuthException`
/// s textem typu `ClientException with SocketException: Failed host lookup`.
/// Takovou hlášku nemá smysl ukazovat uživateli — tahle funkce z ní udělá
/// srozumitelnou větu a technický detail nechá jen do logu.
String czechAuthMessage(String rawMessage, {int? statusCode}) {
  final message = rawMessage.toLowerCase();

  if (isNetworkErrorMessage(rawMessage)) {
    return AppStrings.errorNoConnection;
  }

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

  if (message.contains('password should be') ||
      message.contains('password is too short') ||
      message.contains('weak_password')) {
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
