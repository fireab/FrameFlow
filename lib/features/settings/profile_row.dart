import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../state/providers.dart';

class ProfileRow extends ConsumerStatefulWidget {
  const ProfileRow({super.key});

  @override
  ConsumerState<ProfileRow> createState() => _ProfileRowState();
}

class _ProfileRowState extends ConsumerState<ProfileRow> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(appNotifierProvider).profileName,
  );
  late final FocusNode _focusNode = FocusNode()
    ..addListener(() {
      if (!_focusNode.hasFocus) {
        ref.read(appNotifierProvider.notifier).stopEditName();
      }
    });

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appNotifierProvider);
    final notifier = ref.read(appNotifierProvider.notifier);
    final initial = state.profileName.trim().isEmpty
        ? '?'
        : state.profileName.trim()[0].toUpperCase();

    if (state.profileEditing && !_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusNode.requestFocus(),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.screenH),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            margin: const EdgeInsets.only(right: AppSpacing.screenGap),
            decoration: const BoxDecoration(
              color: AppColors.accent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                fontFamily: 'Sora',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (state.profileEditing)
                  TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onChanged: notifier.onProfileNameChange,
                    onSubmitted: (_) => notifier.stopEditName(),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.hairline),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      Text(
                        state.profileName,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: notifier.startEditName,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.panel,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Icon(
                            Icons.edit,
                            size: 11,
                            color: AppColors.inkFaint,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 2),
                const Text(
                  'Tracking since Day 1',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
