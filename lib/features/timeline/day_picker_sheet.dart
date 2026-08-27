import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/unlock_text.dart';
import '../../services/storage/entities/photo_entity.dart';
import 'timeline_view_model.dart';

String _formatTimeOfDay(DateTime t) {
  final hour24 = t.hour;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:${t.minute.toString().padLeft(2, '0')} $period';
}

/// Bottom sheet for picking Compare's before/after photo. Lists one row
/// per **calendar day** (not one row per photo) — a day with multiple
/// captures (`SettingsEntity.maxPhotosPerDay` > 1) expands into a second
/// screen, within the same sheet, to pick which of that day's photos to
/// use. Days/photos outside [minIndex]..[maxIndex] are shown disabled —
/// the caller passes bounds that keep the before day on/before the after
/// day and vice versa, so that constraint is enforced by what's
/// selectable, not after the fact.
Future<int?> showDayPickerSheet(
  BuildContext context, {
  required String title,
  required List<PhotoEntity> unlocked,
  required DateTime firstCaptureAt,
  required int minIndex,
  required int maxIndex,
  required int currentIndex,
}) {
  final groups = groupUnlockedByDay(unlocked);

  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    isScrollControlled: true,
    builder: (sheetContext) {
      return _DayPickerSheetBody(
        title: title,
        groups: groups,
        unlocked: unlocked,
        firstCaptureAt: firstCaptureAt,
        minIndex: minIndex,
        maxIndex: maxIndex,
        currentIndex: currentIndex,
      );
    },
  );
}

class _DayPickerSheetBody extends StatefulWidget {
  final String title;
  final List<DayGroup> groups;
  final List<PhotoEntity> unlocked;
  final DateTime firstCaptureAt;
  final int minIndex;
  final int maxIndex;
  final int currentIndex;

  const _DayPickerSheetBody({
    required this.title,
    required this.groups,
    required this.unlocked,
    required this.firstCaptureAt,
    required this.minIndex,
    required this.maxIndex,
    required this.currentIndex,
  });

  @override
  State<_DayPickerSheetBody> createState() => _DayPickerSheetBodyState();
}

class _DayPickerSheetBodyState extends State<_DayPickerSheetBody> {
  DayGroup? _expandedGroup;

  bool _groupHasSelectableIndex(DayGroup group) => group.photoIndices.any(
    (i) => i >= widget.minIndex && i <= widget.maxIndex,
  );

  @override
  Widget build(BuildContext context) {
    final expanded = _expandedGroup;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 20, 8),
            child: Row(
              children: [
                if (expanded != null)
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppColors.ink),
                    onPressed: () => setState(() => _expandedGroup = null),
                  )
                else
                  const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    expanded != null
                        ? dayLabel(
                            widget.unlocked[expanded.photoIndices.first],
                            widget.firstCaptureAt,
                          )
                        : widget.title,
                    style: const TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: expanded == null
                ? _buildDayList(context)
                : _buildPhotoList(context, expanded),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildDayList(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: widget.groups.length,
      itemBuilder: (context, i) {
        final group = widget.groups[i];
        final enabled = _groupHasSelectableIndex(group);
        final selected = group.photoIndices.contains(widget.currentIndex);
        final representativePhoto = widget.unlocked[group.photoIndices.first];
        final multiplePhotos = group.photoIndices.length > 1;

        return ListTile(
          enabled: enabled,
          onTap: !enabled
              ? null
              : () {
                  if (!multiplePhotos) {
                    Navigator.of(context).pop(group.photoIndices.first);
                  } else {
                    setState(() => _expandedGroup = group);
                  }
                },
          title: Text(
            dayLabel(representativePhoto, widget.firstCaptureAt),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: enabled ? AppColors.ink : AppColors.inkFainter,
            ),
          ),
          subtitle: multiplePhotos
              ? Text(
                  '${group.photoIndices.length} photos',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.inkFaint,
                  ),
                )
              : null,
          trailing: multiplePhotos
              ? Icon(
                  Icons.chevron_right,
                  color: enabled ? AppColors.inkFaint : AppColors.inkFainter,
                )
              : (selected
                    ? const Icon(Icons.check, color: AppColors.accent, size: 20)
                    : null),
        );
      },
    );
  }

  Widget _buildPhotoList(BuildContext context, DayGroup group) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: group.photoIndices.length,
      itemBuilder: (context, i) {
        final photoIndex = group.photoIndices[i];
        final photo = widget.unlocked[photoIndex];
        final enabled =
            photoIndex >= widget.minIndex && photoIndex <= widget.maxIndex;
        final selected = photoIndex == widget.currentIndex;

        return ListTile(
          enabled: enabled,
          onTap: enabled ? () => Navigator.of(context).pop(photoIndex) : null,
          title: Text(
            _formatTimeOfDay(photo.capturedAt),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: enabled ? AppColors.ink : AppColors.inkFainter,
            ),
          ),
          trailing: selected
              ? const Icon(Icons.check, color: AppColors.accent, size: 20)
              : null,
        );
      },
    );
  }
}
