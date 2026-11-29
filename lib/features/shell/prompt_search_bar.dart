import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/search_bar_controller.dart';
import '../../core/theme.dart';

/// Prompt-style search pinned to the bottom of every page.
class PromptSearchBar extends GetView<SearchBarController> {
  const PromptSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            decoration: BoxDecoration(
              color: context.colors.field,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: context.colors.line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: context.colors.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller.textController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: controller.submit,
                    cursorColor: context.colors.accent,
                    decoration: InputDecoration(
                      hintText: 'search_news'.tr,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: context.colors.accent,
                    foregroundColor: context.colors.onAccent,
                  ),
                  icon: const Icon(Icons.arrow_upward),
                  tooltip: 'search'.tr,
                  onPressed: () => controller.submit(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
