import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../state/app_state.dart';
import '../utils/ads_utils.dart';
import '../widgets/display_ad_slot.dart';
import '../widgets/news_card.dart';
import '../widgets/status_views.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 1100
        ? 3
        : width >= 640
            ? 2
            : 1;

    return RefreshIndicator(
      color: c.accent,
      onRefresh: () => state.refreshHomeData(silent: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed:
                            state.canGoBack ? state.goBack : state.goHome,
                        icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        state.t('more_news'),
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const DisplayAdSlot(placement: AdPlacementArea.homeBanner),
                  const SizedBox(height: 14),

                  if (state.homeLoading && state.homeArticles.isEmpty)
                    const ShimmerResultList(count: 6)
                  else if (state.homeError != null &&
                      state.homeArticles.isEmpty)
                    ErrorView(
                      message: state.homeError!,
                      onRetry: () => state.refreshHomeData(silent: false),
                    )
                  else if (state.homeArticles.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          state.t('no_articles_available'),
                          style: TextStyle(color: c.muted),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.homeArticles.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        mainAxisExtent: 250,
                      ),
                      itemBuilder: (context, index) {
                        return NewsCard(
                          article: state.homeArticles[index],
                          width: null,
                          height: 250,
                        );
                      },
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
