import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:alhajji_expenses/shared/pin_pad.dart';

void main() {
  testWidgets('submit stays disabled until at least four digits are entered', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PinPad(submitLabel: 'دخول', onSubmit: (pin) => submitted = pin),
        ),
      ),
    );

    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));

    expect(button().onPressed, isNull);
    for (final d in ['1', '2', '3']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    expect(button().onPressed, isNull, reason: 'three digits is not enough');

    await tester.tap(find.text('4'));
    await tester.pump();
    expect(button().onPressed, isNotNull);

    await tester.tap(find.text('دخول'));
    await tester.pump();
    expect(submitted, '1234');
  });

  testWidgets('backspace removes the last digit and refresh clears all', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PinPad(submitLabel: 'دخول', onSubmit: (pin) => submitted = pin),
        ),
      ),
    );

    for (final d in ['9', '8', '7', '6', '5']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    await tester.tap(find.text('دخول'));
    await tester.pump();
    expect(submitted, '9876');

    submitted = null;
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(submitted, isNull);
  });

  testWidgets('pad cannot exceed the maximum PIN length', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PinPad(submitLabel: 'دخول', maxLength: 4, onSubmit: (_) {}),
        ),
      ),
    );
    for (final d in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.tap(find.text('دخول'));
    await tester.pump();
  });
}
