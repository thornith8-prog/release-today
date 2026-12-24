import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/storage.dart';
import '../models/models.dart';
import '../services/repositories.dart';
import '../state/app_state.dart';

class _SettingHtmlScreen extends StatefulWidget {
  const _SettingHtmlScreen({
    required this.slug,
    required this.titleKey,
    required this.fallbackHtml,
  });

  final String slug;
  final String titleKey;
  final String fallbackHtml;

  @override
  State<_SettingHtmlScreen> createState() => _SettingHtmlScreenState();
}

class _SettingHtmlScreenState extends State<_SettingHtmlScreen> {
  SettingItem? _setting;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _setting = SettingsStorage.getBySlug(widget.slug);
    _refresh();
  }

  Future<void> _refresh() async {
    if (_setting == null) {
      setState(() => _loading = true);
    }
    final latest = await NewsRepository.fetchSettingBySlug(widget.slug);
    if (!mounted) return;
    setState(() {
      if (latest != null) _setting = latest;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final title = (_setting?.title.trim().isNotEmpty ?? false)
        ? _setting!.title.trim()
        : state.t(widget.titleKey);
    final html = (_setting?.contentHtml.trim().isNotEmpty ?? false)
        ? _setting!.contentHtml
        : widget.fallbackHtml;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 16),
                if (_loading && _setting == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: c.accent,
                      ),
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.line),
                    ),
                    child: HtmlWidget(
                      html,
                      textStyle: TextStyle(
                        fontSize: 15,
                        color: c.ink,
                        height: 1.65,
                      ),
                      onTapUrl: (url) async {
                        final safe = toSafeHttpUrl(url);
                        if (safe == null) return false;
                        return launchUrl(
                          Uri.parse(safe),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SettingHtmlScreen(
      slug: 'about-us',
      titleKey: 'about_us',
      fallbackHtml:
          '<p><strong>Release Today</strong> brings together verified breaking headlines, trusted media partners, and AI-assisted topic search in Khmer and English.</p>',
    );
  }
}

class WhatWeDoScreen extends StatelessWidget {
  const WhatWeDoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SettingHtmlScreen(
      slug: 'what-we-do',
      titleKey: 'what_we_do',
      fallbackHtml:
          '<p>We aggregate, organize, and surface timely reporting across partner newsrooms so readers can search topics, verify sources, and stay informed faster.</p>',
    );
  }
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SettingHtmlScreen(
      slug: 'terms',
      titleKey: 'terms_conditions',
      fallbackHtml:
          '<p>By accessing or using Release Today (releasetoday.online), you agree to comply with these Terms &amp; Conditions and all applicable laws governing digital publishing and research.</p>',
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SettingHtmlScreen(
      slug: 'privacy',
      titleKey: 'privacy_policy',
      fallbackHtml:
          '<p>Release Today respects reader privacy and handles personal preferences transparently. This policy explains what information may be processed when you browse articles, save topics, or sign in.</p>',
    );
  }
}
