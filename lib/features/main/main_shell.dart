import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_state.dart';
import '../../state/providers.dart';
import '../camera/camera_screen.dart';
import '../settings/settings_screen.dart';
import '../timeline/timeline_screen.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(appNotifierProvider.select((s) => s.tab));
    final notifier = ref.read(appNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: IndexedStack(
          index: MainTab.values.indexOf(tab),
          children: const [TimelineScreen(), CameraScreen(), SettingsScreen()],
        ),
      ),
      bottomNavigationBar: _BottomNav(current: tab, onSelect: notifier.setTab),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final MainTab current;
  final void Function(MainTab) onSelect;

  const _BottomNav({required this.current, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _NavItem(
              label: 'Timeline',
              icon: Icons.timeline,
              active: current == MainTab.timeline,
              onTap: () => onSelect(MainTab.timeline),
            ),
            _NavItem(
              label: 'Camera',
              icon: Icons.camera_alt,
              active: current == MainTab.camera,
              onTap: () => onSelect(MainTab.camera),
            ),
            _NavItem(
              label: 'Settings',
              icon: Icons.settings,
              active: current == MainTab.settings,
              onTap: () => onSelect(MainTab.settings),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.accent : AppColors.inkFainter;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
