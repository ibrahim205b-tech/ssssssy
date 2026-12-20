import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_screens.dart';
import '../features/home/home_shell.dart';
import '../shared/widgets.dart';
import 'providers.dart';
import 'theme.dart';

class AlHajjiApp extends ConsumerStatefulWidget {
  const AlHajjiApp({super.key});

  @override
  ConsumerState<AlHajjiApp> createState() => _AlHajjiAppState();
}

class _AlHajjiAppState extends ConsumerState<AlHajjiApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = ref.read(sessionProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        session.markBackgrounded();
      case AppLifecycleState.resumed:
        session.onResumed();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'صرفيات الحجي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        fl.GlobalMaterialLocalizations.delegate,
        fl.GlobalWidgetsLocalizations.delegate,
        fl.GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const RootGate(),
    );
  }
}

/// Decides between first-run setup, the PIN login screen, and the main app.
class RootGate extends ConsumerWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersExist = ref.watch(usersExistProvider);
    return usersExist.when(
      loading: () => const Scaffold(body: LoadingBlock()),
      error: (error, _) => Scaffold(body: ErrorState(error: error)),
      data: (hasUsers) {
        if (!hasUsers) return const SetupScreen();
        final session = ref.watch(sessionProvider);
        if (session.user == null) return const LoginScreen();
        return const HomeShell();
      },
    );
  }
}
