import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/loading_spinner.dart';
import '../../core/widgets/primary_button.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import 'onboarding_step_header.dart';

class OnboardingConnectStep extends ConsumerStatefulWidget {
  const OnboardingConnectStep({super.key});

  @override
  ConsumerState<OnboardingConnectStep> createState() =>
      _OnboardingConnectStepState();
}

class _OnboardingConnectStepState extends ConsumerState<OnboardingConnectStep> {
  late final TextEditingController _tokenController = TextEditingController(
    text: ref.read(appNotifierProvider).token,
  );
  bool _showGuide = false;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OnboardingStepHeader(
            title: 'Connect your storage',
            onBack: notifier.goConnectBackToWelcome,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Text(
              'Bring your own Telegram bot. Your photos are encrypted and saved to a chat only you control — free, unlimited storage with no server in between.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                color: AppColors.inkFaint,
                height: 1.55,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: _BotSetupGuide(
              expanded: _showGuide,
              onToggle: () => setState(() => _showGuide = !_showGuide),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TELEGRAM BOT API TOKEN',
                  style: AppTextStyles.label,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _tokenController,
                  onChanged: notifier.onTokenChange,
                  maxLines: 3,
                  minLines: 3,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: '123456:ABC-DEF1234ghIkl-zyx57W2v1u123ew11',
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      borderSide: const BorderSide(color: AppColors.hairline),
                    ),
                  ),
                ),
                if (state.tokenStatus == TokenStatus.error &&
                    state.tokenErrorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    state.tokenErrorMessage!,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: AppColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.base),
                _ConnectionStatus(
                  status: state.tokenStatus,
                  channelName: state.discoveredChannelName,
                  onTest: notifier.testConnection,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: PrimaryButton(
              label: 'Continue',
              onPressed: state.tokenStatus == TokenStatus.success
                  ? notifier.continueFromToken
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _BotSetupGuide extends StatelessWidget {
  final bool expanded;
  final VoidCallback onToggle;

  const _BotSetupGuide({required this.expanded, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  const Icon(
                    Icons.help_outline,
                    size: 17,
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      "Don't have a bot token yet?",
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      size: 20,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: AppColors.hairline),
                        const SizedBox(height: 14),
                        const _GuideStep(
                          number: 1,
                          text: 'In the Telegram app, search for the official "BotFather" account and open a chat with it.',
                        ),
                        const _GuideStep(
                          number: 2,
                          text: 'Send the command /newbot, then reply with a display name and a unique username ending in "bot" (e.g. AlexProgressBot).',
                        ),
                        const _GuideStep(
                          number: 3,
                          text: 'BotFather replies with an API token that looks like 123456:ABC-DEF1234ghIkl-zyx57W2v1u123ew11 — copy it.',
                        ),
                        const _GuideStep(
                          number: 4,
                          text: 'Paste that token into the field below.',
                        ),
                        const _GuideStep(
                          number: 5,
                          text: 'Important: open a chat with your new bot and send it any message (e.g. "hi"). Telegram bots can\'t message you until you\'ve messaged them first — this is how FrameFlow finds where to store your photos.',
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Your token is a password for this bot — FrameFlow stores it only in this device\'s secure Keychain/Keystore, never on a server.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: AppColors.inkFaint,
                            height: 1.5,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  final int number;
  final String text;

  const _GuideStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            margin: const EdgeInsets.only(top: 1, right: 10),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.infoBg,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: AppColors.inkFaint,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionStatus extends StatelessWidget {
  final TokenStatus status;
  final String? channelName;
  final VoidCallback onTest;

  const _ConnectionStatus({
    required this.status,
    required this.channelName,
    required this.onTest,
  });

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case TokenStatus.idle:
        return _OutlinedActionButton(label: 'Test connection', onTap: onTest);
      case TokenStatus.error:
        return _OutlinedActionButton(label: 'Try again', onTap: onTest);
      case TokenStatus.testing:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 13),
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LoadingSpinner(),
                SizedBox(width: 10),
                Text(
                  'Checking with Telegram…',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        );
      case TokenStatus.success:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          decoration: BoxDecoration(
            color: AppColors.infoBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  color: AppColors.info,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Connected — found "${channelName ?? 'your chat'}"',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppColors.infoText,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _OutlinedActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _OutlinedActionButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.accent),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.accent,
          ),
        ),
      ),
    );
  }
}
