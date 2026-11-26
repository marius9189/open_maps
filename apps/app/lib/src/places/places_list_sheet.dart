import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../categories.dart';
import '../../l10n/generated/app_localizations.dart';
import '../widgets/stars.dart';
import 'detail_sheets.dart';

/// Eigene Orte, nach Ordnern sortiert. „Besucht" und „Meine Bewertungen"
/// sind automatisch gefüllt und lassen sich nicht manuell bestücken.
class PlacesListSheet extends StatefulWidget {
  const PlacesListSheet({
    super.key,
    required this.state,
    this.onSelected,
    this.cameraMoving,
  });

  final AppState state;
  final ValueChanged<Place>? onSelected;
  final ValueListenable<bool>? cameraMoving;

  @override
  State<PlacesListSheet> createState() => _PlacesListSheetState();
}

enum _FolderView { root, saved, visited, rated, list }

class _PlacesListSheetState extends State<PlacesListSheet> {
  final _filter = TextEditingController();
  _FolderView _view = _FolderView.root;
  String? _listId;
  String _query = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _open(_FolderView view, {String? listId}) {
    setState(() {
      _view = view;
      _listId = listId;
      _query = '';
      _filter.clear();
    });
  }

  void _back() => _open(_FolderView.root);

  bool get _canMove =>
      _view == _FolderView.saved || _view == _FolderView.list;

  String _title(AppLocalizations l10n) {
    switch (_view) {
      case _FolderView.root:
        return l10n.myPlaces;
      case _FolderView.saved:
        return l10n.savedFolder;
      case _FolderView.visited:
        return l10n.visited;
      case _FolderView.rated:
        return l10n.ratedFolder;
      case _FolderView.list:
        for (final list in widget.state.lists) {
          if (list.id == _listId) return list.name;
        }
        return l10n.folderFallback;
    }
  }

  List<Place> _placesOf(AppState state, AppLocalizations l10n) {
    final base = switch (_view) {
      _FolderView.root => state.active,
      _FolderView.saved => state.saved,
      _FolderView.visited => state.visited,
      _FolderView.rated => state.rated,
      _FolderView.list =>
        _listId == null ? const <Place>[] : state.inList(_listId!),
    };
    if (_query.isEmpty) return base;
    final matching = state
        .localMatches(
          _query,
          categoryLabel: (id) => categoryName(l10n, id),
        )
        .map((p) => p.id)
        .toSet();
    return base.where((p) => matching.contains(p.id)).toList();
  }

  Future<String?> _askFolderName() async {
    var input = '';
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.newFolder),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.nameLabel,
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => input = value,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input),
            child: Text(l10n.create),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _createFolder() async {
    final name = await _askFolderName();
    if (name == null || !mounted) return;
    await widget.state.createList(name);
  }

  Future<void> _move(Place place) async {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final target = await showModalBottomSheet<_MoveTarget>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.movePlace(place.name),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (place.listId != null)
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(l10n.savedFolder),
                  onTap: () =>
                      Navigator.pop(context, const _MoveTarget(null)),
                ),
              for (final list in state.lists)
                if (list.id != place.listId)
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(list.name),
                    onTap: () =>
                        Navigator.pop(context, _MoveTarget(list.id)),
                  ),
              const Divider(height: 16),
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: Text(l10n.newFolder),
                onTap: () =>
                    Navigator.pop(context, const _MoveTarget.create()),
              ),
            ],
          ),
        );
      },
    );
    if (target == null || !mounted) return;

    String? listId = target.listId;
    if (target.createFolder) {
      final name = await _askFolderName();
      if (name == null || !mounted) return;
      listId = (await state.createList(name)).id;
    }
    await state.moveToFolder(place, listId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_view == _FolderView.root)
                _buildFolders(context)
              else
                _buildPlaces(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFolders(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Flexible(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text(l10n.myPlaces, style: theme.textTheme.titleLarge),
                const SizedBox(width: 8),
                Text(
                  '${state.active.length}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          _folderTile(
            context,
            icon: Icons.bookmark_outline,
            title: l10n.savedFolder,
            count: state.saved.length,
            onTap: () => _open(_FolderView.saved),
          ),
          _folderTile(
            context,
            icon: Icons.check_circle_outline,
            title: l10n.visited,
            count: state.visited.length,
            onTap: () => _open(_FolderView.visited),
          ),
          _folderTile(
            context,
            icon: Icons.star_outline,
            title: l10n.ratedFolder,
            count: state.rated.length,
            onTap: () => _open(_FolderView.rated),
          ),
          if (state.lists.isNotEmpty) const Divider(height: 16),
          for (final list in state.lists)
            _folderTile(
              context,
              icon: Icons.folder_outlined,
              title: list.name,
              count: state.inList(list.id).length,
              onTap: () => _open(_FolderView.list, listId: list.id),
            ),
          const Divider(height: 16),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: Text(l10n.newFolder),
            onTap: _createFolder,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _folderTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int count,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(AppLocalizations.of(context).placeCount(count)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  Widget _buildPlaces(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final places = _placesOf(widget.state, l10n);
    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 16, 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.back,
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Text(
                    _title(l10n),
                    style: theme.textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${places.length}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _filter,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: l10n.filterHint,
                prefixIcon: const Icon(Icons.filter_alt_outlined),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (places.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _query.isNotEmpty
                    ? l10n.noResultsFor(_query)
                    : _emptyLabel(l10n),
                textAlign: TextAlign.center,
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: places.length,
                itemBuilder: (context, index) {
                  final place = places[index];
                  return ListTile(
                    leading: Icon(
                      place.myRating != null ? Icons.star : Icons.place_outlined,
                      color: place.myRating != null
                          ? const Color(0xFFF59E0B)
                          : null,
                    ),
                    title: Text(place.name),
                    subtitle: Text(
                      [
                        categoryName(l10n, place.categoryId),
                        if ((place.note ?? '').isNotEmpty) place.note!,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (place.myRating != null)
                          Stars(value: place.myRating!.toDouble(), size: 12),
                        if (_canMove)
                          IconButton(
                            tooltip: l10n.move,
                            onPressed: () => _move(place),
                            icon: const Icon(Icons.drive_file_move_outline),
                          ),
                      ],
                    ),
                    onTap: () {
                      widget.onSelected?.call(place);
                      // Liste schließen, damit Karte und Detail-Blatt
                      // parallel bedienbar bleiben.
                      final overlay =
                          Overlay.of(context, rootOverlay: true);
                      Navigator.of(context).pop();
                      showPlaceDetails(
                        context: context,
                        state: widget.state,
                        placeId: place.id,
                        cameraMoving: widget.cameraMoving,
                        overlay: overlay,
                      );
                    },
                  );
                },
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  String _emptyLabel(AppLocalizations l10n) {
    switch (_view) {
      case _FolderView.saved:
        return l10n.emptySaved;
      case _FolderView.visited:
        return l10n.emptyVisited;
      case _FolderView.rated:
        return l10n.emptyRated;
      case _FolderView.list:
        return l10n.emptyList;
      case _FolderView.root:
        return l10n.emptyRoot;
    }
  }
}

class _MoveTarget {
  const _MoveTarget(this.listId) : createFolder = false;

  const _MoveTarget.create()
      : listId = null,
        createFolder = true;

  final String? listId;
  final bool createFolder;
}
