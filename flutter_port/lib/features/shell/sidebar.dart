import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../controllers/topics_controller.dart';
import '../../core/theme.dart';
import '../../data/models/topic.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/theme_menu.dart';

/// Sidebar matching React's Chat AI navigation:
/// - BrandLogo + Release Today header + New Chat button
/// - Home, Agent, Recent Topics (with retry button, pagination, and safe delete redirect)
/// - Info pages, ThemeMenuTile, user profile card & Sign out
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.currentPath,
    required this.onNavigate,
    required this.onOpenAuth,
    required this.onOpenContact,
  });

  final String currentPath;
  final ValueChanged<String> onNavigate;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onOpenContact;

  Future<void> _confirmDeleteTopic(
    BuildContext context,
    TopicItem topic,
    AppController app,
    TopicsController topicsCtrl,
  ) async {
    final topicId = topic.id;
    if (topicId == null) return;
    final p = context.palette;
    final label = topic.displayLabel;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.line),
        ),
        title: Text(
          'confirm_delete_topic'.tr,
          style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
        ),
        content: Text(
          'are_you_sure_topic'.trParams({'topic': label}),
          style: TextStyle(color: p.muted, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('cancel'.tr, style: TextStyle(color: p.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'delete'.tr,
              style: TextStyle(color: p.danger, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final ok = await topicsCtrl.deleteTopic(topicId);
    if (ok &&
        (app.activeTopicId.value == topicId ||
            currentPath == '/topics/$topicId/entries')) {
      app.setActiveTopicId(null);
      onNavigate('/');
    }
    Get.showSnackbar(
      GetSnackBar(
        message: ok
            ? 'topic_deleted'.trParams({'topic': label})
            : 'topic_delete_failed'.tr,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final app = Get.find<AppController>();
    final topicsCtrl = Get.find<TopicsController>();

    void go(String path, {bool clearTopic = true}) {
      if (clearTopic) app.setActiveTopicId(null);
      onNavigate(path);
    }

    return Container(
      color: p.sidebar,
      child: Column(
        children: [
          // Brand Header + New Chat
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: p.line.withValues(alpha: 0.6)),
              ),
            ),
            child: Row(
              children: [
                const BrandLogo(size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'app_name'.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => go('/'),
                  tooltip: 'new_chat'.tr,
                  icon: Icon(Icons.edit_square, size: 19, color: p.ink),
                ),
              ],
            ),
          ),

          // Scrollable Nav + Recent Topics
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              children: [
                _NavTile(
                  icon: Icons.home_outlined,
                  label: 'home'.tr,
                  selected: currentPath == '/',
                  onTap: () => go('/'),
                ),
                _NavTile(
                  icon: Icons.psychology_alt_outlined,
                  label: 'agent'.tr,
                  selected: currentPath == '/agent',
                  onTap: () => go('/agent'),
                ),

                // Recent Topics (only when signed in)
                Obx(() {
                  if (app.user.value == null) return const SizedBox.shrink();
                  final topics = topicsCtrl.topics;
                  final err = topicsCtrl.error.value;
                  final loadingMore = topicsCtrl.loadingMore.value;
                  final hasMore = topicsCtrl.hasMore.value;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                        child: Row(
                          children: [
                            Icon(Icons.history_rounded, size: 18, color: p.ink),
                            const SizedBox(width: 10),
                            Text(
                              'recent'.tr,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (err != null && topics.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  err,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.danger,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: topicsCtrl.loadTopics,
                                child: Text(
                                  'retry'.tr,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: p.badge,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final topic in topics)
                        _TopicTile(
                          topic: topic,
                          selected: topic.id != null &&
                              currentPath == '/topics/${topic.id}/entries',
                          onTap: () {
                            final label = topic.displayLabel;
                            if (topic.id != null) {
                              go(
                                '/topics/${topic.id}/entries?label=${Uri.encodeComponent(label)}',
                                clearTopic: false,
                              );
                            } else {
                              go(
                                '/search?q=${Uri.encodeComponent(label)}',
                                clearTopic: false,
                              );
                            }
                          },
                          onDelete: topic.id == null
                              ? null
                              : () => _confirmDeleteTopic(
                                    context,
                                    topic,
                                    app,
                                    topicsCtrl,
                                  ),
                        ),
                      if (loadingMore)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.accent,
                            ),
                          ),
                        ),
                      if (hasMore && !loadingMore && topics.isNotEmpty)
                        TextButton(
                          onPressed: topicsCtrl.loadMoreTopics,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'load_more_topics'.tr,
                              style: TextStyle(fontSize: 13, color: p.muted),
                            ),
                          ),
                        ),
                    ],
                  );
                }),

                const SizedBox(height: 8),
                _NavTile(
                  icon: Icons.info_outline_rounded,
                  label: 'about_us'.tr,
                  selected: currentPath == '/about',
                  onTap: () => go('/about'),
                ),
                _NavTile(
                  icon: Icons.workspaces_outline,
                  label: 'what_we_do'.tr,
                  selected: currentPath == '/what-we-do',
                  onTap: () => go('/what-we-do'),
                ),
                _NavTile(
                  icon: Icons.description_outlined,
                  label: 'terms_conditions'.tr,
                  selected: currentPath == '/terms',
                  onTap: () => go('/terms'),
                ),
                _NavTile(
                  icon: Icons.privacy_tip_outlined,
                  label: 'privacy_policy'.tr,
                  selected: currentPath == '/privacy',
                  onTap: () => go('/privacy'),
                ),
                _NavTile(
                  icon: Icons.mail_outline_rounded,
                  label: 'contact_us'.tr,
                  selected: false,
                  onTap: onOpenContact,
                ),
              ],
            ),
          ),

          // Bottom Section: Theme + Profile + Version
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: p.line)),
            ),
            child: Column(
              children: [
                const ThemeMenuTile(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                  child: Obx(() {
                    final user = app.user.value;
                    if (user == null) {
                      return InkWell(
                        onTap: () => onOpenAuth('signIn'),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: p.avatar,
                                child: const Icon(
                                  Icons.login_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'sign_in'.tr,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final initial = user.name.trim().isNotEmpty
                        ? user.name.trim()[0].toUpperCase()
                        : 'U';

                    return PopupMenuButton<String>(
                      color: p.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: p.line),
                      ),
                      onSelected: (value) {
                        if (value == 'logout') {
                          app.logout(
                            currentPath: currentPath,
                            navigateHome: () => onNavigate('/'),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem<String>(
                          enabled: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                              if (user.email != null)
                                Text(
                                  user.email!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem<String>(
                          value: 'logout',
                          child: Row(
                            children: [
                              Icon(Icons.logout_rounded, size: 18, color: p.danger),
                              const SizedBox(width: 10),
                              Text('sign_out'.tr, style: TextStyle(color: p.ink)),
                            ],
                          ),
                        ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: p.avatar,
                              child: Text(
                                initial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'version'.tr,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.ink.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: p.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: p.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.topic,
    required this.selected,
    required this.onTap,
    this.onDelete,
  });

  final TopicItem topic;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.ink.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    Icon(Icons.tag_rounded, size: 17, color: p.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topic.displayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w400,
                              color: p.ink,
                            ),
                          ),
                          if ((topic.description ?? '').trim().isNotEmpty)
                            Text(
                              topic.description!.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: p.muted),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              tooltip: 'delete_topic'.tr,
              icon: Icon(Icons.delete_outline_rounded, size: 17, color: p.danger),
            ),
        ],
      ),
    );
  }
}
