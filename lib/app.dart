import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/lock/app_lock_screen.dart';
import 'features/main/main_shell.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'state/app_state.dart';
import 'state/providers.dart';

class FrameFlowApp extends ConsumerStatefulWidget {
  const FrameFlowApp({super.key});

  @override
  ConsumerState<FrameFlowApp> createState() => _FrameFlowAppState();
}

class _FrameFlowAppState extends ConsumerState<FrameFlowApp>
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
    ref.read(appNotifierProvider.notifier).handleAppLifecycleChange(state);
  }

  @override
  Widget build(BuildContext context) {
    final screen = ref.watch(appNotifierProvider.select((s) => s.screen));

    return MaterialApp(
      title: 'Frame Flow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: switch (screen) {
        AppScreen.bootstrapping => const _SplashScreen(),
        AppScreen.onboarding => const OnboardingFlow(),
        AppScreen.main => const MainShell(),
        AppScreen.locked => const AppLockScreen(),
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
