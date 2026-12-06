import 'package:go_router/go_router.dart';
import 'package:rakatain/core/ui/ui.dart';

class MainShell extends StatelessWidget {
  const MainShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Ic.house, context.l.tabHome),
      (Ic.bookOpen, context.l.tabQuran),
      (Ic.sprout, context.l.tabHabit),
      (Ic.sparkles, context.l.tabWorship),
      (Ic.layoutGrid, context.l.tabMore),
    ];
    return Scaffold(
      body: AnimatedSwitcher(
        duration: Motion.fast,
        child: KeyedSubtree(key: ValueKey(shell.currentIndex), child: shell),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: isNight(context) ? AppColors.nightSurface : AppColors.card,
          border: Border(top: BorderSide(color: isNight(context) ? AppColors.nightLine : AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 41.u,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _TabItem(
                      icon: items[i].$1,
                      label: items[i].$2,
                      selected: i == shell.currentIndex,
                      onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? (isNight(context) ? AppColors.nightInk : AppColors.pine) : AppColors.muted;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            duration: Motion.fast,
            scale: selected ? 1.08 : 1,
            child: Icon(icon, size: 15.u, color: color),
          ),
          SizedBox(height: 1.u),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 8.u,
              color: color,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
