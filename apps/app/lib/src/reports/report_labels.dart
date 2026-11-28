import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';

String poiReportKindLabel(AppLocalizations l10n, PoiReportKind kind) =>
    switch (kind) {
      PoiReportKind.closed => l10n.reportKindClosed,
      PoiReportKind.moved => l10n.reportKindMoved,
      PoiReportKind.hours => l10n.reportKindHours,
      PoiReportKind.name => l10n.reportKindName,
      PoiReportKind.address => l10n.reportKindAddress,
      PoiReportKind.duplicate => l10n.reportKindDuplicate,
      PoiReportKind.other => l10n.reportKindOther,
      PoiReportKind.newPlace => l10n.reportKindNewPlace,
    };

String poiReportStatusLabel(AppLocalizations l10n, PoiReportState state) =>
    switch (state) {
      PoiReportState.draft => l10n.reportsStatusDraft,
      PoiReportState.sent => l10n.reportsStatusSent,
      PoiReportState.resolved => l10n.reportsStatusResolved,
      PoiReportState.failed => l10n.reportsStatusFailed,
    };
