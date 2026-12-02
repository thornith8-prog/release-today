import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/home_controller.dart';
import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/news_card.dart';
import '../../widgets/partner_circle.dart';
import '../../widgets/status_views.dart';

/// Full HomePage matching React:
/// - Latest news horizontal carousel + "More" action
/// - Truth by partner horizontal strip
/// - Chat AI focal greeting with BrandLogo + 4 bilingual clickable starter prompts
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onOpenMore,
    required this.onOpenArticle,
    required this.onSubmitPrompt,
  });

  final VoidCallback onOpenMore;
  final ValueChanged<ArticleData> onOpenArticle;
  final ValueChanged<String> onSubmitPrompt;

  static const List<String> _starterKeys = [
    'starter_prompt_1',
    'starter_prompt_2',
    'starter_prompt_3',
    'starter_prompt_4',
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final home = Get.find<HomeController>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 640;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(isWide ? 24 : 12, 16, isWide ? 24 : 12, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1060),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Latest News Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'the_latest_news'.tr,
                      style: TextStyle(
                        fontSize: isWide ? 22 : 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: p.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onOpenMore,
                    child: Text(
                      'more'.tr,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.badge,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Latest News Carousel
              Obx(() {
                final loading = home.isLoading.value;
                final err = home.error.value;
                final articles = home.articles;

                if (loading && articles.isEmpty) {
                  return const LoadingView(height: 180);
                }
                if (err != null && articles.isEmpty) {
                  return ErrorView(message: err, onRetry: home.loadArticles);
                }
                if (articles.isEmpty) {
                  return const LoadingView(height: 180);
                }

                return SizedBox(
                  height: isWide ? 204 : 172,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: articles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (_, idx) => SizedBox(
                      width: screenWidth >= 1024
                          ? 290
                          : isWide
                              ? 260
                              : 220,
                      child: NewsCard(
                        article: articles[idx],
                        onTap: () => onOpenArticle(articles[idx]),
                      ),
                    ),
                  ),
                );
              }),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1, color: p.line),
              ),

              // Partners
              Text(
                'truth_by_partner'.tr,
                style: TextStyle(
                  fontSize: isWide ? 22 : 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 10),
              Obx(() {
                if (home.partnersLoading.value) {
                  return const LoadingView(height: 70);
                }
                if (home.partnersError.value != null) {
                  return ErrorView(
                    message: home.partnersError.value!,
                    onRetry: home.loadPartners,
                  );
                }
                if (home.partners.isEmpty) return const SizedBox.shrink();

                return SizedBox(
                  height: 70,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: home.partners.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, idx) =>
                        PartnerCircle(partner: home.partners[idx]),
                  ),
                );
              }),

              // Chat AI Focal Hero + Starter Prompts
              Padding(
                padding: EdgeInsets.symmetric(vertical: isWide ? 40 : 28),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.line),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const BrandLogo(size: 48),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'find_latest_news'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: screenWidth >= 1024
                            ? 36
                            : isWide
                                ? 30
                                : 24,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        letterSpacing: -0.3,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(
                        'ai_news_subtitle'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: p.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final twoCols = constraints.maxWidth >= 560;
                          final itemWidth = twoCols
                              ? (constraints.maxWidth - 10) / 2
                              : constraints.maxWidth;

                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: _starterKeys.map((key) {
                              final prompt = key.tr;
                              return SizedBox(
                                width: itemWidth,
                                child: InkWell(
                                  onTap: () => onSubmitPrompt(prompt),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: p.line),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            prompt,
                                            softWrap: true,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                              height: 1.35,
                                              color: p.ink,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.north_east_rounded,
                                          size: 16,
                                          color: p.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
