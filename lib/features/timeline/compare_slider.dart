import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// The prototype overlays an invisible native `<input type=range>` on top
/// of hand-drawn divs purely to get drag handling for free while
/// controlling 100% of the visuals manually — reproduced here with a
/// `GestureDetector` computing `sliderPct` from drag position, driving a
/// `ClipRect` reveal, rather than skinning a real `Slider` widget.
class CompareSlider extends StatelessWidget {
  final Widget after;
  final Widget before;
  final String afterLabel;
  final String beforeLabel;
  final double sliderPct; // 0-100
  final void Function(double pct) onChanged;

  const CompareSlider({
    super.key,
    required this.after,
    required this.before,
    required this.afterLabel,
    required this.beforeLabel,
    required this.sliderPct,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusXxl),
      child: SizedBox(
        height: 300,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final dividerX = width * (sliderPct / 100);

            void handleDrag(Offset localPosition) {
              final pct = (localPosition.dx / width * 100).clamp(0.0, 100.0);
              onChanged(pct);
            }

            return GestureDetector(
              onHorizontalDragUpdate: (details) =>
                  handleDrag(details.localPosition),
              onTapDown: (details) => handleDrag(details.localPosition),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  after,
                  Positioned(
                    top: 10,
                    right: 12,
                    child: _Pill(text: afterLabel),
                  ),
                  ClipRect(
                    clipper: _LeftClip(width: dividerX),
                    child: before,
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: _Pill(text: beforeLabel),
                  ),
                  Positioned(
                    left: dividerX - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: Colors.white),
                  ),
                  Positioned(
                    left: dividerX - 16,
                    top: 150 - 16,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LeftClip extends CustomClipper<Rect> {
  final double width;
  const _LeftClip({required this.width});

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(covariant _LeftClip oldClipper) =>
      oldClipper.width != width;
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}
