import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class WeekActivityBars extends StatelessWidget {
  final List<bool> activity; // length 7, Monday first (this calendar week)
  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  const WeekActivityBars({super.key, required this.activity});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (i) {
          final active = activity[i];
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.panel,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: active ? 1.0 : 0.18,
                        child: Container(
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.accent
                                : AppColors.hairline,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _labels[i],
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9,
                      color: AppColors.inkFainter,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
