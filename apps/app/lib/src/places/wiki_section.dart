import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../widgets/async_section.dart';
import '../widgets/section_header.dart';

/// Wikipedia in der Nähe: die passendsten Artikel als Liste, auf Wunsch mit
/// Nachbarartikeln aufgefüllt.
///
/// Die Artikel standen als durchwischbare Slideshow mit Pfeilen, Punkten und
/// fester Höhe mitten im Blatt und bedienten sich damit anders als alles
/// darin. Jetzt sind sie eine Liste wie die übrigen Abschnitte.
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
  /// So viele Artikel zeigt die Liste sofort.
  static const _initialVisible = 3;

  /// So viele Einträge holt die Suche höchstens.
  static const _maxVisible = 10;

  /// Ob alle geholten Artikel stehen; sonst nur die ersten [_initialVisible].
  bool _expanded = false;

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
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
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
        final visible = (_expanded ? articles.length : _initialVisible).clamp(
          0,
          articles.length,
        );
        final more = articles.length - visible;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(l10n.wikipedia, icon: Icons.menu_book_outlined),
            for (final article in articles.take(visible))
              _ArticleCard(article: article),
            // Die letzten Artikel stehen hinter einem Knopf, statt weitere
            // Kacheln an die Slideshow zu hängen – und wieder dahinter zurück.
            if (more > 0)
              TextButton.icon(
                onPressed: () => setState(() => _expanded = true),
                icon: const Icon(Icons.expand_more, size: 18),
                label: Text(l10n.wikiMoreArticles(more)),
              )
            else if (_expanded)
              TextButton.icon(
                onPressed: () => setState(() => _expanded = false),
                icon: const Icon(Icons.expand_less, size: 18),
                label: Text(l10n.wikiFewerArticles),
              ),
          ],
        );
      },
    );
  }
}

/// Ein Artikel: Vorschaubild, Titel, zwei Zeilen Einleitung und der Weg zur
/// Seite. Reicht die Einleitung darüber hinaus, klappt „mehr" sie auf und
/// „weniger" wieder zu.
class _ArticleCard extends StatefulWidget {
  const _ArticleCard({required this.article});

  final WikiArticle article;

  /// So viele Zeilen stehen, solange der Artikel zugeklappt ist.
  static const collapsedLines = 2;

  @override
  State<_ArticleCard> createState() => _ArticleCardState();
}

class _ArticleCardState extends State<_ArticleCard> {
  bool _expanded = false;

  /// Ob die Einleitung über die zwei Zeilen hinausgeht.
  ///
  /// Der Text entscheidet das selbst; eine feste Zeichenzahl riet nur und ließ
  /// lange Einleitungen ohne „mehr" stehen.
  bool _isCut(double width, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: widget.article.extract, style: style),
      maxLines: _ArticleCard.collapsedLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    return painter.didExceedMaxLines;
  }

  /// Der Bildplatz eines Artikels: 48 Punkte, immer.
  ///
  /// Ohne Bild – oder wenn es nicht lädt – steht dort dieselbe graue Kachel mit
  /// einem Zeichen. Sonst beginnen die bildlosen Artikel am linken Rand, und
  /// die Liste wirkt ausgefranst.
  Widget _thumbnail(BuildContext context) {
    final theme = Theme.of(context);
    final placeholder = ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.article_outlined,
        size: 22,
        color: theme.colorScheme.outline,
      ),
    );
    final url = widget.article.thumbnailUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 48,
        height: 48,
        child: url == null
            ? placeholder
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final article = widget.article;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _thumbnail(context),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final body = theme.textTheme.bodyMedium;
                final cut = _isCut(constraints.maxWidth, body);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      article.extract,
                      maxLines: _expanded ? null : _ArticleCard.collapsedLines,
                      overflow: _expanded ? null : TextOverflow.ellipsis,
                      style: body,
                    ),
                    if (cut || _expanded)
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _expanded = !_expanded),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: Icon(
                          _expanded ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                        ),
                        label: Text(_expanded ? l10n.less : l10n.more),
                      ),
                  ],
                );
              },
            ),
          ),
          IconButton(
            tooltip: l10n.article,
            visualDensity: VisualDensity.compact,
            onPressed: () => launchUrl(
              Uri.parse(article.url),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new, size: 18),
          ),
        ],
      ),
    );
  }
}
