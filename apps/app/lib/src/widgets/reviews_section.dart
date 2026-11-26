import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../reviews/review_events.dart';
import '../widgets/stars.dart';

/// Bewertungen zu einem Subjekt, gelesen aus Mangrove.
/// Eigene Sterne stehen bewusst getrennt daneben, nie darin gemischt.
class ReviewsSection extends StatefulWidget {
  const ReviewsSection({
    super.key,
    required this.subject,
    required this.source,
  });

  final String subject;
  final ReviewSource source;

  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  late Future<List<Review>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.source.forSubject(widget.subject);
    reviewRevision.addListener(_onWritten);
  }

  @override
  void dispose() {
    reviewRevision.removeListener(_onWritten);
    super.dispose();
  }

  /// Nach einem eigenen Schreiben neu holen, damit die eigene Bewertung sofort
  /// in der Liste steht (oder verschwunden ist).
  void _onWritten() {
    if (!mounted) return;
    setState(() {
      _future = widget.source.forSubject(widget.subject);
    });
  }

  @override
  void didUpdateWidget(covariant ReviewsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subject != widget.subject) {
      _future = widget.source.forSubject(widget.subject);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<Review>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        if (snapshot.hasError) {
          return Text(
            l10n.mangroveUnavailable,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        }
        final reviews = snapshot.data ?? const <Review>[];
        if (reviews.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.noReviews,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.mangroveSource,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
        }

        final average =
            reviews.fold<double>(0, (sum, r) => sum + r.rating) / reviews.length;
        final averageText = NumberFormat.decimalPatternDigits(
          locale: Localizations.localeOf(context).toString(),
          decimalDigits: 1,
        ).format(average);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stars(value: average, size: 18),
                const SizedBox(width: 8),
                Text(
                  l10n.reviewsSummary(averageText, reviews.length),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...reviews.take(10).map((r) => _ReviewTile(review: r)),
            const SizedBox(height: 4),
            Text(
              l10n.reviewsLicense,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = review.createdAt.toLocal();
    final dateText = DateFormat.yMd(
      Localizations.localeOf(context).toString(),
    ).format(date);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stars(value: review.rating, size: 14),
              const Spacer(),
              Text(dateText, style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 2),
          if (review.opinion != null && review.opinion!.isNotEmpty)
            Text(
              review.opinion!,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          const SizedBox(height: 2),
          Text(
            [
              if (review.author != null) review.author!,
              if (review.license != null) review.license!.toUpperCase(),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
