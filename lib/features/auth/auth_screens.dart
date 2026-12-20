import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_settings.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../domain/entities.dart';
import '../../shared/pin_pad.dart';
import '../../shared/widgets.dart';

/// First run only: creates the administrator account.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _nameController = TextEditingController();
  final _padKey = GlobalKey<PinPadState>();
  String? _firstPin;
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _onPin(String pin) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'الرجاء إدخال اسم المدير أولاً', error: true);
      return;
    }
    if (_firstPin == null) {
      setState(() => _firstPin = pin);
      _padKey.currentState?.reset();
      return;
    }
    if (pin != _firstPin) {
      showSnack(context, 'الرمزان غير متطابقين، أعد المحاولة', error: true);
      setState(() => _firstPin = null);
      _padKey.currentState?.reset();
      return;
    }
    setState(() => _busy = true);
    try {
      final admin = await ref
          .read(userRepositoryProvider)
          .createUser(name: name, role: UserRole.admin, pin: pin);
      ref.read(dataVersionProvider.notifier).bump();
      ref.read(sessionProvider.notifier).signIn(admin);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
      setState(() => _firstPin = null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant =
        ref.watch(restaurantNameProvider).value ?? defaultRestaurantName;
    final confirming = _firstPin != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const _Brand(),
                  const SizedBox(height: 16),
                  Text(
                    restaurant,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'الإعداد الأولي: إنشاء حساب المدير',
                    style: TextStyle(color: AppColors.muted, fontSize: 15),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    textAlign: TextAlign.start,
                    decoration: const InputDecoration(labelText: 'اسم المدير'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    confirming
                        ? 'أعد إدخال الرمز للتأكيد'
                        : 'أنشئ رمز دخول من 4 إلى 6 أرقام',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PinPad(
                    key: _padKey,
                    submitLabel: confirming ? 'إنشاء الحساب' : 'التالي',
                    onSubmit: _onPin,
                    busy: _busy,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// PIN login. Any active user can sign in with their PIN.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _padKey = GlobalKey<PinPadState>();
  bool _busy = false;

  Future<void> _login(String pin) async {
    setState(() => _busy = true);
    try {
      final user = await ref
          .read(userRepositoryProvider)
          .authenticateByPin(pin);
      if (user == null) {
        if (mounted) showSnack(context, 'الرمز غير صحيح', error: true);
        _padKey.currentState?.reset();
      } else {
        ref.read(sessionProvider.notifier).signIn(user);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurant =
        ref.watch(restaurantNameProvider).value ?? defaultRestaurantName;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  const _Brand(),
                  const SizedBox(height: 16),
                  Text(
                    restaurant,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'أدخل رمز الدخول',
                    style: TextStyle(color: AppColors.muted, fontSize: 15),
                  ),
                  const SizedBox(height: 28),
                  PinPad(
                    key: _padKey,
                    submitLabel: 'دخول',
                    onSubmit: _login,
                    busy: _busy,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navySoft],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: const Icon(
        Icons.receipt_long_rounded,
        color: AppColors.gold,
        size: 42,
      ),
    );
  }
}
