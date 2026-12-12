import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../widgets/ai_assistant_icon.dart';

class SettingScreen extends StatelessWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isWide = MediaQuery.of(context).size.width >= 900;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isWide ? 32 : 16,
        26,
        isWide ? 32 : 16,
        56,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: c.accent.withAlpha(70),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: AiAssistantIcon(size: 20, color: c.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.t('setting_page_title'),
                              style: TextStyle(
                                fontSize: isWide ? 28 : 23,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.t('setting_page_subtitle'),
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: c.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isWide ? 34 : 24),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.accent.withAlpha(70)),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.settings_outlined,
                          size: 22,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        state.t('setting_coming_soon_title'),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.t('setting_coming_soon_desc'),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.55,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: () =>
                                state.openPage(AppRouteType.memory),
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: c.onAccent,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded,
                                size: 16),
                            iconAlignment: IconAlignment.end,
                            label: Text(
                              state.t('setting_open_memory'),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: state.goHome,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.ink,
                              backgroundColor: c.surface,
                              side: BorderSide(color: c.line),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                            ),
                            child: Text(
                              state.t('back_to_home'),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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
