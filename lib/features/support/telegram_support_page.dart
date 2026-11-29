import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/telegram_controller.dart';
import '../../core/breakpoints.dart';
import '../../core/theme.dart';

/// Support / demo page showing that Release Today runs as a Telegram Mini App.
///
/// Displays the Telegram user, theme and platform data exposed by
/// [`WebApp`](https://pub.dev/documentation/flutter_telegram_miniapp/) and
/// provides buttons that drive the Telegram host (main button, alert, confirm,
/// open link, close). Outside Telegram it renders a graceful fallback.
class TelegramSupportPage extends StatefulWidget {
  const TelegramSupportPage({super.key});

  @override
  State<TelegramSupportPage> createState() => _TelegramSupportPageState();
}

class _TelegramSupportPageState extends State<TelegramSupportPage> {
  @override
  void initState() {
    super.initState();
    Get.find<TelegramController>().init();
  }

  @override
  Widget build(BuildContext context) {
    return GetX<TelegramController>(
      builder: (controller) {
        final pad = Breakpoints.pagePadding(context);
        final theme = Theme.of(context);
        final textTheme = theme.textTheme;
        final inTelegram = controller.isInTelegram.value;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        const Icon(Icons.telegram, color: Color(0xFF0088CC)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'telegram_mini_app'.tr,
                            style: textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(pad, 16, pad, 24),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StatusBanner(
                          inTelegram: inTelegram,
                          initializing: !controller.isInitialized.value,
                          error: controller.error.value,
                        ),
                        const SizedBox(height: 24),
                        if (inTelegram) ...[
                          _UserCard(
                            firstName: controller.userFirstName,
                            lastName: controller.userLastName,
                            username: controller.userUsername,
                            photoUrl: controller.userPhotoUrl,
                            isPremium: controller.userIsPremium,
                            colorScheme: controller.colorScheme,
                            platform: controller.platform,
                            version: controller.version,
                            initData: controller.initData,
                          ),
                          const SizedBox(height: 24),
                          _ActionBar(controller: controller),
                          const SizedBox(height: 16),
                          _InfoTile(
                            label: 'info_expanded'.tr,
                            value: controller.isExpanded ? 'Yes' : 'No',
                          ),
                          _InfoTile(
                            label: 'info_viewport_height'.tr,
                            value:
                                '${controller.viewportHeight.toStringAsFixed(0)} px',
                          ),
                        ] else ...[
                          const _NotInTelegramBox(),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.inTelegram,
    required this.initializing,
    this.error,
  });

  final bool inTelegram;
  final bool initializing;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final color = inTelegram
        ? context.colors.badge
        : (error != null ? context.colors.danger : context.colors.muted);
    final bg = color.withValues(alpha: 0.1);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            inTelegram ? Icons.check_circle : (error != null ? Icons.error : Icons.info),
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  initializing
                      ? 'initializing_mini_app'.tr
                      : inTelegram
                          ? 'running_inside_telegram'.tr
                          : 'not_running_inside_telegram'.tr,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (error != null && error!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    style: const TextStyle(fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    this.firstName,
    this.lastName,
    this.username,
    this.photoUrl,
    this.isPremium = false,
    this.colorScheme,
    this.platform,
    this.version,
    this.initData,
  });

  final String? firstName;
  final String? lastName;
  final String? username;
  final String? photoUrl;
  final bool isPremium;
  final String? colorScheme;
  final String? platform;
  final String? version;
  final String? initData;

  String? get _displayName {
    if (firstName == null) return null;
    return lastName != null && lastName!.isNotEmpty
        ? '$firstName $lastName'
        : firstName;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (photoUrl != null && photoUrl!.isNotEmpty)
                CircleAvatar(
                  radius: 24,
                  backgroundImage: NetworkImage(photoUrl!),
                )
              else
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0xFF0088CC),
                  child: Icon(Icons.person, color: Colors.white),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayName ?? 'telegram_user'.tr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    if (username != null && username!.isNotEmpty)
                      Text(
                        '@$username',
                        style: TextStyle(
                          color: context.colors.muted,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (isPremium)
                const Icon(Icons.star, color: Colors.amber, size: 20),
            ],
          ),
          const SizedBox(height: 16),
          _InfoTile(label: 'info_theme'.tr, value: colorScheme ?? '—'),
          _InfoTile(label: 'info_platform'.tr, value: platform ?? '—'),
          _InfoTile(label: 'bot_api_version'.tr, value: version ?? '—'),
          if (initData != null && initData!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'init_data_raw'.tr,
              style: TextStyle(
                fontSize: 12,
                color: context.colors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.colors.ink.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                initData!,
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: context.colors.muted, fontSize: 13)),
          Text(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.controller});

  final TelegramController controller;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        OutlinedButton.icon(
          onPressed: () => controller.setMainButtonVisible(true),
          icon: const Icon(Icons.add, size: 18),
          label: Text('show_main_button'.tr),
        ),
        OutlinedButton.icon(
          onPressed: () => controller.setMainButtonVisible(false),
          icon: const Icon(Icons.remove, size: 18),
          label: Text('hide_main_button'.tr),
        ),
        OutlinedButton.icon(
          onPressed: () => controller.setBackButtonVisible(true),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: Text('show_back_button'.tr),
        ),
        FilledButton.icon(
          onPressed: () => controller.showAlert(message: 'Hello from Release Today!'),
          icon: const Icon(Icons.announcement, size: 18),
          label: Text('show_alert'.tr),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await controller.showConfirm(message: 'Confirm action?');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('confirm_action'.tr.replaceFirst('{ok}', ok.toString())),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
          icon: const Icon(Icons.help_outline, size: 18),
          label: Text('show_confirm'.tr),
        ),
        OutlinedButton.icon(
          onPressed: () => controller.openLink(
            url: 'https://telegram.org',
          ),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text('open_link'.tr),
        ),
      ],
    );
  }
}

class _NotInTelegramBox extends StatelessWidget {
  const _NotInTelegramBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'outside_telegram'.tr,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'outside_telegram_desc'.tr,
            style: TextStyle(color: context.colors.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}
