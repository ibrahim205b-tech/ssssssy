import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Business settings are stored in SQLite (app_settings); device preferences in SharedPreferences.
class SettingKeys {
  SettingKeys._();
  static const restaurantName = 'restaurant_name';
  static const whatsappNumber = 'whatsapp_number';
  static const lastBackupAt = 'last_backup_at'; // device preference
  static const paperWidthMm = 'receipt_paper_mm'; // device preference: 58 or 80
}

const String defaultRestaurantName = 'مطعم الحجي';

final restaurantNameProvider = FutureProvider<String>((ref) async {
  ref.watch(dataVersionProvider);
  final value = await ref
      .watch(settingsRepositoryProvider)
      .get(SettingKeys.restaurantName);
  return (value == null || value.trim().isEmpty)
      ? defaultRestaurantName
      : value;
});

final whatsappNumberProvider = FutureProvider<String?>((ref) async {
  ref.watch(dataVersionProvider);
  final value = await ref
      .watch(settingsRepositoryProvider)
      .get(SettingKeys.whatsappNumber);
  return (value == null || value.trim().isEmpty) ? null : value;
});

class ReceiptPaperController extends Notifier<int> {
  @override
  int build() =>
      ref.watch(sharedPrefsProvider).getInt(SettingKeys.paperWidthMm) ?? 80;

  Future<void> set(int mm) async {
    await ref.read(sharedPrefsProvider).setInt(SettingKeys.paperWidthMm, mm);
    state = mm;
  }
}

final receiptPaperProvider = NotifierProvider<ReceiptPaperController, int>(
  ReceiptPaperController.new,
);

class HomeTabController extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final homeTabProvider = NotifierProvider<HomeTabController, int>(
  HomeTabController.new,
);

/// Tab indexes in the bottom navigation bar.
class HomeTabs {
  HomeTabs._();
  static const dashboard = 0;
  static const history = 1;
  static const reports = 2;
  static const sales = 3;
  static const settings = 4;
}
