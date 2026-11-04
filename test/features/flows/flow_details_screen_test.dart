import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frameflow/features/flows/flow_details_screen.dart';
import 'package:frameflow/services/flows/reveal_dates.dart';
import 'package:frameflow/services/storage/entities/flow_entity.dart';
import 'package:frameflow/state/app_notifier.dart';
import 'package:frameflow/state/app_state.dart';
import 'package:frameflow/state/providers.dart';

/// Records Flow actions instead of touching the database or PIN storage.
class _FakeNotifier extends AppNotifier {
  _FakeNotifier({required this.pinSet});

  bool pinSet;
  final updated = <FlowEntity>[];
  final archived = <FlowEntity>[];
  final stopped = <String>[];

  @override
  AppState build() => const AppState(screen: AppScreen.main);

  @override
  Future<void> updateFlow(FlowEntity flow) async => updated.add(flow);

  @override
  Future<void> archiveFlow(FlowEntity flow) async => archived.add(flow);

  @override
  Future<void> stopFlow(FlowEntity flow, String reason) async =>
      stopped.add(reason);

  @override
  Future<bool> hasPinSet() async => pinSet;

  @override
  Future<bool> verifyPin(String pin) async => pin == '1234';
}

void main() {
  final today = dateOnly(DateTime.now());

  FlowEntity activeFlow() => FlowEntity(
    id: 1,
    name: 'Cut',
    purpose: 'Lean out',
    startDate: addDays(today, -10),
    endDate: addDays(today, 50),
    revealDayKeys: [dayKey(addDays(today, 50))],
    gymWeekdaysMask: 0,
    photoWeekdaysMask: 1,
    createdAt: addDays(today, -10),
  );

  FlowEntity stoppedFlow() => activeFlow()
    ..stoppedAt = addDays(today, -1)
    ..stopReason = 'Injury';

  Future<_FakeNotifier> pumpDetails(
    WidgetTester tester,
    FlowEntity flow, {
    bool pinSet = true,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.8125;
    addTearDown(tester.view.reset);
    final notifier = _FakeNotifier(pinSet: pinSet);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appNotifierProvider.overrideWith(() => notifier),
          flowsProvider.overrideWith((ref) => Stream.value([flow])),
          photosProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => FlowDetailsScreen.open(context, flow.id),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return notifier;
  }

  /// Centers [finder] in the list — not just at its bottom edge, where
  /// the Save bar would catch the tap.
  Future<void> scrollToCenter(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200);
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> enterPin(WidgetTester tester, String pin) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  group('editing a current Flow', () {
    testWidgets('nothing is saved until Save changes is tapped', (
      tester,
    ) async {
      final notifier = await pumpDetails(tester, activeFlow());
      expect(find.text('No changes to save'), findsOneWidget);

      await scrollToCenter(tester, find.text('Mon').first);
      await tester.tap(find.text('Mon').first);
      await tester.pump();

      expect(notifier.updated, isEmpty);
      expect(find.text('Save changes'), findsOneWidget);

      await tester.tap(find.text('Save changes'));
      await tester.pump();
      expect(notifier.updated, hasLength(1));
      expect(notifier.updated.single.gymWeekdays[1], isTrue);
    });

    testWidgets('leaving with unsaved edits asks to discard', (tester) async {
      await pumpDetails(tester, activeFlow());
      await scrollToCenter(tester, find.text('Mon').first);
      await tester.tap(find.text('Mon').first);
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('leaving with no edits just goes back', (tester) async {
      await pumpDetails(tester, activeFlow());
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  testWidgets('stopping needs a reason, then the right PIN', (tester) async {
    final notifier = await pumpDetails(tester, activeFlow());
    await scrollToCenter(tester, find.text('Stop this Flow'));
    await tester.tap(find.text('Stop this Flow'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Injured my knee');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Stop Flow'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(notifier.stopped, isEmpty);

    await enterPin(tester, '1234');
    expect(notifier.stopped, ['Injured my knee']);
  });

  group('archiving a finished Flow', () {
    testWidgets('warns, then needs the right PIN', (tester) async {
      final notifier = await pumpDetails(tester, stoppedFlow());

      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Archive "Cut"?'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your PIN'), findsOneWidget);

      await enterPin(tester, '9999');
      expect(find.text('Wrong PIN — try again.'), findsOneWidget);
      expect(notifier.archived, isEmpty);

      await enterPin(tester, '1234');
      expect(notifier.archived, hasLength(1));
    });

    testWidgets('cancelling the warning archives nothing', (tester) async {
      final notifier = await pumpDetails(tester, stoppedFlow());
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your PIN'), findsNothing);
      expect(notifier.archived, isEmpty);
    });

    testWidgets('with no PIN set, asks to set one first', (tester) async {
      final notifier = await pumpDetails(tester, stoppedFlow(), pinSet: false);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Archive'));
      await tester.pumpAndSettle();

      expect(find.text('Set a PIN first'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(notifier.archived, isEmpty);
    });
  });
}
