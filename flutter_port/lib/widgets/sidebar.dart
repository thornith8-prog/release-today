import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import 'animations.dart';
import 'brand_logo.dart';
import 'display_ad_slot.dart';
import 'editorial_icons.dart';
import 'profile_menu_popover.dart';
import 'theme_menu.dart';

class AppSidebar extends StatefulWidget {
  const AppSidebar({
    super.key,
    this.isDrawer = false,
    this.collapsed = false,
    this.onExpandRail,
  });

  final bool isDrawer;
  final bool collapsed;
  final VoidCallback? onExpandRail;

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  final GlobalKey _profileAnchorKey = GlobalKey();

  Future<void> _confirmDeleteTopic(
    BuildContext context,
    AppState state,
    TopicItem topic,
  ) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.line),
          ),
          title: Text(
            state.t('confirm_delete_topic'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          content: Text(
            state.t('are_you_sure_topic', {'topic': topic.displayLabel}),
            style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(state.t('cancel'), style: TextStyle(color: c.muted)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(state.t('delete')),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await state.deleteTopic(topic);
    }
  }

  void _openProfileMenu(BuildContext context, AppState state, AppUser user) {
    showProfileMenuPopover(
      context: context,
      anchorKey: _profileAnchorKey,
      user: user,
      currentRouteType: state.currentRoute.type,
      t: state.t,
      onSelectUserProfile: state.openProfileDialog,
      onSelectMemory: () => state.openPage(AppRouteType.memory),
      onSelectSetting: () => state.openPage(AppRouteType.settings),
      onSelectTelegramMiniApp: () => state.openPage(AppRouteType.telegram),
      onSignOut: () {
        state.signOut();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final route = state.currentRoute;
    final user = state.user;
    final isUnlockedSignedIn =
        state.isAuthenticated && !state.mustChangePassword;

    final isCollapsed = widget.collapsed && !widget.isDrawer;

    return RepaintBoundary(
      child: Container(
        color: c.sidebar,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              // Sidebar header: expanded shows logo + brand name on left and New Chat + close icon on right;
              // collapsed shows clickable logo to reopen the sidebar
              Container(
                height: 58,
                padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 8 : 14),
                child: isCollapsed
                    ? Center(
                        child: _CollapsedLogoToggle(
                          tooltip: state.t('toggle_sidebar'),
                          onTap: widget.onExpandRail ?? state.toggleSidebar,
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: state.goHome,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const BrandLogo(size: 28),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        state.t('app_name'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: c.ink,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Tooltip(
                            message: state.t('new_chat'),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: state.goHome,
                              child: Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                child: NewChatIcon(
                                  size: 18,
                                  color: c.muted,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          if (!widget.isDrawer)
                            Tooltip(
                              message: state.t('toggle_sidebar'),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: state.toggleSidebar,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  child: _PanelLeftIcon(
                                    open: false,
                                    size: 19,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            )
                          else
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => state.setMobileDrawerOpen(false),
                              child: Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 19,
                                  color: c.muted,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),

              if (isCollapsed) ...[
                // Collapsed quick New Chat icon right under clickable logo
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Center(
                    child: Tooltip(
                      message: state.t('new_chat'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: state.goHome,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.field,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: NewChatIcon(
                            size: 19,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Scrollable icon rail
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: [
                      _RailIconButton(
                        iconWidget: HomeFeedIcon(
                          size: 20,
                          active: route.type == AppRouteType.home,
                          color: route.type == AppRouteType.home ? c.accent : c.muted,
                        ),
                        tooltip: state.t('home'),
                        isActive: route.type == AppRouteType.home,
                        onTap: state.goHome,
                      ),
                      const SizedBox(height: 4),
                      _RailIconButton(
                        iconWidget: MarketsPulseIcon(
                          size: 20,
                          active: route.type == AppRouteType.markets,
                          color: route.type == AppRouteType.markets ? c.accent : c.muted,
                        ),
                        tooltip: state.t('markets'),
                        isActive: route.type == AppRouteType.markets,
                        onTap: () => state.openPage(AppRouteType.markets),
                      ),
                      const SizedBox(height: 4),
                      _RailIconButton(
                        iconWidget: AgentOrbitIcon(
                          size: 20,
                          active: route.type == AppRouteType.agent,
                          color: route.type == AppRouteType.agent ? c.accent : c.muted,
                        ),
                        tooltip: state.t('agent'),
                        isActive: route.type == AppRouteType.agent,
                        onTap: () => state.openPage(AppRouteType.agent),
                      ),
                      const SizedBox(height: 4),
                      _RailIconButton(
                        iconWidget: ForFunVoiceIcon(
                          size: 20,
                          active: route.type == AppRouteType.forFun,
                          color: route.type == AppRouteType.forFun ? c.accent : c.muted,
                        ),
                        tooltip: state.t('for_fun'),
                        isActive: route.type == AppRouteType.forFun,
                        onTap: () => state.openPage(AppRouteType.forFun),
                      ),
                      if (isUnlockedSignedIn) ...[
                        const SizedBox(height: 4),
                        _RailIconButton(
                          iconWidget: MeetingWaveIcon(
                            size: 20,
                            active: route.type == AppRouteType.meeting,
                            color: route.type == AppRouteType.meeting ? c.accent : c.muted,
                          ),
                          tooltip: state.t('meeting'),
                          isActive: route.type == AppRouteType.meeting,
                          onTap: () => state.openPage(AppRouteType.meeting),
                        ),
                      ],
                    ],
                  ),
                ),
              ] else
                // Expanded scrollable navigation body
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
                children: [
                  AnimatedSidebarTile(
                    label: state.t('home'),
                    iconWidget: HomeFeedIcon(
                      size: 19,
                      active: route.type == AppRouteType.home,
                      color: route.type == AppRouteType.home ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.home,
                    onTap: state.goHome,
                  ),
                  const SizedBox(height: 2),
                  AnimatedSidebarTile(
                    label: state.t('markets'),
                    iconWidget: MarketsPulseIcon(
                      size: 19,
                      active: route.type == AppRouteType.markets,
                      color: route.type == AppRouteType.markets ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.markets,
                    onTap: () => state.openPage(AppRouteType.markets),
                  ),
                  const SizedBox(height: 2),
                  AnimatedSidebarTile(
                    label: state.t('agent'),
                    iconWidget: AgentOrbitIcon(
                      size: 19,
                      active: route.type == AppRouteType.agent,
                      color: route.type == AppRouteType.agent ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.agent,
                    onTap: () => state.openPage(AppRouteType.agent),
                  ),
                  const SizedBox(height: 2),
                  AnimatedSidebarTile(
                    label: state.t('for_fun'),
                    iconWidget: ForFunVoiceIcon(
                      size: 19,
                      active: route.type == AppRouteType.forFun,
                      color: route.type == AppRouteType.forFun ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.forFun,
                    onTap: () => state.openPage(AppRouteType.forFun),
                  ),
                  // Meeting is only available for signed-in users (Memory stays inside profile popover)
                  if (isUnlockedSignedIn) ...[
                    const SizedBox(height: 2),
                    AnimatedSidebarTile(
                      label: state.t('meeting'),
                      iconWidget: MeetingWaveIcon(
                        size: 19,
                        active: route.type == AppRouteType.meeting,
                        color: route.type == AppRouteType.meeting ? c.accent : c.muted,
                      ),
                      isActive: route.type == AppRouteType.meeting,
                      onTap: () => state.openPage(AppRouteType.meeting),
                    ),
                  ],

                  // Recent topics (authenticated users)
                  if (isUnlockedSignedIn) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          RecentClockIcon(size: 13, color: c.muted),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              state.t('recent').toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: c.muted,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (state.topicsLoading)
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.6,
                                color: c.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (state.topics.isNotEmpty) ...[
                      ...state.topics.map((topic) {
                        final active = route.type == AppRouteType.results &&
                            route.topicId != null &&
                            route.topicId == topic.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: AnimatedSidebarTile(
                            label: topic.displayLabel,
                            iconWidget: TopicThreadIcon(
                              size: 17,
                              active: active,
                              color: active ? c.accent : c.muted,
                            ),
                            isActive: active,
                            dense: true,
                            onTap: () {
                              if (topic.id != null) {
                                state.openResults(
                                  topicId: topic.id,
                                  topicName: topic.displayLabel,
                                );
                              }
                            },
                            trailing: Tooltip(
                              message: state.t('delete_topic'),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () =>
                                    _confirmDeleteTopic(context, state, topic),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      if (state.hasMoreTopics)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: TextButton(
                            onPressed: state.topicsLoadingMore
                                ? null
                                : () => state.loadTopics(reset: false),
                            style: TextButton.styleFrom(
                              foregroundColor: c.muted,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              alignment: Alignment.centerLeft,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (state.topicsLoadingMore) ...[
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.6,
                                      color: c.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Flexible(
                                  child: Text(
                                    state.t('load_more_topics'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],

                  const SizedBox(height: 16),
                  Divider(color: c.line, height: 1),
                  const SizedBox(height: 12),

                  AnimatedSidebarTile(
                    label: state.t('about_us'),
                    iconWidget: AboutCompassIcon(
                      size: 18,
                      active: route.type == AppRouteType.about,
                      color: route.type == AppRouteType.about ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.about,
                    dense: true,
                    onTap: () => state.openPage(AppRouteType.about),
                  ),
                  AnimatedSidebarTile(
                    label: state.t('what_we_do'),
                    iconWidget: WhatWeDoLayersIcon(
                      size: 18,
                      active: route.type == AppRouteType.whatWeDo,
                      color: route.type == AppRouteType.whatWeDo ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.whatWeDo,
                    dense: true,
                    onTap: () => state.openPage(AppRouteType.whatWeDo),
                  ),
                  AnimatedSidebarTile(
                    label: state.t('terms_conditions'),
                    iconWidget: TermsDocumentIcon(
                      size: 18,
                      active: route.type == AppRouteType.terms,
                      color: route.type == AppRouteType.terms ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.terms,
                    dense: true,
                    onTap: () => state.openPage(AppRouteType.terms),
                  ),
                  AnimatedSidebarTile(
                    label: state.t('privacy_policy'),
                    iconWidget: PrivacyShieldIcon(
                      size: 18,
                      active: route.type == AppRouteType.privacy,
                      color: route.type == AppRouteType.privacy ? c.accent : c.muted,
                    ),
                    isActive: route.type == AppRouteType.privacy,
                    dense: true,
                    onTap: () => state.openPage(AppRouteType.privacy),
                  ),
                  AnimatedSidebarTile(
                    label: state.t('contact_us'),
                    iconWidget: ContactDispatchIcon(
                      size: 18,
                      color: c.muted,
                    ),
                    dense: true,
                    onTap: state.openContactDialog,
                  ),

                  const SizedBox(height: 12),
                  const DisplayAdSlot(
                    placement: AdPlacementArea.sidebar,
                    compact: true,
                  ),
                ],
              ),
            ),

            // Footer: theme selector + user / sign-in + version
            Container(
              padding: isCollapsed
                  ? const EdgeInsets.symmetric(vertical: 10)
                  : const EdgeInsets.fromLTRB(10, 10, 10, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ThemeMenuTile(collapsed: isCollapsed),
                  const SizedBox(height: 8),
                  if (isCollapsed)
                    Center(
                      child: user == null
                          ? Tooltip(
                              message: state.t('sign_in'),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => state.openAuthDialog(
                                  mode: AuthDialogMode.signIn,
                                ),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: SignInIcon(
                                    size: 18,
                                    color: c.onAccent,
                                  ),
                                ),
                              ),
                            )
                          : Tooltip(
                              message: state.t('profile_menu_label'),
                              child: InkWell(
                                key: _profileAnchorKey,
                                borderRadius: BorderRadius.circular(999),
                                onTap: () =>
                                    _openProfileMenu(context, state, user),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: _SidebarAvatar(
                                    name: user.name,
                                    avatarUrl: user.avatarUrl,
                                  ),
                                ),
                              ),
                            ),
                    )
                  else ...[
                    if (user == null)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            state.openAuthDialog(mode: AuthDialogMode.signIn),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SignInIcon(
                                size: 17,
                                color: c.onAccent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                state.t('sign_in'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.onAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      InkWell(
                        key: _profileAnchorKey,
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openProfileMenu(context, state, user),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.field,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.line),
                          ),
                          child: Row(
                            children: [
                              _SidebarAvatar(
                                name: user.name,
                                avatarUrl: user.avatarUrl,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: c.ink,
                                      ),
                                    ),
                                    if (user.email != null &&
                                        user.email!.isNotEmpty)
                                      Text(
                                        user.email!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: c.muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.unfold_more_rounded,
                                size: 18,
                                color: c.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        state.t('version'),
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _CollapsedLogoToggle extends StatefulWidget {
  const _CollapsedLogoToggle({
    required this.tooltip,
    required this.onTap,
  });

  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_CollapsedLogoToggle> createState() => _CollapsedLogoToggleState();
}

class _CollapsedLogoToggleState extends State<_CollapsedLogoToggle> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _hovered ? c.field : Colors.transparent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: _hovered
                  ? _PanelLeftIcon(
                      key: const ValueKey('open-icon'),
                      open: true,
                      size: 19,
                      color: c.ink,
                    )
                  : const BrandLogo(
                      key: ValueKey('brand-logo'),
                      size: 28,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailIconButton extends StatelessWidget {
  const _RailIconButton({
    required this.iconWidget,
    required this.tooltip,
    required this.isActive,
    required this.onTap,
  });

  final Widget iconWidget;
  final String tooltip;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isActive ? c.accentSoft : Colors.transparent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: iconWidget,
          ),
        ),
      ),
    );
  }
}

class _SidebarAvatar extends StatelessWidget {
  const _SidebarAvatar({required this.name, required this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: avatarUrl!,
          width: 32,
          height: 32,
          fit: BoxFit.cover,
          memCacheWidth: 64,
          memCacheHeight: 64,
          errorWidget: (_, __, ___) => _initialCircle(initial, c.avatar),
        ),
      );
    }
    return _initialCircle(initial, c.avatar);
  }

  Widget _initialCircle(String initial, Color bg) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Crisp sidebar toggle icon matching Lucide PanelLeftClose / PanelLeftOpen.
class _PanelLeftIcon extends StatelessWidget {
  const _PanelLeftIcon({
    super.key,
    required this.open,
    required this.size,
    required this.color,
  });

  final bool open;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PanelLeftPainter(open: open, color: color),
    );
  }
}

class _PanelLeftPainter extends CustomPainter {
  const _PanelLeftPainter({required this.open, required this.color});

  final bool open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(3 * s, 3 * s, 18 * s, 18 * s),
      Radius.circular(2.5 * s),
    );
    canvas.drawRRect(rect, paint);
    canvas.drawLine(Offset(9 * s, 3 * s), Offset(9 * s, 21 * s), paint);

    final arrow = Path();
    if (open) {
      // Chevron pointing right (expand sidebar)
      arrow.moveTo(14 * s, 9 * s);
      arrow.lineTo(17 * s, 12 * s);
      arrow.lineTo(14 * s, 15 * s);
    } else {
      // Chevron pointing left (collapse sidebar)
      arrow.moveTo(16 * s, 9 * s);
      arrow.lineTo(13 * s, 12 * s);
      arrow.lineTo(16 * s, 15 * s);
    }
    canvas.drawPath(arrow, paint);
  }

  @override
  bool shouldRepaint(covariant _PanelLeftPainter oldDelegate) =>
      oldDelegate.open != open || oldDelegate.color != color;
}
