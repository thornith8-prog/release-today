import '../models/models.dart';

class SetNewPasswordValidationErrors {
  const SetNewPasswordValidationErrors({
    this.currentPassword,
    this.newPassword,
    this.confirmPassword,
  });

  final String? currentPassword;
  final String? newPassword;
  final String? confirmPassword;

  bool get hasErrors =>
      currentPassword != null || newPassword != null || confirmPassword != null;
}

class PasswordStrengthInfo {
  const PasswordStrengthInfo({
    required this.score,
    required this.minLength,
    required this.hasMixedCase,
    required this.hasNumber,
    required this.hasSymbol,
    required this.differsFromCurrent,
  });

  final int score; // 0..4
  final bool minLength;
  final bool hasMixedCase;
  final bool hasNumber;
  final bool hasSymbol;
  final bool differsFromCurrent;
}

String _collectErrorSignals(Object? body) {
  if (body is String) return body.toUpperCase();
  final map = asMap(body);
  if (map == null) return '';

  final parts = <String>[];
  for (final key in const [
    'code',
    'error',
    'error_code',
    'detail',
    'message',
    'status',
  ]) {
    final val = map[key];
    if (val is String) {
      parts.add(val);
    } else if (val is Map) {
      final nested = asMap(val);
      if (nested != null) {
        for (final nk in const [
          'code',
          'error',
          'error_code',
          'detail',
          'message',
        ]) {
          if (nested[nk] is String) parts.add(nested[nk] as String);
        }
      }
    } else if (val is List) {
      for (final item in val) {
        final nested = asMap(item);
        if (nested != null) {
          for (final nk in const ['msg', 'message', 'detail', 'error']) {
            if (nested[nk] is String) parts.add(nested[nk] as String);
          }
        }
      }
    }
  }
  final data = asMap(map['data']);
  if (data != null) {
    for (final key in const ['code', 'error', 'error_code', 'detail', 'message']) {
      if (data[key] is String) parts.add(data[key] as String);
    }
  }
  return parts.join(' ').toUpperCase();
}

bool isKeycloakNotConfiguredMessage(String message) {
  final upper = message.trim().toUpperCase();
  if (upper.isEmpty) return false;
  return (upper.contains('KEYCLOAK') && upper.contains('NOT CONFIGURED')) ||
      upper.contains('KEYCLOAK_NOT_CONFIGURED') ||
      upper.contains('KEYCLOAK AUTHENTICATION IS NOT CONFIGURED') ||
      upper.contains('AUTHENTICATION IS NOT CONFIGURED');
}

bool isKeycloakNotConfiguredResponse(int? status, Object? body) {
  if (status != null && status >= 200 && status < 300) {
    final map = asMap(body);
    final statusStr = (map?['status'] is String)
        ? (map!['status'] as String).toLowerCase()
        : '';
    final codeVal = map?['code'];
    final codeNum = codeVal is num ? codeVal.toInt() : 0;
    if (statusStr != 'error' && codeNum < 400) {
      return false;
    }
  }
  final signals = _collectErrorSignals(body);
  return isKeycloakNotConfiguredMessage(signals);
}

bool isTokenExpiredResponse(int? status, Object? body) {
  if (status != 401) return false;
  final signals = _collectErrorSignals(body);
  if (signals.isEmpty) return true;
  return signals.contains('TOKEN_EXPIRED') ||
      signals.contains('EXPIRED') ||
      signals.contains('UNAUTHORIZED') ||
      signals.contains('INVALID_TOKEN') ||
      signals.contains('NOT AUTHENTICATED');
}

bool isPasswordChangeRequiredResponse(int? status, Object? body) {
  if (status != 403) return false;
  final signals = _collectErrorSignals(body);
  return signals.contains('PASSWORD_CHANGE_REQUIRED') ||
      signals.contains('MUST_CHANGE_PASSWORD') ||
      signals.contains('PASSWORD CHANGE REQUIRED');
}

bool extractMustChangePassword(Object? payload) {
  final root = asMap(payload);
  if (root == null) return false;
  final data = asMap(root['data']) ?? root;
  final user = asMap(data['user']) ?? asMap(root['user']);

  final candidates = [
    data['must_change_password'],
    data['mustChangePassword'],
    user?['must_change_password'],
    user?['mustChangePassword'],
    root['must_change_password'],
    root['mustChangePassword'],
  ];

  for (final value in candidates) {
    if (value is bool) return value;
  }
  return false;
}

SetNewPasswordValidationErrors validateSetNewPasswordForm({
  required String currentPassword,
  required String newPassword,
  required String confirmPassword,
}) {
  String? currentErr;
  String? newErr;
  String? confirmErr;

  if (currentPassword.isEmpty) {
    currentErr = 'please_enter_temp_password';
  }

  if (newPassword.isEmpty) {
    newErr = 'please_enter_new_password';
  } else if (newPassword.length < 8) {
    newErr = 'password_min_length';
  } else if (newPassword.length > 128) {
    newErr = 'password_max_length';
  } else if (currentPassword.isNotEmpty && newPassword == currentPassword) {
    newErr = 'new_password_must_differ';
  }

  if (confirmPassword.isEmpty) {
    confirmErr = 'please_confirm_password';
  } else if (confirmPassword != newPassword) {
    confirmErr = 'passwords_do_not_match';
  }

  return SetNewPasswordValidationErrors(
    currentPassword: currentErr,
    newPassword: newErr,
    confirmPassword: confirmErr,
  );
}

PasswordStrengthInfo getPasswordStrength(
  String newPassword, [
  String currentPassword = '',
]) {
  final minLength = newPassword.length >= 8;
  final hasMixedCase =
      RegExp(r'[a-z]').hasMatch(newPassword) &&
      RegExp(r'[A-Z]').hasMatch(newPassword);
  final hasNumber = RegExp(r'\d').hasMatch(newPassword);
  final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(newPassword);
  final differsFromCurrent =
      newPassword.isNotEmpty &&
      (currentPassword.isEmpty || newPassword != currentPassword);

  if (newPassword.isEmpty) {
    return const PasswordStrengthInfo(
      score: 0,
      minLength: false,
      hasMixedCase: false,
      hasNumber: false,
      hasSymbol: false,
      differsFromCurrent: false,
    );
  }

  var points = 0;
  if (minLength) points += 1;
  if (hasMixedCase) points += 1;
  if (hasNumber) points += 1;
  if (hasSymbol || newPassword.length >= 12) points += 1;

  return PasswordStrengthInfo(
    score: points.clamp(1, 4),
    minLength: minLength,
    hasMixedCase: hasMixedCase,
    hasNumber: hasNumber,
    hasSymbol: hasSymbol,
    differsFromCurrent: differsFromCurrent,
  );
}
