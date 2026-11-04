import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/features/onboarding/onboarding_restore_step.dart';
import 'package:frameflow/state/app_notifier.dart';
import 'package:frameflow/state/app_state.dart';
import 'package:frameflow/state/providers.dart';

/// Skips the real bootstrap (which needs the whole service graph).
class _StaticNotifier extends AppNotifier {
  @override
  AppState build() => const AppState(
    screen: AppScreen.onboarding,
    onboardingStep: OnboardingStep.restorePrompt,
    restoreErrorMessage:
        "This code doesn't match this phone's data or the latest backup in "
        'this chat.',
  );
}

void main() {
  testWidgets(
    'recovery-code screen does not overflow with the keyboard open',
    (tester) async {
      // Galaxy A17-sized screen (1080×2340 @ 2.8125) with the keyboard
      // taking the bottom 1008px, as in the device log.
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.8125;
      tester.view.viewInsets = const FakeViewPadding(bottom: 1008);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appNotifierProvider.overrideWith(_StaticNotifier.new)],
          child: const MaterialApp(
            home: Scaffold(body: SafeArea(child: OnboardingRestoreStep())),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Both buttons are still reachable by scrolling.
      await tester.dragUntilVisible(
        find.text("I don't have it — start fresh"),
        find.byType(SingleChildScrollView),
        const Offset(0, -100),
      );
      expect(find.text("I don't have it — start fresh"), findsOneWidget);
    },
  );
}
