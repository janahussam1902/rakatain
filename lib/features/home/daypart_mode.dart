import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/core/domain/planning.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/quran/quran_common.dart';

/// What the home screen offers for each part of the day. Night has its own
/// sleep mode; the rest open [DaypartModeScreen].
class DaypartMode {
  const DaypartMode(this.part, this.icon, this.colors, this.light);

  final String part;
  final IconData icon;
  final List<Color> colors;

  /// True when the hero is pale enough to need dark text.
  final bool light;

  static DaypartMode? of(Daypart part) => switch (part) {
    Daypart.dawn => const DaypartMode('dawn', Ic.sunrise, [Color(0xFF2F4F4A), Color(0xFFC29B70)], false),
    Daypart.morning => const DaypartMode('morning', Ic.sun, [Color(0xFFF1E2C3), Color(0xFFFAF6EE)], true),
    Daypart.noon => const DaypartMode('noon', Ic.coffee, [Color(0xFFDCE8DF), Color(0xFFFAF6EE)], true),
    Daypart.afternoon || Daypart.evening => const DaypartMode(
      'evening',
      Ic.sunset,
      [Color(0xFF5E4630), Color(0xFFB58A5C)],
      false,
    ),
    Daypart.night => null,
  };

  static DaypartMode? named(String part) => switch (part) {
    'dawn' => of(Daypart.dawn),
    'morning' => of(Daypart.morning),
    'noon' => of(Daypart.noon),
    'evening' => of(Daypart.evening),
    _ => null,
  };

  String title(BuildContext context) => switch (part) {
    'dawn' => context.l.modeDawnTitle,
    'morning' => context.l.modeMorningTitle,
    'noon' => context.l.modeNoonTitle,
    _ => context.l.modeEveningTitle,
  };

  String sub(BuildContext context) => switch (part) {
    'dawn' => context.l.modeDawnSub,
    'morning' => context.l.modeMorningSub,
    'noon' => context.l.modeNoonSub,
    _ => context.l.modeEveningSub,
  };
}

class DaypartModeScreen extends ConsumerWidget {
  const DaypartModeScreen({required this.part, super.key});

  final String part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = DaypartMode.named(part) ?? DaypartMode.of(Daypart.morning)!;
    final (body, hadith, actions) = switch (mode.part) {
      'dawn' => (
        context.l.modeDawnBody,
        'fajr',
        [
          (Ic.sunrise, context.l.modeActFajrSunnah, () => context.push('/nawafil/fajr')),
          (Ic.sparkles, context.l.adhkarMorning, () => context.push('/adhkar/morning')),
          (Ic.bookOpen, context.l.modeActWird, () => openWird(context, ref)),
        ],
      ),
      'morning' => (
        context.l.modeMorningBody,
        'bukur',
        [
          (Ic.sparkles, context.l.adhkarMorning, () => context.push('/adhkar/morning')),
          (Ic.sun, context.l.modeActDuha, () => context.push('/nawafil/duha')),
          (Ic.bookOpen, context.l.modeActWird, () => openWird(context, ref)),
        ],
      ),
      'noon' => (
        context.l.modeNoonBody,
        'kalimatan',
        [
          (Ic.mapPinned, context.l.modeActPrayers, () => context.go('/worship')),
          (Ic.circleDot, context.l.modeActTasbih, () => context.push('/tasbih')),
          (Ic.bookOpen, context.l.modeActPage, () => context.push('/mushaf')),
        ],
      ),
      _ => (
        context.l.modeEveningBody,
        'baqaraEnd',
        [
          (Ic.sparkles, context.l.adhkarEvening, () => context.push('/adhkar/evening')),
          (
            Ic.headphones,
            context.l.modeActBaqaraEnd,
            () async {
              await ref.read(quranAudioProvider).playRange(context, 2, 285, 286);
              if (context.mounted) context.push('/player');
            },
          ),
          (Ic.bookOpen, context.l.modeActMulk, () => context.push('/mushaf?surah=67&visit=1')),
        ],
      ),
    };
    final ink = mode.light ? AppColors.ink : Colors.white;
    return AppScreen(
      title: mode.title(context),
      gap: 9,
      children: [
        _Hero(mode: mode, ink: ink, body: body),
        HadithCard(hadith, size: 11.5),
        for (final (icon, label, onTap) in actions)
          AppCard(
            onTap: onTap,
            child: Row(
              children: [
                FeatureArt(icon, size: 16),
                SizedBox(width: 8.u),
                Expanded(child: Heading(label, size: 11)),
                Icon(Ic.chevronLeft, size: 13.u, color: isNight(context) ? AppColors.nightMuted : AppColors.muted),
              ],
            ),
          ),
      ],
    );
  }
}

class _Hero extends StatefulWidget {
  const _Hero({required this.mode, required this.ink, required this.body});

  final DaypartMode mode;
  final Color ink;
  final String body;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.fromLTRB(12.u, 16.u, 12.u, 14.u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18.u),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: mode.colors),
        boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.08), blurRadius: 16.u, offset: Offset(0, 6.u))],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: StarLattice(color: widget.ink.withValues(alpha: 0.07))),
          Column(
        children: [
          AnimatedBuilder(
            animation: _float,
            builder:
                (context, child) => Transform.translate(
                  offset: Offset(0, -4.u * Curves.easeInOut.transform(_float.value)),
                  child: child,
                ),
            child: FeatureArt(mode.icon, size: 34),
          ),
          SizedBox(height: 8.u),
          Text(
            mode.sub(context),
            style: TextStyle(fontSize: 15.u, fontWeight: FontWeight.w700, color: widget.ink),
          ),
          SizedBox(height: 4.u),
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.u, height: 1.6, color: widget.ink.withValues(alpha: 0.85)),
          ),
        ],
      ),
        ],
      ),
    );
  }
}
