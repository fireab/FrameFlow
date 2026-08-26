import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/main/main_shell.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'state/app_state.dart';
import 'state/providers.dart';

class FrameFlowApp extends ConsumerWidget {
  const FrameFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = ref.watch(appNotifierProvider.select((s) => s.screen));

    return MaterialApp(
      title: 'Frame Flow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: switch (screen) {
        AppScreen.bootstrapping => const _SplashScreen(),
        AppScreen.onboarding => const OnboardingFlow(),
        AppScreen.main => const MainShell(),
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
