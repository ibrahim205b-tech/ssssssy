import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_settings.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../domain/entities.dart';
import '../../shared/widgets.dart';
import 'backup_screen.dart';
import 'category_admin_screen.dart';
import 'user_admin_screen.dart';

const String appVersionLabel = '1.0.0 (1)';
const String appPackageName = 'com.alhajji.expenses';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final restaurant =
        ref.watch(restaurantNameProvider).value ?? defaultRestaurantName;
    final whatsapp = ref.watch(whatsappNumberProvider).value;
    final paper = ref.watch(receiptPaperProvider);
    final isAdmin = user?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (user != null) _ProfileCard(user: user),
          if (isAdmin) ...[
            const SectionHeader(title: 'بيانات المطعم'),
            _SettingTile(
              icon: Icons.storefront_rounded,
              title: 'اسم المطعم',
              value: restaurant,
              onTap: () => _editRestaurantName(context, ref, restaurant),
            ),
            _SettingTile(
              icon: Icons.chat_rounded,
              title: 'رقم واتساب للإشعارات',
              value: whatsapp ?? 'غير محدد',
              onTap: () => _editWhatsappNumber(context, ref, whatsapp),
            ),
          ],
          const SectionHeader(title: 'الطباعة'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'عرض ورق الإيصال',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 58, label: Text('58 مم')),
                      ButtonSegment(value: 80, label: Text('80 مم')),
                    ],
                    selected: {paper},
                    onSelectionChanged: (s) =>
                        ref.read(receiptPaperProvider.notifier).set(s.first),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'الطباعة تتم عبر نظام أندرويد. اختر الطابعة الحرارية البلوتوث من نافذة الطباعة بعد إضافتها في إعدادات الجهاز.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          if (isAdmin) ...[
            const SectionHeader(title: 'الإدارة'),
            _NavTile(
              icon: Icons.category_rounded,
              title: 'فئات الصرف',
              subtitle: 'إضافة وتعديل وتعطيل الفئات',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CategoryAdminScreen()),
              ),
            ),
            _NavTile(
              icon: Icons.manage_accounts_rounded,
              title: 'المستخدمون والصلاحيات',
              subtitle: 'المدراء والموظفون ورموز الدخول',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const UserAdminScreen()),
              ),
            ),
            _NavTile(
              icon: Icons.backup_rounded,
              title: 'النسخ الاحتياطي والاستعادة',
              subtitle: 'حفظ نسخة من البيانات أو استعادتها',
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const BackupScreen())),
            ),
          ],
          const SectionHeader(title: 'معلومات التطبيق'),
          _SettingTile(
            icon: Icons.info_outline_rounded,
            title: 'الإصدار',
            value: appVersionLabel,
          ),
          _SettingTile(
            icon: Icons.android_rounded,
            title: 'المعرّف',
            value: appPackageName,
          ),
          _SettingTile(
            icon: Icons.offline_bolt_rounded,
            title: 'وضع العمل',
            value: 'بدون إنترنت (محلي)',
          ),
          _SettingTile(
            icon: Icons.currency_exchange_rounded,
            title: 'العملة',
            value: 'دينار عراقي (د.ع)',
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
  }

  Future<void> _editRestaurantName(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final value = await _editTextDialog(
      context,
      title: 'اسم المطعم',
      initial: current,
    );
    if (value == null || value.trim().isEmpty) return;
    await ref
        .read(settingsRepositoryProvider)
        .set(SettingKeys.restaurantName, value.trim());
    ref.read(dataVersionProvider.notifier).bump();
    if (context.mounted) showSnack(context, 'تم حفظ اسم المطعم');
  }

  Future<void> _editWhatsappNumber(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final value = await _editTextDialog(
      context,
      title: 'رقم واتساب للإشعارات',
      initial: current ?? '',
      keyboard: TextInputType.phone,
      helper: 'مثال: 07701234567 (يُحوّل تلقائياً إلى 964)',
    );
    if (value == null) return;
    await ref
        .read(settingsRepositoryProvider)
        .set(SettingKeys.whatsappNumber, value.trim());
    ref.read(dataVersionProvider.notifier).bump();
    if (context.mounted) {
      showSnack(
        context,
        value.trim().isEmpty ? 'تم حذف الرقم' : 'تم حفظ الرقم',
      );
    }
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navySoft],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.gold,
            child: Icon(Icons.person_rounded, color: AppColors.navy, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.role.label,
                  style: const TextStyle(color: AppColors.gold),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => showChangePinDialog(context, ref, user),
            child: const Text(
              'تغيير الرمز',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.navy),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: value == null ? null : Text(value!),
        trailing: onTap == null ? null : const Icon(Icons.chevron_left_rounded),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.navy),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_left_rounded),
      ),
    );
  }
}

/// Single-line text input dialog. Returns null when cancelled.
Future<String?> _editTextDialog(
  BuildContext context, {
  required String title,
  required String initial,
  TextInputType keyboard = TextInputType.text,
  String? helper,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        keyboardType: keyboard,
        autofocus: true,
        decoration: InputDecoration(helperText: helper),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text('حفظ'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

/// Changes a PIN. Users change their own; administrators can change anyone's.
Future<void> showChangePinDialog(
  BuildContext context,
  WidgetRef ref,
  AppUser target,
) async {
  final pin = TextEditingController();
  final confirm = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('تغيير رمز: ${target.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'الرمز الجديد (4 إلى 6 أرقام)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: confirm,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'أعد إدخال الرمز'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('حفظ الرمز'),
        ),
      ],
    ),
  );
  final newPin = pin.text.trim();
  final repeated = confirm.text.trim();
  pin.dispose();
  confirm.dispose();
  if (ok != true || !context.mounted) return;
  if (newPin != repeated) {
    showSnack(context, 'الرمزان غير متطابقين', error: true);
    return;
  }
  try {
    await ref
        .read(userRepositoryProvider)
        .resetPin(userId: target.id, newPin: newPin);
    ref.read(dataVersionProvider.notifier).bump();
    if (context.mounted) showSnack(context, 'تم تغيير الرمز');
  } on AppException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}
