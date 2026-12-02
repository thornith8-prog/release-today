import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/more_controller.dart';
import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../widgets/result_tile.dart';
import '../../widgets/status_views.dart';

/// Complete MorePage matching React:
/// - Single-elevation bordered container (`maxWidth: 900`)
/// - Responsive multi-line `ResultTile` with unclamped titles
/// - `ShimmerResultList` initial skeleton + infinite-scroll loading indicator
class MorePage extends StatefulWidget {
  const MorePage({
    super.key,
    required this.onOpenArticle,
  });

  final ValueChanged<ArticleData> onOpenArticle;

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  final ScrollController _scrollController = ScrollController();
  final MoreController _controller = Get.find<MoreController>();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent - pos.pixels <= 220) {
      _controller.loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 640;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(isWide ? 24 : 12, 16, isWide ? 24 : 12, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Obx(() {
            final articles = _controller.articles;
            final isLoading = _controller.isLoading.value;
            final isLoadingMore = _controller.isLoadingMore.value;
            final error = _controller.error.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'more_news'.tr,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: isWide ? 24 : 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                          color: p.ink,
                        ),
                      ),
                    ),
                    if (error != null && articles.isNotEmpty)
                      TextButton.icon(
                        onPressed: _controller.loadMore,
                        icon: Icon(Icons.refresh_rounded, size: 16, color: p.badge),
                        label: Text('retry'.tr, style: TextStyle(color: p.badge)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (isLoading && articles.isEmpty)
                  const ShimmerResultList()
                else if (error != null && articles.isEmpty)
                  ErrorView(
                    message: error,
                    onRetry: () => _controller.loadFirst(force: true),
                  )
                else if (articles.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 40,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.line),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.article_outlined, size: 44, color: p.muted),
                        const SizedBox(height: 10),
                        Text(
                          'no_articles_available'.tr,
                          style: TextStyle(fontSize: 14, color: p.ink),
                        ),
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: () => _controller.loadFirst(force: true),
                          icon: Icon(Icons.refresh_rounded, size: 16, color: p.badge),
                          label: Text('retry'.tr, style: TextStyle(color: p.badge)),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.line),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: articles.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: p.line.withValues(alpha: 0.6),
                      ),
                      itemBuilder: (_, idx) => ResultTile(
                        article: articles[idx],
                        onTap: () => widget.onOpenArticle(articles[idx]),
                      ),
                    ),
                  ),
                if (isLoadingMore && articles.isNotEmpty)
                  const LoadingView(height: 76),
              ],
            );
          }),
        ),
      ),
    );
  }
}
