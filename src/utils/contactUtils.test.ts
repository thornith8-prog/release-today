import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  buildContactPayload,
  CONTACT_FIELD_LIMITS,
  isValidContactEmail,
  validateContactForm,
} from './contactUtils.ts';
import { parseContactMessageResponse } from '../types/models.ts';

describe('contactUtils', () => {
  it('validates all required fields when empty', () => {
    const errors = validateContactForm({
      name: '   ',
      email: '',
      subject: '',
      message: '',
    });
    assert.deepEqual(errors, {
      name: 'please_enter_your_name',
      email: 'please_enter_email',
      subject: 'please_enter_subject',
      message: 'please_enter_a_message',
    });
  });

  it('rejects invalid email and short message', () => {
    const errors = validateContactForm({
      name: 'Sovann',
      email: 'not-an-email',
      subject: 'Feedback',
      message: 'Too short',
    });
    assert.deepEqual(errors, {
      email: 'please_enter_valid_email',
      message: 'message_min_length',
    });
    assert.equal(isValidContactEmail('user@example.com'), true);
    assert.equal(isValidContactEmail('bad@@example'), false);
  });

  it('enforces backend max lengths for username, title, and message', () => {
    const errors = validateContactForm({
      name: 'a'.repeat(CONTACT_FIELD_LIMITS.usernameMax + 1),
      email: 'user@example.com',
      subject: 'b'.repeat(CONTACT_FIELD_LIMITS.titleMax + 1),
      message: 'c'.repeat(CONTACT_FIELD_LIMITS.messageMax + 1),
    });
    assert.deepEqual(errors, {
      name: 'name_max_length',
      subject: 'subject_max_length',
      message: 'message_max_length',
    });
  });

  it('accepts valid form values and builds trimmed ContactMessageCreate payload', () => {
    const input = {
      name: '  Thornith  ',
      email: '  thornith8@gmail.com ',
      subject: '  Partnership inquiry  ',
      message: '  Hello Release Today team, we would like to collaborate.  ',
    };
    assert.deepEqual(validateContactForm(input), {});
    assert.deepEqual(buildContactPayload(input), {
      username: 'Thornith',
      email: 'thornith8@gmail.com',
      title: 'Partnership inquiry',
      message: 'Hello Release Today team, we would like to collaborate.',
    });
  });

  it('parses wrapped ApiResponse ContactMessagePublicResponse payload', () => {
    const parsed = parseContactMessageResponse({
      code: 201,
      status: 'success',
      message: 'Your inquiry has been submitted.',
      data: {
        id: 42,
        username: 'Thornith',
        email: 'thornith8@gmail.com',
        title: 'Partnership inquiry',
        message: 'Hello Release Today team!',
        status: 'sent',
        email_sent: true,
        recipient_email: 'me@thornith.com',
        created_at: '2026-12-03T08:00:00Z',
      },
    });
    assert.deepEqual(parsed, {
      id: 42,
      username: 'Thornith',
      email: 'thornith8@gmail.com',
      title: 'Partnership inquiry',
      message: 'Hello Release Today team!',
      status: 'sent',
      emailSent: true,
      recipientEmail: 'me@thornith.com',
      createdAt: '2026-12-03T08:00:00Z',
      serverMessage: 'Your inquiry has been submitted.',
    });
  });
});
