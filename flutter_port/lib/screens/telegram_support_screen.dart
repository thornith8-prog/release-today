import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/env.dart';
import '../state/app_state.dart';
import '../widgets/editorial_icons.dart';
import '../widgets/pill_button.dart';

class TelegramSupportScreen extends StatelessWidget {
  const TelegramSupportScreen({super.key});

  Future<void> _openTelegram(BuildContext context) async {
    final uri = Uri.tryParse(Env.telegramUrl);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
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
    final size = MediaQuery.sizeOf(context);
    final platformName = kIsWeb ? 'web' : defaultTargetPlatform.name;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  state.t('telegram_mini_app'),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: c.field,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          TelegramMiniAppIcon(size: 20, color: c.ink, active: true),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              state.t('outside_telegram'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.t('outside_telegram_desc'),
                        style: TextStyle(
                          fontSize: 13.5,
                          color: c.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _InfoRow(
                        label: state.t('info_platform'),
                        value: platformName,
                      ),
                      _InfoRow(
                        label: state.t('info_theme'),
                        value: context.isDarkMode ? 'dark' : 'light',
                      ),
                      _InfoRow(
                        label: state.t('info_viewport_height'),
                        value: '${size.height.round()} px',
                      ),
                      const SizedBox(height: 16),
                      PillButton(
                        label: state.t('open_link'),
                        icon: Icons.open_in_new_rounded,
                        onPressed: () => _openTelegram(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: c.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
