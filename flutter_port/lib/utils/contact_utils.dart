import '../models/models.dart';

class ContactFieldLimits {
  static const int usernameMin = 1;
  static const int usernameMax = 150;
  static const int emailMax = 255;
  static const int titleMin = 1;
  static const int titleMax = 255;
  static const int messageMin = 10;
  static const int messageMax = 5000;
}

class ContactFormValues {
  final String username;
  final String email;
  final String title;
  final String message;

  const ContactFormValues({
    required this.username,
    required this.email,
    required this.title,
    required this.message,
  });

  ContactFormValues copyWith({
    String? username,
    String? email,
    String? title,
    String? message,
  }) {
    return ContactFormValues(
      username: username ?? this.username,
      email: email ?? this.email,
      title: title ?? this.title,
      message: message ?? this.message,
    );
  }
}

class ContactFieldErrors {
  final String? username;
  final String? email;
  final String? title;
  final String? message;

  const ContactFieldErrors({
    this.username,
    this.email,
    this.title,
    this.message,
  });

  bool get hasAny =>
      username != null || email != null || title != null || message != null;
}

final RegExp _contactEmailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

bool isValidContactEmail(String email) {
  final trimmed = email.trim();
  if (trimmed.isEmpty || trimmed.length > ContactFieldLimits.emailMax) {
    return false;
  }
  return _contactEmailPattern.hasMatch(trimmed);
}

ContactFieldErrors validateContactForm(ContactFormValues values) {
  String? usernameErr;
  String? emailErr;
  String? titleErr;
  String? messageErr;

  final username = values.username.trim();
  final email = values.email.trim();
  final title = values.title.trim();
  final message = values.message.trim();

  if (username.isEmpty) {
    usernameErr = 'please_enter_your_name';
  } else if (username.length > ContactFieldLimits.usernameMax) {
    usernameErr = 'name_max_length';
  }

  if (email.isEmpty) {
    emailErr = 'please_enter_email';
  } else if (!isValidContactEmail(email)) {
    emailErr = 'please_enter_valid_email';
  }

  if (title.isEmpty) {
    titleErr = 'please_enter_subject';
  } else if (title.length > ContactFieldLimits.titleMax) {
    titleErr = 'subject_max_length';
  }

  if (message.isEmpty) {
    messageErr = 'please_enter_a_message';
  } else if (message.length < ContactFieldLimits.messageMin) {
    messageErr = 'message_min_length';
  } else if (message.length > ContactFieldLimits.messageMax) {
    messageErr = 'message_max_length';
  }

  return ContactFieldErrors(
    username: usernameErr,
    email: emailErr,
    title: titleErr,
    message: messageErr,
  );
}

ContactMessageCreatePayload buildContactPayload(ContactFormValues values) {
  return ContactMessageCreatePayload(
    username: values.username.trim(),
    email: values.email.trim(),
    title: values.title.trim(),
    message: values.message.trim(),
  );
}
