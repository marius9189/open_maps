import 'package:flutter/gestures.dart';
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
    this.nameSearch = true,
    this.countryCode,
  });

  final WikiSource source;
  final GeoPoint point;
  final String? name;

  /// Ob zusätzlich per Namenssuche nach Ketten und Läden gesucht wird.
  final bool nameSearch;

  /// Land des POI (z. B. `DE`), damit die Namenssuche auch die Sprachen des
  /// Landes berücksichtigt.
  final String? countryCode;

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

  /// Platz links und rechts, damit der Karteninhalt nie unter den Pfeilen
  /// liegt – auch nicht der Link zum Artikel unten rechts.
  static const _sideInset = 36.0;

  final PageController _controller = PageController();
  int _index = 0;

  /// Sichtbare Artikel; `null` heißt: noch nicht aufgeklappt.
  int? _visible;

  Future<List<WikiArticle>> _load() => widget.source.near(
        widget.point,
        name: widget.name,
        limit: _maxVisible,
        nameSearch: widget.nameSearch,
        countryCode: widget.countryCode,
      );

  @override
  void didUpdateWidget(covariant WikiSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point != widget.point ||
        oldWidget.name != widget.name ||
        oldWidget.nameSearch != widget.nameSearch ||
        oldWidget.countryCode != widget.countryCode) {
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

  void _go(int delta, int pageCount) {
    final target = (_index + delta).clamp(0, pageCount - 1);
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return AsyncSection<List<WikiArticle>>(
      request: (
        widget.point,
        widget.name,
        widget.nameSearch,
        widget.countryCode,
      ),
      load: _load,
      // Nur ohne jeden Artikel in Reichweite bleibt der Abschnitt weg.
      isEmpty: (articles) => articles.isEmpty,
      builder: (context, articles) {
        final initial = articles.length.clamp(0, _initialVisible);
        final visible = (_visible ?? initial).clamp(0, articles.length);
        final hasMore = visible < articles.length;
        // „Weitere laden" ist die letzte Kachel, solange es mehr gibt.
        final pageCount = visible + (hasMore ? 1 : 0);
        final index = _index.clamp(0, pageCount - 1);

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(height: 1),
              const SizedBox(height: 12),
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
                child: Stack(
                  children: [
                    // Auf Desktop und Web ist Maus-Ziehen an Scrollables
                    // standardmäßig aus; ohne das lässt sich die Slideshow
                    // nicht wischen.
                    ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: const {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.stylus,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: pageCount,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) {
                          if (i >= visible) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _sideInset,
                              ),
                              child: _LoadMoreTile(
                                onTap: () =>
                                    setState(() => _visible = articles.length),
                              ),
                            );
                          }
                          return SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: _sideInset,
                            ),
                            child: _ArticleCard(article: articles[i]),
                          );
                        },
                      ),
                    ),
                    if (index > 0)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _arrow(
                            context,
                            Icons.chevron_left,
                            () => _go(-1, pageCount),
                          ),
                        ),
                      ),
                    if (index < pageCount - 1)
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _arrow(
                            context,
                            Icons.chevron_right,
                            () => _go(1, pageCount),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (pageCount > 1) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pageCount; i++)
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

  Widget _arrow(BuildContext context, IconData icon, VoidCallback onTap) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        color: theme.colorScheme.onSurfaceVariant,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

/// Die letzte Kachel der Slideshow: ein Tipp lädt die Nachbarartikel nach.
class _LoadMoreTile extends StatelessWidget {
  const _LoadMoreTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_right, color: theme.colorScheme.primary),
              const SizedBox(height: 4),
              Text(
                l10n.wikiLoadMore,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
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
