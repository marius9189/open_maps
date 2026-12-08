import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/reviews/passphrase_dialog.dart';

void main() {
  Future<void> pumpDialog(
    WidgetTester tester,
    void Function(String?) onResult, {
    bool create = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(
                await askPassphrase(
                  context,
                  title: 'Passphrase',
                  body: 'Text',
                  create: create,
                ),
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
  }

  void mockClipboard(String value) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': value};
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
  }

  testWidgets('fügt mit Strg+V ein', (tester) async {
    mockClipboard('ein-langes-geheimnis');
    String? result;
    await pumpDialog(tester, (value) => result = value);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Entsperren'));
    await tester.pumpAndSettle();

    expect(result, 'ein-langes-geheimnis');
  });

  testWidgets('füllt beim Anlegen mit Strg+V beide Felder', (tester) async {
    mockClipboard('ein-langes-geheimnis');
    String? result;
    await pumpDialog(tester, (value) => result = value, create: true);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    // Ohne das zweite Feld ginge das Anlegen nicht durch.
    await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
    await tester.pumpAndSettle();

    expect(result, 'ein-langes-geheimnis');
  });
}
