import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/editorial_icons.dart';
import '../widgets/pill_button.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '404',
              style: TextStyle(
                fontSize: 52,
                fontWeight: FontWeight.w700,
                color: c.ink,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              state.t('page_not_found'),
              style: TextStyle(fontSize: 16, color: c.muted),
            ),
            const SizedBox(height: 20),
            PillButton(
              label: state.t('back_to_home'),
              iconWidget: HomeFeedIcon(size: 16, color: c.onAccent, active: true),
              onPressed: state.goHome,
            ),
          ],
        ),
      ),
    );
  }
}
