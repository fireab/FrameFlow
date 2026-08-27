import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_notifier.dart';
import '../../state/providers.dart';

/// Bottom-of-Settings sync status — what's still pending (photo uploads, a
/// deferred workout/weight/settings backup) and a manual "try now" for a
/// user who doesn't want to wait for the next automatic trigger. Disabled
/// (no tap, no trailing affordance) when there's genuinely nothing pending
/// — there's nothing useful a sync attempt could do in that state.
class SyncStatusSection extends ConsumerStatefulWidget {
  const SyncStatusSection({super.key});

  @override
  ConsumerState<SyncStatusSection> createState() => _SyncStatusSectionState();
}

class _SyncStatusSectionState extends ConsumerState<SyncStatusSection> {
  bool _syncing = false;

  Future<void> _onTap() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final result = await ref.read(appNotifierProvider.notifier).syncNow();
    if (!mounted) return;
    setState(() => _syncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == ManualSyncResult.offline
              ? "You're offline — try again once connected"
              : 'Synced',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(photosProvider).valueOrNull ?? const [];
    final pendingPhotos = photos.where((p) => !p.isUploaded).length;
    final backupDirty = ref.watch(
      appNotifierProvider.select((s) => s.backupDirty),
    );
    final lastBackupAt = ref.watch(settingsProvider).valueOrNull?.lastBackupAt;
    final allSynced = pendingPhotos == 0 && !backupDirty;
    final canSync = !allSynced && !_syncing;

    return GestureDetector(
      onTap: canSync ? _onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.hairline)),
        ),
        child: Row(
          children: [
            Icon(
              allSynced ? Icons.cloud_done_outlined : Icons.cloud_sync_outlined,
              size: 18,
              color: allSynced ? AppColors.inkFaint : AppColors.accent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    allSynced ? 'All synced' : 'Sync pending',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle(allSynced, pendingPhotos, backupDirty, lastBackupAt),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            if (_syncing)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (canSync)
              const Icon(Icons.refresh, size: 17, color: AppColors.inkFaint),
          ],
        ),
      ),
    );
  }

  String _subtitle(
    bool allSynced,
    int pendingPhotos,
    bool backupDirty,
    DateTime? lastBackupAt,
  ) {
    if (!allSynced) {
      final waiting = <String>[
        if (pendingPhotos > 0)
          '$pendingPhotos photo${pendingPhotos == 1 ? '' : 's'} waiting to upload',
        if (backupDirty) 'recent changes waiting to back up',
      ];
      return '${waiting.join(' · ')} — tap to sync';
    }
    if (lastBackupAt == null) return 'Nothing to back up yet';
    final minutes = DateTime.now().difference(lastBackupAt).inMinutes;
    if (minutes < 1) return 'Backed up just now';
    if (minutes < 60) return 'Backed up ${minutes}m ago';
    return 'Backed up ${minutes ~/ 60}h ago';
  }
}
