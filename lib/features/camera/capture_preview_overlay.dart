import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/primary_button.dart';

/// Shown right after the shutter fires, before anything is compressed,
/// encrypted, or queued — nothing is written to disk until [onSave] is
/// tapped, so [onDiscard] simply drops the in-memory bytes.
class CapturePreviewOverlay extends StatelessWidget {
  final Uint8List bytes;
  final VoidCallback onDiscard;
  final VoidCallback onSave;

  const CapturePreviewOverlay({
    super.key,
    required this.bytes,
    required this.onDiscard,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.ink,
      child: Column(
        children: [
          Expanded(
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              color: AppColors.background,
              child: Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: 'Discard',
                      outlined: true,
                      onPressed: onDiscard,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.base),
                  Expanded(
                    child: PrimaryButton(label: 'Save', onPressed: onSave),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
