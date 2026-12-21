import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../utils/reading_utils.dart';
import '../widgets/article_bookmark_button.dart';
import '../widgets/article_image.dart';
import '../widgets/article_share_button.dart';
import '../widgets/pill_button.dart';

enum _SavedTab { saved, history }

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  final TextEditingController _filterCtrl = TextEditingController();
  _SavedTab _tab = _SavedTab.saved;
  String _query = '';

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmClearHistory(BuildContext context, AppState state) async {
    final c = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.line),
          ),
          title: Text(
            state.t('clear_history_confirm_title'),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          content: Text(
            state.t('clear_history_confirm_desc'),
            style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(state.t('cancel'), style: TextStyle(color: c.muted)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(state.t('clear_history')),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      state.clearReadingHistory();
      state.showToast(state.t('history_cleared_toast'), type: ToastType.info);
    }
  }

  bool _matchesQuery(ArticleData article, String q) {
    if (q.isEmpty) return true;
    final hay =
        '${article.title ?? ''} ${article.summary ?? ''} ${article.source ?? ''}'
            .toLowerCase();
    return hay.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.appState;
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final normalized = _query.trim().toLowerCase();

    final savedItems = state.savedArticles
        .where((e) => _matchesQuery(e.article, normalized))
        .toList();
    final historyItems = state.readingHistory
        .where((e) => _matchesQuery(e.article, normalized))
        .toList();

    final hasSourceItems = _tab == _SavedTab.saved
        ? state.savedArticles.isNotEmpty
        : state.readingHistory.isNotEmpty;
    final itemCount =
        _tab == _SavedTab.saved ? savedItems.length : historyItems.length;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(isWide ? 28 : 14, 22, isWide ? 28 : 14, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.accentSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.accent.withAlpha(70)),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.bookmark_rounded,
                            size: 20,
                            color: c.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 560 : 260,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.t('saved_library'),
                                style: TextStyle(
                                  fontSize: isWide ? 26 : 21,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                state.t('saved_library_subtitle'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: c.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_tab == _SavedTab.history &&
                        state.readingHistory.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _confirmClearHistory(context, state),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.danger,
                          side: BorderSide(color: c.line),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: Text(
                          state.t('clear_history'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Tabs + Filter
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: c.field,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _TabButton(
                          label: state.t('saved_tab'),
                          count: state.savedArticles.length,
                          icon: Icons.bookmark_outline_rounded,
                          selected: _tab == _SavedTab.saved,
                          onTap: () => setState(() => _tab = _SavedTab.saved),
                        ),
                        const SizedBox(width: 4),
                        _TabButton(
                          label: state.t('history_tab'),
                          count: state.readingHistory.length,
                          icon: Icons.history_rounded,
                          selected: _tab == _SavedTab.history,
                          onTap: () => setState(() => _tab = _SavedTab.history),
                        ),
                      ],
                    ),
                  ),
                  if (hasSourceItems)
                    SizedBox(
                      width: isWide ? 290 : double.infinity,
                      child: TextField(
                        controller: _filterCtrl,
                        onChanged: (val) => setState(() => _query = val),
                        style: TextStyle(fontSize: 13.5, color: c.ink),
                        decoration: InputDecoration(
                          hintText: state.t('saved_filter_placeholder'),
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: c.muted,
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: c.muted,
                                  ),
                                  onPressed: () {
                                    _filterCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 18),

              // Content
              if (!hasSourceItems)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 44,
                  ),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _tab == _SavedTab.saved
                              ? Icons.bookmark_border_rounded
                              : Icons.history_rounded,
                          size: 24,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        state.t(
                          _tab == _SavedTab.saved
                              ? 'saved_empty_title'
                              : 'history_empty_title',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Text(
                          state.t(
                            _tab == _SavedTab.saved
                                ? 'saved_empty_desc'
                                : 'history_empty_desc',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: c.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      PillButton(
                        label: state.t('browse_latest_news'),
                        icon: Icons.newspaper_rounded,
                        variant: PillButtonVariant.primary,
                        onPressed: () => state.openPage(AppRouteType.more),
                      ),
                    ],
                  ),
                )
              else if (itemCount == 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 34,
                  ),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.line),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    state.t('no_results_title_query', {'query': _query.trim()}),
                    style: TextStyle(fontSize: 13.5, color: c.muted),
                  ),
                )
              else
                Column(
                  children: List.generate(itemCount, (idx) {
                    final isSavedTab = _tab == _SavedTab.saved;
                    final article = isSavedTab
                        ? savedItems[idx].article
                        : historyItems[idx].article;
                    final ts = isSavedTab
                        ? savedItems[idx].savedAtMs
                        : historyItems[idx].readAtMs;
                    final rel = formatRelativeTime(ts, state.language);
                    final mins = estimateReadingMinutes(article);
                    final title = (article.title ?? '').trim().isNotEmpty
                        ? article.title!.trim()
                        : state.t('article');
                    final summary = (article.summary ?? '').trim();
                    final source = (article.source ?? '').trim();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => state.openArticle(article),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.line),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ArticleImage(
                                imageUrl: article.imageUrl,
                                width: isWide ? 136 : 92,
                                height: isWide ? 94 : 76,
                                borderRadius: BorderRadius.circular(12),
                                memCacheWidth: 320,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: c.ink,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        ArticleBookmarkButton(
                                          article: article,
                                          compact: true,
                                        ),
                                        const SizedBox(width: 6),
                                        ArticleShareButton(
                                          article: article,
                                          compact: true,
                                        ),
                                        if (!isSavedTab) ...[
                                          const SizedBox(width: 4),
                                          Tooltip(
                                            message: state
                                                .t('remove_from_history'),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              onTap: () => state
                                                  .removeHistoryItem(article),
                                              child: Container(
                                                width: 30,
                                                height: 30,
                                                alignment: Alignment.center,
                                                child: Icon(
                                                  Icons.close_rounded,
                                                  size: 16,
                                                  color: c.muted,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (summary.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        summary,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: c.muted,
                                          height: 1.45,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (source.isNotEmpty)
                                          Text(
                                            source,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: c.badge,
                                            ),
                                          ),
                                        Text(
                                          state.t(
                                            isSavedTab
                                                ? 'saved_at_label'
                                                : 'read_at_label',
                                            {'time': rel},
                                          ),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.muted,
                                          ),
                                        ),
                                        Text(
                                          '· ${state.t('min_read', {'min': mins})}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.muted,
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
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.count,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.card : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected
              ? Border.all(color: c.line)
              : Border.all(color: Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? c.accent : c.muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? c.ink : c.muted,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
