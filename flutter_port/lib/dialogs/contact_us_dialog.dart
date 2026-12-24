import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/env.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';
import '../utils/contact_utils.dart';
import '../widgets/editorial_icons.dart';

class ContactUsDialogOverlay extends StatefulWidget {
  const ContactUsDialogOverlay({super.key});

  @override
  State<ContactUsDialogOverlay> createState() => _ContactUsDialogOverlayState();
}

class _ContactUsDialogOverlayState extends State<ContactUsDialogOverlay> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();

  bool _submitting = false;
  String? _serverError;
  ContactFieldErrors _errors = const ContactFieldErrors();

  @override
  void initState() {
    super.initState();
    final user = context.appStateRead.user;
    if (user != null) {
      _nameCtrl.text = user.name;
      if (user.email != null) _emailCtrl.text = user.email!;
    }
    _messageCtrl.addListener(_onMessageChanged);
  }

  void _onMessageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _messageCtrl.removeListener(_onMessageChanged);
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _titleCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final state = context.appStateRead;
    final values = ContactFormValues(
      username: _nameCtrl.text,
      email: _emailCtrl.text,
      title: _titleCtrl.text,
      message: _messageCtrl.text,
    );
    final errors = validateContactForm(values);
    if (errors.hasAny) {
      setState(() {
        _errors = errors;
        _serverError = null;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errors = const ContactFieldErrors();
      _serverError = null;
    });
    try {
      final result = await ContactRepository.submit(buildContactPayload(values));
      if (!mounted) return;
      state.showToast(
        result.serverMessage ?? state.t('contact_sent_success'),
        type: ToastType.success,
      );
      state.closeContactDialog();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _serverError = e.message.isNotEmpty
            ? e.message
            : state.t('contact_send_failed');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _serverError = state.t('contact_send_failed'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      context.appStateRead.showToast(
        context.appStateRead.t('could_not_open_link'),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Positioned.fill(
      child: Material(
        color: Colors.black.withAlpha(135),
        child: GestureDetector(
          onTap: state.closeContactDialog,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: GestureDetector(
              onTap: () {},
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
                child: Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.line),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.t('contact_us'),
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      color: c.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    state.t('contact_us_subtitle'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: state.closeContactDialog,
                              icon: Icon(Icons.close_rounded, color: c.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        if (_serverError != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.danger.withAlpha(24),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.danger.withAlpha(90)),
                            ),
                            child: Text(
                              _serverError!,
                              style: TextStyle(fontSize: 12.5, color: c.danger),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        Text(
                          state.t('your_name'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            hintText: state.t('your_name_hint'),
                            errorText: _errors.username != null
                                ? state.t(_errors.username!)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Text(
                          state.t('email_address'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: state.t('hint_email'),
                            errorText: _errors.email != null
                                ? state.t(_errors.email!)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Text(
                          state.t('subject_label'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _titleCtrl,
                          decoration: InputDecoration(
                            hintText: state.t('subject_hint'),
                            errorText: _errors.title != null
                                ? state.t(_errors.title!)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Text(
                              state.t('message_label'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${_messageCtrl.text.trim().length} / ${ContactFieldLimits.messageMax}',
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _messageCtrl,
                          minLines: 4,
                          maxLines: 6,
                          decoration: InputDecoration(
                            hintText: state.t('message_hint'),
                            errorText: _errors.message != null
                                ? state.t(_errors.message!)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 16),

                        SizedBox(
                          height: 44,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: c.onAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _submitting ? null : _submit,
                            child: Text(
                              _submitting
                                  ? state.t('sending_message')
                                  : state.t('send_message'),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: Divider(color: c.line)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                state.t('or_find_us_on'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: c.muted,
                                ),
                              ),
                            ),
                            Expanded(child: Divider(color: c.line)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _SocialChip(
                              label: 'Telegram',
                              iconWidget: TelegramSocialIcon(size: 14, color: c.ink),
                              onTap: () => _launchExternal(Env.telegramUrl),
                            ),
                            _SocialChip(
                              label: 'Facebook',
                              iconWidget: FacebookSocialIcon(size: 14, color: c.ink),
                              onTap: () => _launchExternal(Env.facebookUrl),
                            ),
                            _SocialChip(
                              label: 'LinkedIn',
                              iconWidget: LinkedInSocialIcon(size: 14, color: c.ink),
                              onTap: () => _launchExternal(Env.linkedinUrl),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialChip extends StatelessWidget {
  const _SocialChip({
    required this.label,
    this.icon,
    this.iconWidget,
    required this.onTap,
  }) : assert(icon != null || iconWidget != null);

  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: c.field,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget ?? Icon(icon!, size: 14, color: c.ink),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
