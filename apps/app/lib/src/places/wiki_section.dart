import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../widgets/async_section.dart';

/// Wikipedia in der Nähe: die passendsten Artikel als durchwischbare
/// Slideshow, auf Wunsch mit Nachbarartikeln aufgefüllt.
class WikiSection extends StatefulWidget {
  const WikiSection({
    super.key,
    required this.source,
    required this.point,
    this.name,
  });

  final WikiSource source;
  final GeoPoint point;
  final String? name;

  @override
  State<WikiSection> createState() => _WikiSectionState();
}

class _WikiSectionState extends State<WikiSection> {
  /// So viele Artikel zeigt die Slideshow sofort.
  static const _initialVisible = 3;

  /// So viele Einträge lassen sich höchstens durchwischen.
  static const _maxVisible = 10;

  /// Höhe einer Seite; längerer Text scrollt darin.
  static const _pageHeight = 176.0;

  final PageController _controller = PageController();
  int _index = 0;

  /// Sichtbare Seiten; `null` heißt: noch nicht aufgeklappt.
  int? _visible;

  Future<List<WikiArticle>> _load() => widget.source.near(
        widget.point,
        name: widget.name,
        limit: _maxVisible,
      );

  static int _matching(List<WikiArticle> articles) =>
      articles.where((a) => a.nameMatch).length;

  @override
  void didUpdateWidget(covariant WikiSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point != widget.point || oldWidget.name != widget.name) {
      _visible = null;
      _index = 0;
      if (_controller.hasClients) _controller.jumpToPage(0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return AsyncSection<List<WikiArticle>>(
      request: (widget.point, widget.name),
      load: _load,
      // Ohne Treffer zum Ortsnamen bleibt der Abschnitt weg – die Slideshow
      // ist kein Nachbarschaftsverzeichnis.
      isEmpty: (articles) => _matching(articles) == 0,
      builder: (context, articles) {
        final initial = _matching(articles).clamp(0, _initialVisible);
        final visible = (_visible ?? initial).clamp(0, articles.length);
        final index = _index.clamp(0, visible - 1);

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    l10n.wikipedia,
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: _pageHeight,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: visible,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ArticleCard(article: articles[i]),
                  ),
                ),
              ),
              if (visible > 1) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < visible; i++)
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == index
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
              ],
              if (visible < articles.length)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _visible = articles.length),
                    icon: const Icon(Icons.expand_more, size: 18),
                    label: Text(l10n.wikiLoadMore),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              Text(
                l10n.wikiAttribution,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ArticleCard extends StatefulWidget {
  const _ArticleCard({required this.article});

  final WikiArticle article;

  @override
  State<_ArticleCard> createState() => _ArticleCardState();
}

class _ArticleCardState extends State<_ArticleCard> {
  bool _expanded = false;

  static const _collapsedChars = 220;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final article = widget.article;
    final long = article.extract.length > _collapsedChars;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          article.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          article.extract,
          maxLines: _expanded ? null : 3,
          overflow: _expanded ? null : TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
        Row(
          children: [
            if (long)
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(_expanded ? l10n.less : l10n.more),
              ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(article.url),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(l10n.article),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (article.thumbnailUrl != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              article.thumbnailUrl!,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(child: text),
      ],
    );
  }
}
