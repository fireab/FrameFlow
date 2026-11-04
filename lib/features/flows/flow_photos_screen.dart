import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/storage/entities/flow_entity.dart';
import '../../state/providers.dart';
import '../timeline/gallery_view.dart';

/// A past Flow's photos, in the same gallery the Timeline uses for the
/// current one.
class FlowPhotosScreen extends ConsumerWidget {
  final FlowEntity flow;

  const FlowPhotosScreen({super.key, required this.flow});

  static Future<void> open(BuildContext context, FlowEntity flow) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => FlowPhotosScreen(flow: flow)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = (ref.watch(photosProvider).valueOrNull ?? const [])
        .where((p) => p.flowId == flow.id)
        .toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.ink),
        title: Text(flow.name, style: AppTextStyles.stepTitle),
      ),
      body: GalleryView(photos: photos),
    );
  }
}
