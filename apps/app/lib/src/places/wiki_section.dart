import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';

/// Wikipedia-Artikel in der Nähe: Einleitung, auf Wunsch ganz.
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
  late Future<List<WikiArticle>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant WikiSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point != widget.point || oldWidget.name != widget.name) {
      _future = _load();
    }
  }

  /// Eine Vorschau reicht: der erste passende Artikel.
  Future<List<WikiArticle>> _load() => widget.source.near(
        widget.point,
        name: widget.name,
        limit: 1,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<WikiArticle>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final articles = snapshot.data ?? const <WikiArticle>[];
        if (articles.isEmpty) return const SizedBox.shrink();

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
                  AppLocalizations.of(context).wikipedia,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...articles.map((article) => _ArticleCard(article: article)),
            Text(
              AppLocalizations.of(context).wikiAttribution,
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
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
      ),
    );
  }
}
