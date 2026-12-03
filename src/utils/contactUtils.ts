import type { ContactMessageCreatePayload } from '../types/models';

export const CONTACT_FIELD_LIMITS = {
  usernameMax: 150,
  titleMax: 255,
  messageMin: 10,
  messageMax: 5000,
} as const;

export interface ContactFormValues {
  name: string;
  email: string;
  subject: string;
  message: string;
}

export type ContactFieldErrorKey =
  | 'please_enter_your_name'
  | 'name_max_length'
  | 'please_enter_email'
  | 'please_enter_valid_email'
  | 'please_enter_subject'
  | 'subject_max_length'
  | 'please_enter_a_message'
  | 'message_min_length'
  | 'message_max_length';

export interface ContactFieldErrors {
  name?: ContactFieldErrorKey;
  email?: ContactFieldErrorKey;
  subject?: ContactFieldErrorKey;
  message?: ContactFieldErrorKey;
}

export function isValidContactEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

export function validateContactForm(values: ContactFormValues): ContactFieldErrors {
  const errors: ContactFieldErrors = {};
  const trimmedName = values.name.trim();
  const trimmedEmail = values.email.trim();
  const trimmedSubject = values.subject.trim();
  const trimmedMessage = values.message.trim();

  if (!trimmedName) {
    errors.name = 'please_enter_your_name';
  } else if (trimmedName.length > CONTACT_FIELD_LIMITS.usernameMax) {
    errors.name = 'name_max_length';
  }

  if (!trimmedEmail) {
    errors.email = 'please_enter_email';
  } else if (!isValidContactEmail(trimmedEmail)) {
    errors.email = 'please_enter_valid_email';
  }

  if (!trimmedSubject) {
    errors.subject = 'please_enter_subject';
  } else if (trimmedSubject.length > CONTACT_FIELD_LIMITS.titleMax) {
    errors.subject = 'subject_max_length';
  }

  if (!trimmedMessage) {
    errors.message = 'please_enter_a_message';
  } else if (trimmedMessage.length < CONTACT_FIELD_LIMITS.messageMin) {
    errors.message = 'message_min_length';
  } else if (trimmedMessage.length > CONTACT_FIELD_LIMITS.messageMax) {
    errors.message = 'message_max_length';
  }

  return errors;
}

export function buildContactPayload(values: ContactFormValues): ContactMessageCreatePayload {
  return {
    username: values.name.trim(),
    email: values.email.trim(),
    title: values.subject.trim(),
    message: values.message.trim(),
  };
}
