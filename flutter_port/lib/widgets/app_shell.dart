import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/foldable_utils.dart';
import '../dialogs/auth_dialog.dart';
import '../dialogs/contact_us_dialog.dart';
import '../dialogs/force_password_change_dialog.dart';
import '../dialogs/profile_dialog.dart';
import '../state/app_state.dart';
import 'animations.dart';
import 'christmas_decor.dart';
import 'foldable_two_pane.dart';
import 'prompt_search_bar.dart';
import 'sidebar.dart';
import 'top_bar.dart';

const Set<AppRouteType> _hiddenBottomSearchRoutes = {
  AppRouteType.markets,
  AppRouteType.agent,
  AppRouteType.forFun,
  AppRouteType.meeting,
  AppRouteType.memory,
  AppRouteType.settings,
  AppRouteType.about,
  AppRouteType.whatWeDo,
  AppRouteType.terms,
  AppRouteType.privacy,
};

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.child,
    this.showBottomSearch = false,
  });

  final Widget child;
  final bool showBottomSearch;

  bool _handleEscapeOrBack(AppState state, {bool allowRouteBack = true}) {
    if (state.forcePasswordDialogOpen) return true;
    if (state.mobileDrawerOpen) {
      state.setMobileDrawerOpen(false);
      return true;
    }
    if (state.contactDialogOpen) {
      state.closeContactDialog();
      return true;
    }
    if (state.profileDialogOpen) {
      state.closeProfileDialog();
      return true;
    }
    if (state.authDialogOpen) {
      state.closeAuthDialog();
      return true;
    }
    if (allowRouteBack && state.canGoBack) {
      state.goBack();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final foldInfo = FoldableLayoutInfo.of(context);
    final isCompactCover = foldInfo.isCompactCover;
    final isWide = width >= 960;
    final isMediumTablet =
        (width >= 600 && width < 960) || (foldInfo.hasVerticalHinge && !isWide);
    final showRail = isWide || isMediumTablet;
    final railWidth = showRail ? (isWide && state.sidebarOpen ? 280.0 : 68.0) : 0.0;
    final drawerWidth = math.min(300.0, width * (isCompactCover ? 0.90 : 0.85));

    // If desktop window expands across breakpoint while mobile drawer is open, close it cleanly.
    if (isWide && state.mobileDrawerOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (state.mobileDrawerOpen) {
          state.setMobileDrawerOpen(false);
        }
      });
    }

    final effectiveBottomSearch = showBottomSearch &&
        !_hiddenBottomSearchRoutes.contains(state.currentRoute.type);

    final hasDismissibleOverlay = state.mobileDrawerOpen ||
        state.contactDialogOpen ||
        state.profileDialogOpen ||
        state.authDialogOpen;

    return PopScope(
      canPop: !state.canGoBack &&
          !state.forcePasswordDialogOpen &&
          !hasDismissibleOverlay,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleEscapeOrBack(state, allowRouteBack: true);
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            _handleEscapeOrBack(state, allowRouteBack: false);
          },
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () {
            if (isWide) {
              state.toggleSidebar();
            } else {
              state.setMobileDrawerOpen(!state.mobileDrawerOpen);
            }
          },
          const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () {
            if (isWide) {
              state.toggleSidebar();
            } else {
              state.setMobileDrawerOpen(!state.mobileDrawerOpen);
            }
          },
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () {
            if (!hasDismissibleOverlay && !state.forcePasswordDialogOpen) {
              state.goBack();
            }
          },
          const SingleActivator(LogicalKeyboardKey.bracketLeft, meta: true): () {
            if (!hasDismissibleOverlay && !state.forcePasswordDialogOpen) {
              state.goBack();
            }
          },
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: Scaffold(
              backgroundColor: c.surface,
              resizeToAvoidBottomInset: true,
              body: Stack(
                children: [
                  if (state.christmasTheme)
                    const Positioned.fill(child: ChristmasCanvasBackdrop()),
                  Row(
                    children: [
                      // Adaptive navigation:
                      // - Expanded Tablet / Desktop / XR (>= 960): collapsible 280 <-> 68 sidebar
                      // - Portrait Tablet / Split-Screen (600..959): persistent 68px icon rail
                      if (showRail)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: const Cubic(0.2, 0, 0, 1),
                          width: isWide && state.sidebarOpen ? 280 : 68,
                          decoration: BoxDecoration(
                            color: c.sidebar,
                            border: Border(right: BorderSide(color: c.line)),
                          ),
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topLeft,
                              minWidth: isWide && state.sidebarOpen ? 280 : 68,
                              maxWidth: isWide && state.sidebarOpen ? 280 : 68,
                              child: AppSidebar(
                                collapsed: !isWide || !state.sidebarOpen,
                                onExpandRail: isMediumTablet
                                    ? () => state.setMobileDrawerOpen(true)
                                    : null,
                              ),
                            ),
                          ),
                        ),

                      // Main content column
                      Expanded(
                        child: Column(
                          children: [
                            SafeArea(
                              left: !showRail,
                              bottom: false,
                              child: TopBar(isWide: isWide),
                            ),
                            const _ConnectionStatusBanner(),
                            Expanded(
                              child: SafeArea(
                                top: false,
                                left: !showRail,
                                bottom: !effectiveBottomSearch,
                                child: FoldableChromeScope(
                                  leadingInset: railWidth,
                                  topInset: 58.0 + mq.padding.top,
                                  child: PageEnterTransition(
                                    routeKey: state.currentRoute.routeId,
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                            if (effectiveBottomSearch)
                              SafeArea(
                                top: false,
                                left: !showRail,
                                child: Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.fromLTRB(
                                    isWide
                                        ? 20
                                        : isCompactCover
                                            ? 8
                                            : 12,
                                    8,
                                    isWide
                                        ? 20
                                        : isCompactCover
                                            ? 8
                                            : 12,
                                    isWide ? 12 : 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    border: Border(
                                      top: BorderSide(color: c.line),
                                    ),
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 780),
                                      child: PromptSearchBar(
                                        showHint: isWide,
                                        onSubmit: (query) =>
                                            state.openResults(query: query),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (state.christmasTheme)
                    const Positioned.fill(child: ChristmasSnowOverlay()),

                  // Mobile / tablet animated slide-over drawer
                  if (!isWide)
                    AnimatedDrawerOverlay(
                      isOpen: state.mobileDrawerOpen,
                      width: drawerWidth,
                      onDismiss: () => state.setMobileDrawerOpen(false),
                      child: const AppSidebar(isDrawer: true),
                    ),

                  // Hinge-safe modal overlays (shift cleanly into right pane when a physical fold divides the screen)
                  if (state.authDialogOpen && !state.forcePasswordDialogOpen)
                    const Positioned.fill(
                      child: FoldableSafeOverlay(
                        child: Stack(children: [AuthDialogOverlay()]),
                      ),
                    ),
                  if (state.profileDialogOpen && !state.forcePasswordDialogOpen)
                    const Positioned.fill(
                      child: FoldableSafeOverlay(
                        child: Stack(children: [ProfileDialogOverlay()]),
                      ),
                    ),
                  if (state.contactDialogOpen && !state.forcePasswordDialogOpen)
                    const Positioned.fill(
                      child: FoldableSafeOverlay(
                        child: Stack(children: [ContactUsDialogOverlay()]),
                      ),
                    ),

                  // Non-dismissible forced password change gate takes highest priority
                  if (state.forcePasswordDialogOpen)
                    const Positioned.fill(
                      child: FoldableSafeOverlay(
                        child: Stack(children: [ForcePasswordChangeOverlay()]),
                      ),
                    ),

                  // Floating toast overlay positioned cleanly above bottom composer and clear of hinges
                  _ToastStackOverlay(
                    bottomOffset: effectiveBottomSearch ? 96 : 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionStatusBanner extends StatelessWidget {
  const _ConnectionStatusBanner();

  @override
  Widget build(BuildContext context) {
    final state = context.appState;
    final showOffline = !state.isOnline;
    final showReconnected = state.isOnline && state.justReconnected;
    final visible = showOffline || showReconnected;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: !visible
          ? const SizedBox.shrink()
          : Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: showOffline
                  ? Colors.amber.shade800
                  : Colors.green.shade700,
              child: Row(
                children: [
                  Icon(
                    showOffline
                        ? Icons.wifi_off_rounded
                        : Icons.wifi_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      showOffline
                          ? state.t('offline_banner')
                          : state.t('reconnected_banner'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (showOffline)
                    TextButton(
                      onPressed: state.isCheckingConnection
                          ? null
                          : state.checkConnectionNow,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(0, 28),
                      ),
                      child: state.isCheckingConnection
                          ? const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              state.t('check_connection'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _ToastStackOverlay extends StatelessWidget {
  const _ToastStackOverlay({this.bottomOffset = 20});

  final double bottomOffset;

  @override
  Widget build(BuildContext context) {
    final state = context.appState;
    final c = context.colors;
    if (state.toasts.isEmpty) return const SizedBox.shrink();

    final foldInfo = FoldableLayoutInfo.of(context);
    final hinge = foldInfo.hingeBounds;
    final leftInset = (foldInfo.hasVerticalHinge && hinge != null)
        ? (hinge.right + 16).clamp(16.0, foldInfo.size.width * 0.58)
        : 16.0;

    return Positioned(
      right: 16,
      bottom: bottomOffset,
      left: leftInset,
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: state.toasts.map((toast) {
                Color accent;
                IconData icon;
                switch (toast.type) {
                  case ToastType.success:
                    accent = Colors.green.shade600;
                    icon = Icons.check_circle_outline_rounded;
                    break;
                  case ToastType.error:
                    accent = c.danger;
                    icon = Icons.error_outline_rounded;
                    break;
                  case ToastType.info:
                    accent = c.accent;
                    icon = Icons.info_outline_rounded;
                    break;
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Material(
                    color: c.card,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        children: [
                          Icon(icon, size: 18, color: accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              toast.message,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.ink,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => state.dismissToast(toast.id),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: c.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
