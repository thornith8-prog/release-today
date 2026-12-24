import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';

enum MicPermissionDialogState {
  prompt,
  denied,
  permanentlyDenied,
  unsupported,
}

class MicPermissionDialog extends StatelessWidget {
  const MicPermissionDialog({
    super.key,
    required this.permissionState,
    required this.requesting,
    required this.onRequestPermission,
    required this.onClose,
    this.onOpenSettings,
    this.errorText,
  });

  final MicPermissionDialogState permissionState;
  final bool requesting;
  final VoidCallback onRequestPermission;
  final VoidCallback onClose;
  final VoidCallback? onOpenSettings;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;

    final isDenied = permissionState == MicPermissionDialogState.denied ||
        permissionState == MicPermissionDialogState.permanentlyDenied;
    final isPermanentlyDenied =
        permissionState == MicPermissionDialogState.permanentlyDenied;
    final isUnsupported =
        permissionState == MicPermissionDialogState.unsupported;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(70),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 20, 14, 16),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isDenied
                              ? c.danger.withAlpha(24)
                              : c.field,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDenied
                                ? c.danger.withAlpha(76)
                                : c.line,
                          ),
                        ),
                        child: Icon(
                          Icons.mic_rounded,
                          size: 20,
                          color: isDenied ? c.danger : c.ink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isDenied
                                  ? state.t('meeting_mic_dialog_title_denied')
                                  : state.t('meeting_mic_dialog_title'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              state.t('meeting_mic_dialog_subtitle'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: c.muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: requesting ? null : onClose,
                        tooltip: state.t('close'),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),

                // Body
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isDenied || (errorText != null && errorText!.isNotEmpty)) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: c.danger.withAlpha(15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.danger.withAlpha(76)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: c.danger,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  (errorText != null && errorText!.isNotEmpty)
                                      ? errorText!
                                      : state.t(
                                          'meeting_mic_dialog_denied_banner',
                                        ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: c.danger,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Visual Guide Box: Where to Allow Microphone
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.field,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              state.t('meeting_mic_dialog_guide_heading'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Stylized visual locator (Browser address bar on Web / App Settings path on Mobile)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.line),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.field,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 24,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: c.accent,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Icon(
                                            kIsWeb
                                                ? Icons.tune_rounded
                                                : Icons.settings_rounded,
                                            size: 14,
                                            color: c.onAccent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            kIsWeb
                                                ? 'releasetoday.online/meeting'
                                                : 'Settings → Release Today → Microphone',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontFamily:
                                                  AppTheme.monoFontFamily,
                                              fontFamilyFallback: AppTheme
                                                  .monoFontFamilyFallback,
                                              color: c.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '↑ ${state.t(kIsWeb ? 'meeting_mic_dialog_address_bar_hint' : 'meeting_mic_dialog_mobile_guide_hint')}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.ink,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.mic_rounded,
                                              size: 13,
                                              color: c.ink,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Allow',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: c.ink,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 12),
                            _GuideStepRow(
                              number: '1',
                              text: state.t('meeting_mic_dialog_step_1'),
                            ),
                            const SizedBox(height: 8),
                            _GuideStepRow(
                              number: '2',
                              text: state.t('meeting_mic_dialog_step_2'),
                            ),
                            const SizedBox(height: 8),
                            _GuideStepRow(
                              number: '3',
                              text: state.t('meeting_mic_dialog_step_3'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  decoration: BoxDecoration(
                    color: c.field.withAlpha(128),
                    border: Border(top: BorderSide(color: c.line)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: requesting ? null : onClose,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.ink,
                          backgroundColor: c.surface,
                          side: BorderSide(color: c.line),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          state.t('meeting_mic_dialog_later_btn'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!kIsWeb &&
                          isPermanentlyDenied &&
                          onOpenSettings != null)
                        OutlinedButton.icon(
                          onPressed: requesting ? null : onOpenSettings,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.ink,
                            backgroundColor: c.surface,
                            side: BorderSide(color: c.line),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.settings_outlined, size: 16),
                          label: Text(
                            state.t('meeting_mic_dialog_open_settings_btn'),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (!isUnsupported)
                        FilledButton.icon(
                          onPressed: requesting ? null : onRequestPermission,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.accent,
                            foregroundColor: c.onAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: requesting
                              ? SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.onAccent,
                                  ),
                                )
                              : const Icon(Icons.mic_rounded, size: 17),
                          label: Text(
                            requesting
                                ? state.t('meeting_mic_dialog_requesting_btn')
                                : isDenied
                                    ? state.t('meeting_mic_dialog_retry_btn')
                                    : state.t('meeting_mic_dialog_allow_btn'),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideStepRow extends StatelessWidget {
  const _GuideStepRow({
    required this.number,
    required this.text,
  });

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: c.surface,
            shape: BoxShape.circle,
            border: Border.all(color: c.line),
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: c.muted,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}
