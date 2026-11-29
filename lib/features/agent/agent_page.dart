import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';

/// Placeholder Agent page.
///
/// Shown until the Agent feature is implemented.
class AgentPage extends StatelessWidget {
  const AgentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'agent'.tr,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Text(
            'coming_soon'.tr,
            style: TextStyle(
              color: context.colors.muted,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
