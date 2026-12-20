import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../domain/entities.dart';
import '../../shared/widgets.dart';
import 'settings_screen.dart';

class UserAdminScreen extends ConsumerWidget {
  const UserAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    final me = ref.watch(sessionProvider).user;
    return Scaffold(
      appBar: AppBar(title: const Text('المستخدمون')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        onPressed: () => _addUser(context, ref),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('مستخدم جديد'),
      ),
      body: users.when(
        loading: () => const LoadingBlock(),
        error: (e, _) => ErrorState(error: e),
        data: (list) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final u = list[i];
            final isMe = me?.id == u.id;
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: u.isAdmin
                      ? AppColors.gold
                      : AppColors.goldSoft,
                  child: Icon(
                    u.isAdmin
                        ? Icons.admin_panel_settings_rounded
                        : Icons.person_rounded,
                    color: AppColors.navy,
                  ),
                ),
                title: Text(
                  '${u.name}${isMe ? ' (أنت)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${u.role.label}${u.isActive ? '' : ' • معطّل'}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) => _onAction(context, ref, u, action),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'pin',
                      child: Text('تغيير الرمز'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(u.isActive ? 'تعطيل الحساب' : 'تفعيل الحساب'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
    String action,
  ) async {
    try {
      if (action == 'pin') {
        await showChangePinDialog(context, ref, user);
      } else if (action == 'toggle') {
        await ref
            .read(userRepositoryProvider)
            .setActive(userId: user.id, active: !user.isActive);
        ref.read(dataVersionProvider.notifier).bump();
        if (context.mounted) {
          showSnack(
            context,
            user.isActive ? 'تم تعطيل الحساب' : 'تم تفعيل الحساب',
          );
        }
      }
    } on AppException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _addUser(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final pin = TextEditingController();
    var role = UserRole.employee;
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('مستخدم جديد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'الاسم'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'رمز الدخول (4 إلى 6 أرقام)',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<UserRole>(
                segments: const [
                  ButtonSegment(value: UserRole.employee, label: Text('موظف')),
                  ButtonSegment(value: UserRole.admin, label: Text('مدير')),
                ],
                selected: {role},
                onSelectionChanged: (s) => setLocal(() => role = s.first),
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
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
    final nameText = name.text;
    final pinText = pin.text.trim();
    name.dispose();
    pin.dispose();
    if (created != true || !context.mounted) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .createUser(name: nameText, role: role, pin: pinText);
      ref.read(dataVersionProvider.notifier).bump();
      if (context.mounted) showSnack(context, 'تمت إضافة المستخدم');
    } on AppException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}
