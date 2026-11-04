import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../services/storage/entities/flow_entity.dart';

/// Asks why the Flow is being stopped. Returns the reason, or null if the
/// user backed out — the Stop button stays disabled until a reason is
/// written, since a stop always carries one.
Future<String?> showStopFlowDialog(BuildContext context, FlowEntity flow) {
  return showDialog<String>(
    context: context,
    builder: (_) => _StopFlowDialog(flow: flow),
  );
}

class _StopFlowDialog extends StatefulWidget {
  final FlowEntity flow;
  const _StopFlowDialog({required this.flow});

  @override
  State<_StopFlowDialog> createState() => _StopFlowDialogState();
}

class _StopFlowDialogState extends State<_StopFlowDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _controller.text.trim();
    return AlertDialog(
      title: Text('Stop "${widget.flow.name}"?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'The Flow ends now instead of on its end date, and all its '
            'locked photos are revealed. This can\'t be undone.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: AppColors.inkFaint,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Why are you stopping? (required)',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: reason.isEmpty
              ? null
              : () => Navigator.of(context).pop(reason),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Stop Flow'),
        ),
      ],
    );
  }
}
