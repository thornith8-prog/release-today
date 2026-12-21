import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../dialogs/partner_detail_dialog.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../widgets/brand_logo.dart';
import '../widgets/christmas_decor.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/news_card.dart';
import '../widgets/partner_circle.dart';
import '../widgets/status_views.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _carouselCtrl = ScrollController();

  @override
  void dispose() {
    _carouselCtrl.dispose();
    super.dispose();
  }

  void _scrollCarousel(double delta) {
    if (!_carouselCtrl.hasClients) return;
    final pos = _carouselCtrl.position;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _carouselCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;
    final isTwoColPrompts = width >= 560;

    final starters = [
      state.t('starter_prompt_1'),
      state.t('starter_prompt_2'),
      state.t('starter_prompt_3'),
      state.t('starter_prompt_4'),
    ];

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () async {
        await Future.wait([
          state.refreshHomeData(silent: false),
          state.refreshPartners(silent: false),
          state.refreshAds(silent: true),
        ]);
      },
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          isWide ? 32 : 14,
          isWide ? 18 : 14,
          isWide ? 32 : 14,
          28,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const DisplayAdSlot(placement: AdPlacementArea.homeBanner),
                  const SizedBox(height: 10),

                  // Latest News Section Header
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          state.t('the_latest_news'),
                          style: TextStyle(
                            fontSize: isWide ? 22 : 18,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      if (isWide && state.homeArticles.length > 3) ...[
                        _CarouselNavButton(
                          icon: Icons.chevron_left_rounded,
                          onTap: () => _scrollCarousel(-320),
                        ),
                        const SizedBox(width: 6),
                        _CarouselNavButton(
                          icon: Icons.chevron_right_rounded,
                          onTap: () => _scrollCarousel(320),
                        ),
                        const SizedBox(width: 8),
                      ],
                      TextButton(
                        onPressed: () => state.openPage(AppRouteType.more),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.t('more'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: c.badge,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: c.badge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (state.homeLoading && state.homeArticles.isEmpty)
                    const ShimmerCarousel()
                  else if (state.homeError != null &&
                      state.homeArticles.isEmpty)
                    ErrorView(
                      message: state.homeError!,
                      onRetry: () => state.refreshHomeData(silent: false),
                    )
                  else if (state.homeArticles.isEmpty)
                    ErrorView(
                      message: state.t('no_articles_available'),
                      onRetry: () => state.refreshHomeData(silent: false),
                    )
                  else
                    Builder(
                      builder: (context) {
                        final hasExactSidebarKey = hasRenderableAdSlot(
                          state.adsConfig,
                          placement: AdPlacementArea.sidebar,
                          slotKey: 'sidebar',
                        );
                        final showSidebarAds = hasExactSidebarKey ||
                            hasRenderableAdSlot(
                              state.adsConfig,
                              placement: AdPlacementArea.sidebar,
                            );
                        final articles = state.homeArticles;
                        final totalCount = showSidebarAds
                            ? articles.length + (articles.length ~/ 2)
                            : articles.length;
                        final cardWidth = isWide ? 286.0 : 228.0;
                        final cardHeight = isWide ? 210.0 : 180.0;

                        return SizedBox(
                          height: isWide ? 216 : 186,
                          child: ListView.separated(
                            controller: _carouselCtrl,
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(bottom: 6),
                            itemCount: totalCount,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, index) {
                              if (showSidebarAds && index % 3 == 2) {
                                return DisplayAdSlot(
                                  placement: AdPlacementArea.sidebar,
                                  slotKey:
                                      hasExactSidebarKey ? 'sidebar' : null,
                                  occurrenceIndex: index ~/ 3,
                                  compact: true,
                                  width: cardWidth,
                                  height: cardHeight,
                                );
                              }
                              final articleIndex = showSidebarAds
                                  ? index - (index ~/ 3)
                                  : index;
                              return NewsCard(
                                article: articles[articleIndex],
                                width: cardWidth,
                                height: cardHeight,
                              );
                            },
                          ),
                        );
                      },
                    ),

                  const SizedBox(height: 16),
                  Divider(color: c.line.withAlpha(200), height: 1),
                  const SizedBox(height: 16),

                  // Corporate Research by Section
                  Text(
                    state.t('truth_by_partner'),
                    style: TextStyle(
                      fontSize: isWide ? 22 : 18,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (state.partnersLoading && state.partners.isEmpty)
                    const ShimmerPartnerRow()
                  else if (state.partnersError != null &&
                      state.partners.isEmpty)
                    ErrorView(
                      message: state.partnersError!,
                      onRetry: () => state.refreshPartners(silent: false),
                    )
                  else if (state.partners.isNotEmpty)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final activePartners = state.partners
                            .where((p) =>
                                p.isActive != false &&
                                ((p.name ?? '').trim().isNotEmpty ||
                                    (p.logoUrl ?? '').trim().isNotEmpty))
                            .toList();
                        if (activePartners.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final cols = constraints.maxWidth >= 860
                            ? 3
                            : constraints.maxWidth >= 560
                                ? 2
                                : 1;
                        const spacing = 12.0;
                        final cardWidth =
                            (constraints.maxWidth - spacing * (cols - 1)) /
                                cols;
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            for (final partner in activePartners)
                              SizedBox(
                                width: cardWidth,
                                child: PartnerCard(
                                  partner: partner,
                                  onTap: () =>
                                      showPartnerDetailDialog(context, partner),
                                ),
                              ),
                          ],
                        );
                      },
                    ),

                  const SizedBox(height: 16),
                  const InFeedAdUnit(),
                  const SizedBox(height: 16),

                  // Centered Editorial Prompt Starter Section (previous layout with Cobalt Neural styling)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: c.line),
                                  boxShadow: [
                                    BoxShadow(
                                      color: c.accent.withAlpha(46),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const BrandLogo(size: 28),
                              ),
                              if (state.christmasTheme)
                                const Positioned(
                                  top: -6,
                                  right: -6,
                                  child: IgnorePointer(
                                    child: ChristmasHollyMark(size: 16),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            state.t('find_latest_news'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isWide ? 28 : 22,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              letterSpacing: -0.4,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Text(
                              state.t('ai_news_subtitle'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: isWide ? 14 : 13,
                                color: c.muted,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (isTwoColPrompts)
                            Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StarterPromptCard(
                                        text: starters[0],
                                        onTap: () => state.openResults(
                                            query: starters[0]),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StarterPromptCard(
                                        text: starters[1],
                                        onTap: () => state.openResults(
                                            query: starters[1]),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StarterPromptCard(
                                        text: starters[2],
                                        onTap: () => state.openResults(
                                            query: starters[2]),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StarterPromptCard(
                                        text: starters[3],
                                        onTap: () => state.openResults(
                                            query: starters[3]),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < starters.length; i++) ...[
                                  _StarterPromptCard(
                                    text: starters[i],
                                    onTap: () =>
                                        state.openResults(query: starters[i]),
                                  ),
                                  if (i < starters.length - 1)
                                    const SizedBox(height: 8),
                                ],
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const DisplayAdSlot(placement: AdPlacementArea.articleBottom),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarouselNavButton extends StatelessWidget {
  const _CarouselNavButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.line),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: c.ink),
      ),
    );
  }
}

class _StarterPromptCard extends StatefulWidget {
  const _StarterPromptCard({
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  State<_StarterPromptCard> createState() => _StarterPromptCardState();
}

class _StarterPromptCardState extends State<_StarterPromptCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _hovered ? c.accentSoft.withAlpha(140) : c.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered ? c.accent.withAlpha(155) : c.line,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(context.isDarkMode ? 48 : 10),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.text,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.north_east_rounded,
                size: 16,
                color: _hovered ? c.accent : c.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
