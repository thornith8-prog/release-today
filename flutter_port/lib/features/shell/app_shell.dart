import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/theme.dart';
import 'prompt_search_bar.dart';
import 'sidebar.dart';
import 'top_bar.dart';

/// Responsive application shell matching the React layout:
/// - Desktop (`>= 1024px`): animated collapsible 280px sidebar + main viewport
/// - Mobile / Tablet (`< 1024px`): slide-over Drawer + TopBar + PromptSearchBar
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.currentPath,
    required this.child,
    required this.onNavigate,
    required this.onOpenAuth,
    required this.onOpenContact,
  });

  final String currentPath;
  final Widget child;
  final ValueChanged<String> onNavigate;
  final ValueChanged<String> onOpenAuth;
  final VoidCallback onOpenContact;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final AppController _app = Get.find<AppController>();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 1024;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.surface,
      drawer: isWide
          ? null
          : Drawer(
              width: 300,
              backgroundColor: p.sidebar,
              shape: const RoundedRectangleBorder(),
              child: SafeArea(
                child: AppSidebar(
                  currentPath: widget.currentPath,
                  onNavigate: (path) {
                    Navigator.of(context).pop();
                    widget.onNavigate(path);
                  },
                  onOpenAuth: (mode) {
                    Navigator.of(context).pop();
                    widget.onOpenAuth(mode);
                  },
                  onOpenContact: () {
                    Navigator.of(context).pop();
                    widget.onOpenContact();
                  },
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (isWide)
              Obx(() {
                final open = _app.sidebarOpen.value;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 280),
                  curve: const Cubic(0.2, 0, 0, 1),
                  width: open ? 280 : 0,
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                    color: p.sidebar,
                    border: open
                        ? Border(right: BorderSide(color: p.line))
                        : null,
                  ),
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: 280,
                    maxWidth: 280,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: open ? 1 : 0,
                      child: IgnorePointer(
                        ignoring: !open,
                        child: AppSidebar(
                          currentPath: widget.currentPath,
                          onNavigate: widget.onNavigate,
                          onOpenAuth: widget.onOpenAuth,
                          onOpenContact: widget.onOpenContact,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            Expanded(
              child: Column(
                children: [
                  TopBar(
                    wide: isWide,
                    onMenu: () {
                      if (isWide) {
                        _app.toggleSidebar();
                      } else {
                        _scaffoldKey.currentState?.openDrawer();
                      }
                    },
                    onGoHome: () {
                      _app.setActiveTopicId(null);
                      widget.onNavigate('/');
                    },
                    onOpenAuth: widget.onOpenAuth,
                    onOpenContact: widget.onOpenContact,
                  ),
                  Expanded(child: widget.child),
                  PromptSearchBar(
                    onSubmit: (q) => _app.submitSearch(
                      q,
                      navigate: widget.onNavigate,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
