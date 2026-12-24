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
      fallbackHtml: '''
<h2>About Release Today</h2>
<p>Release Today is an independent news discovery, editorial curation, and search platform covering Cambodia, Southeast Asia, and international affairs.</p>
<p>Founded to connect readers with reliable journalism across regional and global newsrooms, Release Today pairs structured indexing with transparent publisher attribution so every story links directly to its originating news outlet.</p>
<h3>Editorial Mission</h3>
<ul>
  <li>Highlight verified reporting from accredited domestic and international publications.</li>
  <li>Preserve clear source attribution, timestamps, and direct canonical outbound links for every indexed report.</li>
  <li>Empower readers to research unfolding economic, policy, technology, and civic topics through structured topic tracking.</li>
</ul>
<h3>Media Partner Network</h3>
<p>We collaborate with regional publishers, research initiatives, and industry media portals to surface timely coverage across business, digital transformation, clean energy, and diplomacy.</p>
''',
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
      fallbackHtml: '''
<h2>What We Do</h2>
<p>Release Today aggregates, categorizes, and summarizes verified journalism from trusted publications so readers can track complex stories without losing sight of primary reporting.</p>
<h3>Core Capabilities</h3>
<ul>
  <li><strong>Verified News Feed:</strong> Continuously updated English and regional coverage organized by freshness, topical relevance, and publisher credibility.</li>
  <li><strong>Cross-Source Topic Research:</strong> Search across thousands of archived and breaking articles to compare coverage across outlets.</li>
  <li><strong>Daily Briefings &amp; Topic Tracking:</strong> Follow evolving policy, technology, and economic stories in dedicated topic notebooks and morning/evening digests.</li>
  <li><strong>Direct Publisher Referrals:</strong> Every article view promotes the primary source newsroom and provides one-click access to read the complete original publication.</li>
</ul>
''',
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
      fallbackHtml: '''
<h2>Terms &amp; Conditions</h2>
<p>By accessing or using Release Today (releasetoday.online), you agree to comply with these Terms &amp; Conditions and all applicable laws governing digital publishing and research.</p>
<h3>Editorial Content &amp; Attribution</h3>
<ul>
  <li>Summaries, headlines, and metadata indexed on Release Today are provided for informational and news-discovery purposes.</li>
  <li>All copyrights and primary reporting remain the intellectual property of their respective originating publishers and authors.</li>
  <li>Users must respect third-party publisher terms when visiting external source URLs linked from Release Today.</li>
</ul>
<h3>Acceptable Use</h3>
<p>Automated scraping that disrupts service stability, unauthorized redistribution of proprietary API responses, and misuse of search or summarization endpoints for unlawful activity are strictly prohibited. We may update these terms periodically to reflect product or compliance improvements.</p>
''',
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
      fallbackHtml: '''
<h2>Privacy Policy</h2>
<p>Release Today respects reader privacy and handles personal preferences transparently. This policy explains what information may be processed when you browse articles, save topics, or sign in.</p>
<h3>Information We Collect &amp; How It Is Used</h3>
<ul>
  <li><strong>Browsing &amp; Preferences:</strong> Display language, theme mode, and reading cache are stored locally in your browser to keep pages fast and accessible offline.</li>
  <li><strong>Account &amp; Saved Topics:</strong> If you sign in, your account identifier, saved research topics, and explicit personalization preferences are stored securely to sync across sessions.</li>
  <li><strong>Advertising &amp; Cookies:</strong> Where eligible publisher pages display Google AdSense units, third-party cookies or local storage may be used to measure performance and serve relevant ads in accordance with Google publisher policies.</li>
</ul>
<h3>Your Controls</h3>
<p>You can clear local reading caches, reset learned personalization signals on the Memory &amp; Personalization page, delete saved topics at any time, or contact our team with data deletion requests.</p>
''',
    );
  }
}
