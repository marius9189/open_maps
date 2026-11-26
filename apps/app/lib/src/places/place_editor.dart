import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../widgets/stars.dart';

Future<void> showPlaceEditor({
  required BuildContext context,
  required AppState state,
  required GeoPoint point,
  Place? existing,
  String? initialName,
  String? initialCategory,
  PlaceSource initialSource = PlaceSource.self,
  String? initialSourceRef,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PlaceEditor(
      state: state,
      point: point,
      existing: existing,
      initialName: initialName,
      initialCategory: initialCategory,
      initialSource: initialSource,
      initialSourceRef: initialSourceRef,
    ),
  );
}

class _PlaceEditor extends StatefulWidget {
  const _PlaceEditor({
    required this.state,
    required this.point,
    this.existing,
    this.initialName,
    this.initialCategory,
    this.initialSource = PlaceSource.self,
    this.initialSourceRef,
  });

  final AppState state;
  final GeoPoint point;
  final Place? existing;
  final String? initialName;
  final String? initialCategory;
  final PlaceSource initialSource;
  final String? initialSourceRef;

  @override
  State<_PlaceEditor> createState() => _PlaceEditorState();
}

class _PlaceEditorState extends State<_PlaceEditor> {
  late final TextEditingController _name;
  late final TextEditingController _note;
  late String _category;
  int? _rating;
  late bool _visited;
  bool _nameError = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(
      text: existing?.name ?? widget.initialName ?? '',
    );
    _note = TextEditingController(text: existing?.note ?? '');
    _category =
        existing?.categoryId ?? widget.initialCategory ?? 'other';
    _rating = existing?.myRating;
    _visited = existing?.visited ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = true);
      return;
    }

    final duplicate = widget.state.duplicateOf(widget.point, name);
    final base = widget.existing ?? duplicate;
    final note = _note.text.trim();

    final place = (base ??
            Place.create(
              lat: widget.point.lat,
              lon: widget.point.lon,
              name: name,
              categoryId: _category,
              source: widget.initialSource,
              sourceRef: widget.initialSourceRef,
            ))
        .copyWith(
      name: name,
      categoryId: _category,
      note: note.isEmpty ? null : note,
      myRating: _rating,
      visited: _visited,
    );

    await widget.state.save(place);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          duplicate != null && widget.existing == null
              ? '„$name" gab es hier schon – ergänzt.'
              : 'Gespeichert.',
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ort entfernen?'),
        content: Text('„${existing.name}" wird von deiner Karte genommen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Entfernen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.state.delete(existing);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grouped = <String, List<PlaceCategory>>{};
    for (final category in placeCategories) {
      grouped.putIfAbsent(category.group, () => []).add(category);
    }
    for (final categories in grouped.values) {
      categories.sort((a, b) => a.de.compareTo(b.de));
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.existing == null ? 'Ort merken' : 'Ort bearbeiten',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: _nameError ? 'Bitte einen Namen eintragen' : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_nameError) setState(() => _nameError = false);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              menuMaxHeight: 480,
              decoration: const InputDecoration(
                labelText: 'Kategorie',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final group in categoryGroups)
                  if ((grouped[group.id]?.isNotEmpty ?? false)) ...[
                    DropdownMenuItem<String>(
                      enabled: false,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          group.de,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    for (final category in grouped[group.id]!)
                      DropdownMenuItem<String>(
                        value: category.id,
                        child: Text(category.de),
                      ),
                  ],
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 16),
            Text('Deine Sterne (privat)', style: theme.textTheme.labelLarge),
            StarsInput(
              value: _rating,
              onChanged: (value) => setState(() => _rating = value),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notiz',
                hintText: 'Was willst du dir merken?',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Besucht'),
              value: _visited,
              onChanged: (value) => setState(() => _visited = value),
            ),
            Text(
              '${widget.point.lat.toStringAsFixed(5)}, '
              '${widget.point.lon.toStringAsFixed(5)} · privat, nur auf diesem Gerät',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.existing != null)
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Entfernen'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Speichern'),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
