import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/widgets/progress_dialog.dart';

void main() {
  testWidgets('zeigt den Fortschritt, solange die Arbeit läuft',
      (tester) async {
    final work = Completer<int>();
    late Future<int> running;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                running = runWithProgress(
                  context,
                  message: 'Arbeitet …',
                  action: () => work.future,
                );
              },
              child: const Text('start'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('start'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Arbeitet …'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    work.complete(42);
    expect(await running, 42);
    await tester.pumpAndSettle();

    expect(find.text('Arbeitet …'), findsNothing);
  });
}
