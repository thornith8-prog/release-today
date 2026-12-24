import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../core/translations.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../utils/adsense_meta_reader.dart';
import '../utils/profile_utils.dart';
import '../widgets/ai_assistant_icon.dart';
import '../widgets/christmas_decor.dart';
import '../widgets/editorial_icons.dart';

class SettingScreen extends StatelessWidget {
  const SettingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;
    final isTwoCol = width >= 740;
    final showAdSenseVerification = state.user != null &&
        canViewAdminTools(
          state.userProfile,
          fallbackRole: AuthStorage.userSummary?.role,
        );

    final cards = <Widget>[
      _LanguageCard(state: state),
      _AppearanceCard(state: state),
      _MemoryCard(state: state),
      _PoliciesCard(state: state),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isWide ? 32 : 16,
        26,
        isWide ? 32 : 16,
        56,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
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
              const SizedBox(height: 24),
              if (isTwoCol)
                Column(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 18),
                          Expanded(child: cards[1]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: 18),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 16),
                      cards[i],
                    ],
                  ],
                ),
              if (showAdSenseVerification) ...[
                const SizedBox(height: 18),
                _AdSenseVerificationCard(state: state),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsCardShell extends StatelessWidget {
  const _SettingsCardShell({
    this.icon,
    this.iconWidget,
    required this.title,
    required this.description,
    required this.child,
  }) : assert(icon != null || iconWidget != null);

  final IconData? icon;
  final Widget? iconWidget;
  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: c.line),
                ),
                alignment: Alignment.center,
                child: iconWidget ?? Icon(icon!, size: 18, color: c.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _OptionChipButton extends StatelessWidget {
  const _OptionChipButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.iconWidget,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? iconWidget;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? c.accent : c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconWidget != null) ...[
              iconWidget!,
              const SizedBox(width: 7),
            ] else if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: active ? c.badge : c.muted,
              ),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? c.badge : c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return _SettingsCardShell(
      icon: Icons.language_rounded,
      title: state.t('language'),
      description: state.t('setting_language_desc'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _OptionChipButton(
            label: '${state.t('english')} (EN)',
            active: state.language == LanguageCode.en,
            onTap: () => state.setLanguage(LanguageCode.en),
          ),
          _OptionChipButton(
            label: '${state.t('khmer')} (KM)',
            active: state.language == LanguageCode.km,
            onTap: () => state.setLanguage(LanguageCode.km),
          ),
        ],
      ),
    );
  }
}

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _SettingsCardShell(
      iconWidget: ThemeSystemIcon(size: 18, color: c.accent, active: true),
      title: state.t('appearance'),
      description: state.t('setting_theme_desc'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _OptionChipButton(
                label: state.t('theme_system'),
                iconWidget: ThemeSystemIcon(
                  size: 16,
                  active: state.themePreference == ThemePreference.system,
                  color: state.themePreference == ThemePreference.system
                      ? c.badge
                      : c.muted,
                ),
                active: state.themePreference == ThemePreference.system,
                onTap: () => state.setThemePreference(ThemePreference.system),
              ),
              _OptionChipButton(
                label: state.t('theme_light'),
                iconWidget: ThemeSunIcon(
                  size: 16,
                  active: state.themePreference == ThemePreference.light,
                  color: state.themePreference == ThemePreference.light
                      ? c.badge
                      : c.muted,
                ),
                active: state.themePreference == ThemePreference.light,
                onTap: () => state.setThemePreference(ThemePreference.light),
              ),
              _OptionChipButton(
                label: state.t('theme_dark'),
                iconWidget: ThemeMoonIcon(
                  size: 16,
                  active: state.themePreference == ThemePreference.dark,
                  color: state.themePreference == ThemePreference.dark
                      ? c.badge
                      : c.muted,
                ),
                active: state.themePreference == ThemePreference.dark,
                onTap: () => state.setThemePreference(ThemePreference.dark),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const ChristmasHollyMark(size: 16),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              state.t('christmas_theme_title'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        state.t('christmas_theme_desc'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch.adaptive(
                  value: state.christmasTheme,
                  activeColor: c.accent,
                  onChanged: (value) => state.setChristmasTheme(value),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _SettingsCardShell(
      icon: Icons.auto_stories_outlined,
      title: state.t('setting_coming_soon_title'),
      description: state.t('setting_coming_soon_desc'),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          FilledButton.icon(
            onPressed: () => state.openPage(AppRouteType.memory),
            style: FilledButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.onAccent,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 11,
              ),
            ),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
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
                horizontal: 18,
                vertical: 11,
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
    );
  }
}

class _PoliciesCard extends StatelessWidget {
  const _PoliciesCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = <(String, AppRouteType)>[
      (state.t('about_us'), AppRouteType.about),
      (state.t('what_we_do'), AppRouteType.whatWeDo),
      (state.t('privacy_policy'), AppRouteType.privacy),
      (state.t('terms_conditions'), AppRouteType.terms),
    ];

    return _SettingsCardShell(
      icon: Icons.verified_user_outlined,
      title: state.t('setting_policies_title'),
      description: state.t('setting_policies_desc'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: items.map((entry) {
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => state.openPage(entry.$2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.line),
              ),
              child: Text(
                entry.$1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AdSenseVerificationCard extends StatefulWidget {
  const _AdSenseVerificationCard({required this.state});

  final AppState state;

  @override
  State<_AdSenseVerificationCard> createState() =>
      _AdSenseVerificationCardState();
}

class _AdSenseVerificationCardState extends State<_AdSenseVerificationCard> {
  AdsTxtCheckResult? _adsTxtCheck;
  bool _checking = false;
  late AdSenseVerificationReport _report;

  @override
  void initState() {
    super.initState();
    _report = _buildReport();
    _runCheck();
  }

  @override
  void didUpdateWidget(covariant _AdSenseVerificationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.adsConfig?.publisherId !=
            widget.state.adsConfig?.publisherId ||
        oldWidget.state.adsConfig?.headScriptCode !=
            widget.state.adsConfig?.headScriptCode) {
      setState(() {
        _report = _buildReport();
      });
    }
  }

  AdSenseVerificationReport _buildReport() {
    return verifyAdSenseMetaTag(
      config: widget.state.adsConfig,
      expectedClientId: kDefaultAdSenseClient,
      metaTagContent: kIsWeb ? readAdSenseMetaTagContent() : null,
      isWebPlatform: kIsWeb,
    );
  }

  Future<void> _runCheck() async {
    setState(() {
      _checking = true;
      _report = _buildReport();
    });
    AdsTxtCheckResult result =
        const AdsTxtCheckResult(status: AdSenseCheckStatus.unavailable);
    final uri = resolveAdsTxtUri();
    if (uri != null) {
      try {
        final response =
            await http.get(uri).timeout(const Duration(seconds: 6));
        if (response.statusCode == 200) {
          final body = response.body;
          if (RegExp(r'^\s*<!doctype\s+html', caseSensitive: false)
                  .hasMatch(body) ||
              RegExp(r'^\s*<html', caseSensitive: false).hasMatch(body)) {
            result =
                const AdsTxtCheckResult(status: AdSenseCheckStatus.missing);
          } else {
            result = parseAdsTxtForPublisher(body, kDefaultAdSenseClient);
          }
        } else {
          result = const AdsTxtCheckResult(status: AdSenseCheckStatus.missing);
        }
      } catch (_) {
        result =
            const AdsTxtCheckResult(status: AdSenseCheckStatus.unavailable);
      }
    }
    if (!mounted) return;
    setState(() {
      _adsTxtCheck = result;
      _checking = false;
    });
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    widget.state.showToast(
      widget.state.t('adsense_verify_copied'),
      type: ToastType.success,
    );
  }

  AdSenseCheckStatus get _overallStatus {
    if (_report.overallStatus == AdSenseCheckStatus.mismatch ||
        _adsTxtCheck?.status == AdSenseCheckStatus.mismatch) {
      return AdSenseCheckStatus.mismatch;
    }
    if (_report.overallStatus == AdSenseCheckStatus.missing ||
        _adsTxtCheck?.status == AdSenseCheckStatus.missing) {
      return AdSenseCheckStatus.missing;
    }
    return AdSenseCheckStatus.verified;
  }

  Widget _statusPill(
    BuildContext context,
    AdSenseCheckStatus status, {
    bool checking = false,
  }) {
    final c = context.colors;
    final state = widget.state;

    if (checking) {
      return _pillContainer(
        bg: c.surface,
        border: c.line,
        fg: c.muted,
        icon: Icons.sync_rounded,
        label: state.t('adsense_verify_status_checking'),
      );
    }

    switch (status) {
      case AdSenseCheckStatus.verified:
        return _pillContainer(
          bg: const Color(0xFF10B981).withAlpha(28),
          border: const Color(0xFF10B981).withAlpha(90),
          fg: context.isDarkMode
              ? const Color(0xFF6EE7B7)
              : const Color(0xFF047857),
          icon: Icons.check_circle_outline_rounded,
          label: state.t('adsense_verify_status_verified'),
        );
      case AdSenseCheckStatus.mismatch:
        return _pillContainer(
          bg: const Color(0xFFF59E0B).withAlpha(28),
          border: const Color(0xFFF59E0B).withAlpha(90),
          fg: context.isDarkMode
              ? const Color(0xFFFCD34D)
              : const Color(0xFFB45309),
          icon: Icons.warning_amber_rounded,
          label: state.t('adsense_verify_status_mismatch'),
        );
      case AdSenseCheckStatus.missing:
        return _pillContainer(
          bg: c.danger.withAlpha(26),
          border: c.danger.withAlpha(90),
          fg: c.danger,
          icon: Icons.error_outline_rounded,
          label: state.t('adsense_verify_status_missing'),
        );
      case AdSenseCheckStatus.defaultFallback:
        return _pillContainer(
          bg: c.surface,
          border: c.line,
          fg: c.muted,
          icon: Icons.info_outline_rounded,
          label: state.t('adsense_verify_status_default'),
        );
      case AdSenseCheckStatus.unavailable:
        return _pillContainer(
          bg: c.surface,
          border: c.line,
          fg: c.muted,
          icon: Icons.cloud_off_outlined,
          label: state.t('adsense_verify_status_unavailable'),
        );
    }
  }

  Widget _pillContainer({
    required Color bg,
    required Color border,
    required Color fg,
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkRow(
    BuildContext context, {
    required String title,
    required String detail,
    required Widget badge,
  }) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: AppTheme.monoFontFamily,
                    fontFamilyFallback: AppTheme.monoFontFamilyFallback,
                    color: c.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          badge,
        ],
      ),
    );
  }

  Widget _copyChip(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.copy_rounded, size: 13.5, color: c.muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = widget.state;

    final metaDetail = kIsWeb
        ? 'google-adsense-account: ${_report.metaClientId ?? '—'}'
        : '${state.t('adsense_verify_meta_native_note')} (${_report.expectedClientId})';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: c.line),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    state.t('adsense_verify_title'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _statusPill(
                    context,
                    _overallStatus,
                    checking: _checking && _adsTxtCheck == null,
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: _checking ? null : _runCheck,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: _checking ? c.muted : c.ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            state.t('adsense_verify_recheck'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _checking ? c.muted : c.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            state.t('adsense_verify_desc'),
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.line),
            ),
            child: Column(
              children: [
                _checkRow(
                  context,
                  title: state.t('adsense_verify_meta_label'),
                  detail: metaDetail,
                  badge: _statusPill(context, _report.metaTagStatus),
                ),
                Divider(height: 1, color: c.line),
                _checkRow(
                  context,
                  title: state.t('adsense_verify_adstxt_label'),
                  detail: _adsTxtCheck?.matchedLine ?? _report.adsTxtEntry,
                  badge: _statusPill(
                    context,
                    _adsTxtCheck?.status ?? AdSenseCheckStatus.unavailable,
                    checking: _checking && _adsTxtCheck == null,
                  ),
                ),
                Divider(height: 1, color: c.line),
                _checkRow(
                  context,
                  title: state.t('adsense_verify_config_label'),
                  detail: _report.configClientId ?? _report.expectedClientId,
                  badge: _statusPill(context, _report.configStatus),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _copyChip(
                context,
                label: state.t('adsense_verify_copy_id'),
                onTap: () => _copy(_report.expectedClientId),
              ),
              _copyChip(
                context,
                label: state.t('adsense_verify_copy_meta'),
                onTap: () => _copy(_report.metaTagHtml),
              ),
              _copyChip(
                context,
                label: state.t('adsense_verify_copy_adstxt'),
                onTap: () => _copy(_report.adsTxtEntry),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

