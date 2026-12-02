import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/theme.dart';

/// Monochrome Contact Us modal matching React `ContactUsDialog.tsx`.
class ContactUsDialog extends StatefulWidget {
  const ContactUsDialog({
    super.key,
    required this.onSendEmail,
    required this.onOpenSocial,
  });

  final Future<bool> Function({
    required String name,
    required String email,
    required String subject,
    required String message,
  }) onSendEmail;

  final ValueChanged<String> onOpenSocial;

  static Future<void> show(
    BuildContext context, {
    required Future<bool> Function({
      required String name,
      required String email,
      required String subject,
      required String message,
    }) onSendEmail,
    required ValueChanged<String> onOpenSocial,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ContactUsDialog(
        onSendEmail: onSendEmail,
        onOpenSocial: onOpenSocial,
      ),
    );
  }

  @override
  State<ContactUsDialog> createState() => _ContactUsDialogState();
}

class _ContactUsDialogState extends State<ContactUsDialog> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final message = _messageCtrl.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'please_enter_your_name'.tr);
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'please_enter_valid_email'.tr);
      return;
    }
    if (message.length < 10) {
      setState(() => _error = 'message_min_length'.tr);
      return;
    }

    setState(() => _error = null);
    final ok = await widget.onSendEmail(
      name: name,
      email: email,
      subject: _subjectCtrl.text.trim(),
      message: message,
    );
    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Dialog(
      backgroundColor: p.surface,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'contact_us'.tr,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: p.muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'contact_us_subtitle'.tr,
                style: TextStyle(fontSize: 13.5, color: p.muted),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.danger.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 13, color: p.danger),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'your_name'.tr,
                  prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'email_address'.tr,
                  hintText: 'hint_email'.tr,
                  prefixIcon: const Icon(Icons.mail_outline_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _subjectCtrl,
                decoration: InputDecoration(
                  labelText: 'subject_optional'.tr,
                  prefixIcon: const Icon(Icons.subject_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _messageCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'message_label'.tr,
                  hintText: 'message_hint'.tr,
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: p.ink,
                  foregroundColor: p.surface,
                  minimumSize: const Size.fromHeight(46),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text('send_message'.tr),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: Divider(color: p.line)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'or_find_us_on'.tr,
                      style: TextStyle(fontSize: 11, color: p.muted),
                    ),
                  ),
                  Expanded(child: Divider(color: p.line)),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => widget.onOpenSocial('telegram'),
                    child: const Text('Telegram'),
                  ),
                  OutlinedButton(
                    onPressed: () => widget.onOpenSocial('facebook'),
                    child: const Text('Facebook'),
                  ),
                  OutlinedButton(
                    onPressed: () => widget.onOpenSocial('linkedin'),
                    child: const Text('LinkedIn'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
