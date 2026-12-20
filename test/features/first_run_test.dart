import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:alhajji_expenses/app/app.dart';
import 'package:alhajji_expenses/app/providers.dart';
import 'package:alhajji_expenses/shared/pin_pad.dart';

import '../support/test_db.dart';

void main() {
  late Database db;

  setUp(() async {
    db = await openTestDb();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('an empty database shows the first-run administrator setup', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          sharedPrefsProvider.overrideWithValue(prefs),
        ],
        child: const AlHajjiApp(),
      ),
    );

    // Database I/O is real async work, so let it complete outside the fake clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الإعداد الأولي: إنشاء حساب المدير'), findsOneWidget);
    expect(find.byType(PinPad), findsOneWidget);
  });
}
