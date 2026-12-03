import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../widgets/brand_logo.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/news_card.dart';
import '../widgets/partner_circle.dart';
import '../widgets/prompt_search_bar.dart';
import '../widgets/status_views.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;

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
        padding: EdgeInsets.fromLTRB(
          isWide ? 28 : 16,
          isWide ? 36 : 24,
          isWide ? 28 : 16,
          40,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero AI Search Prompt Section
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Column(
                        children: [
                          const BrandLogo(size: 46),
                          const SizedBox(height: 14),
                          Text(
                            state.t('find_latest_news'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: isWide ? 32 : 25,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              letterSpacing: -0.5,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.t('ai_news_subtitle'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              color: c.muted,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 22),
                          PromptSearchBar(
                            showHint: isWide,
                            onSubmit: (q) => state.openResults(query: q),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: starters.map((prompt) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => state.openResults(query: prompt),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.field,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: c.line),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.search_rounded,
                                        size: 14,
                                        color: c.muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        prompt,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: c.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),
                  const DisplayAdSlot(placement: AdPlacementArea.homeBanner),
                  const SizedBox(height: 22),

                  // Latest News Section Header
                  Row(
                    children: [
                      Text(
                        state.t('the_latest_news'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => state.openPage(AppRouteType.more),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.t('more'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: c.ink,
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
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: c.field,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.line),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        state.t('no_articles_available'),
                        style: TextStyle(fontSize: 13.5, color: c.muted),
                      ),
                    )
                  else
                    SizedBox(
                      height: 244,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: state.homeArticles.length.clamp(0, 12),
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, index) {
                          return NewsCard(article: state.homeArticles[index]);
                        },
                      ),
                    ),

                  const SizedBox(height: 30),

                  // Truth by partner section
                  Text(
                    state.t('truth_by_partner'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (state.partnersLoading && state.partners.isEmpty)
                    const ShimmerPartnerRow()
                  else if (state.partnersError != null && state.partners.isEmpty)
                    ErrorView(
                      message: state.partnersError!,
                      onRetry: () => state.refreshPartners(silent: false),
                    )
                  else
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: state.partners.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          return PartnerCircle(partner: state.partners[index]);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
