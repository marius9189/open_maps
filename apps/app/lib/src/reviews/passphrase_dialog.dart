import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import 'paste_fallback.dart'
    if (dart.library.js_interop) 'paste_fallback_web.dart' as platform;

/// Fragt die Passphrase des Signaturschlüssels ab. Beim Anlegen zweimal, sonst
/// einmal. Gibt `null` zurück, wenn abgebrochen wurde.
///
/// `confirmLabel` überschreibt den Bestätigungsknopf. Nötig, wenn derselbe
/// Ablauf keine Schlüssel-Passphrase anlegt, sondern eine Datei verschlüsselt
/// (Sicherung, Export) – sonst stünde dort „Schlüssel anlegen".
Future<String?> askPassphrase(
  BuildContext context, {
  required String title,
  required String body,
  required bool create,
  String? label,
  String? confirmLabel,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PassphraseDialog(
      title: title,
      body: body,
      create: create,
      label: label,
      confirmLabel: confirmLabel,
    ),
  );
}

/// Als eigenes Widget, damit die beiden Felder beim Schließen wieder
/// freigegeben werden – die Passphrase soll nicht länger im Speicher liegen
/// als nötig.
class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({
    required this.title,
    required this.body,
    required this.create,
    this.label,
    this.confirmLabel,
  });

  final String title;
  final String body;
  final bool create;
  final String? label;
  final String? confirmLabel;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _first = TextEditingController();
  final _again = TextEditingController();
  final _firstFocus = FocusNode();
  String? _problem;
  VoidCallback? _removePasteFallback;

  @override
  void initState() {
    super.initState();
    // Fängt Strg+V ab, falls der Tastendruck am Karten-Canvas hängen bleibt
    // statt an Flutters Feld zu kommen.
    _removePasteFallback = platform.installPasteFallback(_paste);
  }

  @override
  void dispose() {
    _removePasteFallback?.call();
    _first.dispose();
    _again.dispose();
    _firstFocus.dispose();
    super.dispose();
  }

  /// Einfügen aus der Zwischenablage. Der eigene Weg lohnt sich, weil ein
  /// Passwortmanager hier zuverlässig ankommen soll: Flutter-Web legt seine
  /// Eingabefelder selbst an, und das Kontextmenü des Browsers ist je nach
  /// Gerät unzuverlässig. In beiden Feldern, denn eine eingefügte Passphrase
  /// kann sich nicht vertippen.
  ///
  /// Verweigert der Browser den Zugriff, wird das eigens gemeldet: „leer“ ist
  /// die falsche Auskunft, wenn eine Berechtigung fehlt – und die gibt der
  /// Browser nach einem „Blockieren“ nur noch in den Seiteneinstellungen
  /// heraus, nie wieder über eine Rückfrage. Das Feld bekommt dann den Fokus,
  /// damit die native Geste (Strg+V, am iPhone langes Drücken) sofort greift.
  Future<void> _paste() async {
    final l10n = AppLocalizations.of(context);
    ClipboardData? data;
    var refused = false;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } catch (_) {
      refused = true;
    }
    if (!mounted) return;
    if (refused) {
      setState(() => _problem = l10n.pasteBlocked);
      _firstFocus.requestFocus();
      return;
    }
    final text = data?.text;
    if (text == null || text.isEmpty) {
      setState(() => _problem = l10n.pasteUnavailable);
      return;
    }
    setState(() {
      _first.text = text;
      if (widget.create) _again.text = text;
      _problem = null;
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final value = _first.text;
    if (value.isEmpty) {
      setState(() => _problem = l10n.passphraseEmpty);
      return;
    }
    if (widget.create && value.length < IdentityVault.minPassphraseLength) {
      setState(
        () => _problem = l10n.passphraseTooShort(IdentityVault.minPassphraseLength),
      );
      return;
    }
    if (widget.create && value != _again.text) {
      setState(() => _problem = l10n.passphraseMismatch);
      return;
    }
    // Dem Browser die neue Passphrase zum Speichern anbieten. Beim Entsperren
    // wäre es die falsche Gelegenheit.
    if (widget.create) TextInput.finishAutofillContext();
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Strg+V und Cmd+V selbst bedienen: der eigene Weg liest die
    // Zwischenablage über `Clipboard.getData` und funktioniert damit auch,
    // wenn das native Einfügen im Flutter-Feld nicht greift. Näher als die
    // Standard-Kürzel weiter oben im Baum, deshalb gewinnt dieser Eintrag.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyV, control: true): _paste,
        const SingleActivator(LogicalKeyboardKey.keyV, meta: true): _paste,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true):
            _paste,
      },
      child: AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.body),
              const SizedBox(height: 16),
              TextField(
                controller: _first,
                focusNode: _firstFocus,
                autofocus: true,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                // Sagt Browsern und Passwortmanagern, was das ist; ohne Hinweis
                // bleibt das Feld für sie unsichtbar.
                autofillHints: [
                  widget.create
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: widget.label ?? l10n.passphrase,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (widget.create) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _again,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: l10n.passphraseRepeat,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste, size: 16),
                  label: Text(l10n.pasteFromClipboard),
                ),
              ),
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(
                  _problem!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.confirmLabel ??
                (widget.create ? l10n.keyCreate : l10n.unlock),
          ),
        ),
      ],
      ),
    );
  }
}
