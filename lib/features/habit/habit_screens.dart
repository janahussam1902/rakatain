import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/domain/planning.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/flow/flow_screen.dart';

final _habitProgressProvider = storeQuery<HabitProgress?>((store, _) async {
  final run = await store.activeHabit();
  return run == null ? null : store.habitProgress(run.id);
});

/// Tab root: offer (20) when no habit runs, otherwise today's card (21).
class HabitTabScreen extends ConsumerWidget {
  const HabitTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(activeHabitProvider);
    return run.when(
      loading: () => const Scaffold(),
      error: (_, _) => const Scaffold(),
      data: (habit) => habit == null ? const HabitOfferScreen() : const HabitTodayScreen(),
    );
  }
}

class HabitOfferScreen extends ConsumerWidget {
  const HabitOfferScreen({super.key});

  Future<void> _begin(BuildContext context, WidgetRef ref) async {
    await context.openWithIntro(ref, 'habit', '/habit/summary');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScreen(
      back: false,
      title: context.l.tabHabit,
      children: [
        Muted(context.l.nextHabit40, size: 10),
        Heading(context.l.mulkBeforeSleep, size: 15),
        const AyahCard(surah: 67, ayah: 1, size: 14, mark: true),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(context.l.whyLabel),
              SizedBox(height: 3.u),
              const HadithCard('mulk1', size: 11, boxed: false),
              SizedBox(height: 3.u),
              const HadithCard('mulk2', size: 11, boxed: false),
              SizedBox(height: 3.u),
              Muted(context.l.mulkLength, center: true),
            ],
          ),
        ),
        KeyValueRow(context.l.timeLabel, context.l.time1030),
        AppButton(context.l.startTonight, onTap: () => _begin(context, ref)),
        AppButton(context.l.otherHabit, tone: ButtonTone.text, onTap: () => context.push('/nawafil')),
      ],
    );
  }
}

/// Summary from the section's answers.
class HabitSummaryScreen extends ConsumerWidget {
  const HabitSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(_habitAnswersProvider).value ?? const {};
    final reason = answers[0] ?? context.l.reasonDefault;
    final small = answers[2] ?? context.l.small5;
    final slot = answers[3] ?? context.l.slotSleep;
    return AppScreen(
      title: context.l.choicesSummary,
      rafiq: false,
      footer: Row(
        children: [
          Expanded(
            child: AppButton(
              context.l.start,
              onTap: () async {
                final title = context.l.mulkBeforeSleep;
                final smallText = context.l.smallListen(small);
                final store = ref.read(storeProvider);
                final l = context.l;
                await store.startHabit(
                  title: title,
                  reference: '/mushaf?surah=67',
                  reason: reason,
                  smallVersion: smallText,
                  reminderMinutes: 22 * 60 + 30,
                );
                await ref.read(remindersProvider).planHabit(l);
                if (context.mounted) context.go('/habit');
              },
            ),
          ),
          SizedBox(width: 5.u),
          Expanded(
            child: AppButton(
              context.l.edit,
              tone: ButtonTone.outline,
              onTap:
                  () => context.pushReplacement('/flow/habit?then=${Uri.encodeComponent('/habit/summary')}'),
            ),
          ),
        ],
      ),
      children: [
        Muted(context.l.summaryNote, size: 10),
        AppCard(
          child: Column(
            children: [
              KeyValueRow(context.l.sumHabit, context.l.mulkNightly),
              KeyValueRow(context.l.sumReason, reason),
              KeyValueRow(context.l.sumSmall, context.l.smallListen(small)),
              KeyValueRow(context.l.sumWhen, slot),
            ],
          ),
        ),
      ],
    );
  }
}

final _habitAnswersProvider = storeQuery((s, _) => s.answers('habit'));

class HabitTodayScreen extends ConsumerWidget {
  const HabitTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(activeHabitProvider).value;
    final progress = ref.watch(_habitProgressProvider).value;
    if (run == null) return const Scaffold();
    final now = DateTime.now();
    final done = progress?.isDone(now) ?? false;
    final excused = progress?.isExcused(now) ?? false;
    final store = ref.read(storeProvider);
    final day = progress?.day ?? 0;
    return AppScreen(
      back: false,
      title: context.l.tabHabit,
      trailing: BarIcon(Ic.smile, label: context.l.weeklyTrait, onTap: () => context.push('/weekly-trait')),
      children: [
        Heading(run.title, size: 14, center: true),
        Center(child: Pill(context.l.dayOf40(day), selected: true)),
        AppCard(child: DotGrid(total: 40, done: day)),
        Row(
          children: [
            Expanded(
              child: AppCard(
                onTap: done ? null : () => store.markHabit(run.id, now, 'done'),
                child: Column(
                  children: [
                    Icon(done ? Ic.circleCheck : Ic.circle, size: 15.u, color: AppColors.pine),
                    Muted(context.l.habitDone, center: true),
                  ],
                ),
              ),
            ),
            SizedBox(width: 5.u),
            Expanded(
              child: AppCard(
                onTap: excused ? null : () => store.markHabit(run.id, now, 'excused'),
                child: Column(
                  children: [
                    Icon(excused ? Ic.circleCheck : Ic.moon, size: 15.u, color: AppColors.amber),
                    Muted(context.l.excuseDay, center: true),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (run.reference != null) AppButton(context.l.openHabit, onTap: () => context.push(run.reference!)),
        if (run.smallVersion != null)
          AppButton(
            context.l.smallVersion(run.smallVersion!),
            tone: ButtonTone.soft,
            onTap: () => store.markHabit(run.id, now, 'done'),
          ),
        if (run.reason != null) InfoCard(child: Body(context.l.yourReason(run.reason!), size: 10)),
        const HadithCard('adwam', size: 11),
      ],
    );
  }
}

class NightMessageScreen extends ConsumerWidget {
  const NightMessageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(activeProfileProvider).value?.name;
    return AppScreen(
      night: true,
      rafiq: false,
      title: context.l.beforeSleep,
      footer: AppButton(context.l.readTogether, onTap: () => context.push('/mushaf?surah=67')),
      children: [
        SizedBox(height: 8.u),
        Text(
          name == null ? context.l.nightMsg : context.l.nightMsgNamed(name),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.u, height: 1.6, color: AppColors.nightInk),
        ),
        const HadithCard('mulk2', size: 11.5),
      ],
    );
  }
}

/// Weekly character focus, private and pointless to compare.
class WeeklyTraitScreen extends ConsumerStatefulWidget {
  const WeeklyTraitScreen({super.key});

  @override
  ConsumerState<WeeklyTraitScreen> createState() => _WeeklyTraitScreenState();
}

class _WeeklyTraitScreenState extends ConsumerState<WeeklyTraitScreen> {
  bool? _result;

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.weeklyTrait,
      footer: Row(
        children: [
          Expanded(
            child: AppButton(
              context.l.succeeded,
              onTap: () async {
                setState(() => _result = true);
                await ref.read(storeProvider).logEvent('trait', ref: 'tongue');
              },
            ),
          ),
          SizedBox(width: 5.u),
          Expanded(
            child: AppButton(
              context.l.hardToday,
              tone: ButtonTone.outline,
              onTap: () => setState(() => _result = false),
            ),
          ),
        ],
      ),
      children: [
        Muted(context.l.thisWeek, size: 10),
        Heading(context.l.traitTongue, size: 15),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Heading(context.l.whyLabel), Body(context.l.traitWhy, size: 10)],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Heading(context.l.todaySituation), Body(context.l.traitSituation, size: 10)],
          ),
        ),
        if (_result != null)
          Reveal(child: InfoCard(child: Body(_result! ? context.l.traitWin : context.l.traitHard, size: 10))),
      ],
    );
  }
}
