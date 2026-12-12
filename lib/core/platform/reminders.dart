import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:rakatain/core/content/content.dart';
import 'package:rakatain/core/content/library_content.dart';
import 'package:rakatain/core/data/app_store.dart';
import 'package:rakatain/core/domain/companion.dart';
import 'package:rakatain/core/domain/planning.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/l10n/gen/app_localizations.dart';

/// Notification ids are grouped in ranges so each group can be re-planned alone.
abstract final class NoticeIds {
  static const adhan = 1000;
  static const preAdhan = 1100;
  static const fajrAlarm = 2000;
  static const qiyamAlarm = 2100;
  static const suhoorAlarm = 2200;
  static const name = 3000;
  static const hifz = 3100;
  static const habit = 3400;
  static const followUp = 3500;
  static const dua = 3600;
  static const verse = 3700;
  static const broadcast = 3950;
  static const missed = 3960;
  static const comeback = 3970;
  static const qada = 3800;
  static const companion = 4000;
}

/// Plans every local reminder from the settings. Everything here runs on the
/// device; iOS keeps only 64 pending notifications, so prayers plan three days.
class Reminders {
  Reminders({
    required this.store,
    required this.content,
    required this.notifications,
    required this.alarms,
    Future<LibraryContent> Function()? library,
    Future<String> Function()? companion,
  }) : _library = library ?? (() => LibraryContent.load(rootBundle)),
       _companionSource = companion ?? (() => rootBundle.loadString('assets/content/companion.json'));

  final AppStore store;
  final AppContent content;
  final NotificationService notifications;
  final AlarmService alarms;
  final Future<LibraryContent> Function() _library;
  final Future<String> Function() _companionSource;
  CompanionPlanner? _planner;

  static const _adhanDays = 3;
  static const _preAdhanDays = 2;
  static const preAdhanLead = Duration(minutes: 15);

  /// How long the app may stay closed before a nudge to come back and read,
  /// and the waking hours such a nudge may land in.
  static const comebackAfter = Duration(hours: 2);
  static const _comebackFrom = 8;
  static const _comebackUntil = 22;

  /// A habit with no reminder time of its own is recalled at midday.
  static const _habitDefaultMinutes = 13 * 60 + 30;

  /// iOS keeps 64 pending notifications. Prayers take 15 and the companion
  /// about 20 over two days, so daily lines plan four days and weekly ones three.
  static const _companionDays = 2;
  static const _dailyDays = 4;
  static const _shortDays = 3;
  static const _hadithLength = 220;
  static const fajrAttempts = [0, 5, 12, 22, 57];

  Future<void> replanAll(PrayerSchedule schedule, AppLocalizations l) async {
    await planAdhan(schedule, l);
    await planPreAdhan(schedule, l);
    await planFajrAlarm(schedule, l);
    await planQiyam(schedule, l);
    await planDailyName(l);
    await planDailyVerse(l);
    await planQada(l);
    await planHabit(l);
    await planMissedDay(l);
    await cancelComeback();
    await planCompanion(schedule);
  }

  /// Every reminder opens with the reader's first name, so it reads as a
  /// message to them rather than a broadcast.
  Future<void> _schedule(LocalNotice notice) async {
    final name = (await store.adultProfile())?.name?.trim().split(RegExp(r'\s+')).first ?? '';
    if (name.isEmpty || notice.title.startsWith(name)) return notifications.schedule(notice);
    return notifications.schedule(
      LocalNotice(
        id: notice.id,
        at: notice.at,
        title: '$name، ${notice.title}',
        body: notice.body,
        channel: notice.channel,
        payload: notice.payload,
        actions: notice.actions,
        fullSound: notice.fullSound,
      ),
    );
  }

  Future<CompanionPlanner> _companion() async {
    final cached = _planner;
    if (cached != null) return cached;
    final sound = [
      for (final h in content.hadith.values)
        if (!(h.grade ?? '').contains('\u0636\u0639\u064A\u0641') && h.text.length <= _hadithLength) h,
    ];
    CompanionHadith? lookup(String id) {
      final h = content.hadith[id];
      if (h == null || (h.grade ?? '').contains('\u0636\u0639\u064A\u0641')) return null;
      return CompanionHadith(h.text, h.sources.first);
    }

    return _planner = CompanionPlanner(
      content: jsonDecode(await _companionSource()) as Map<String, dynamic>,
      hadith: lookup,
      hadithOfDay: (n) {
        final h = sound[n % sound.length];
        return CompanionHadith(h.text, h.sources.first);
      },
      surahName: (n) => content.quran.surah(n).name,
      surahWords: (n) => content.quran.surah(n).ayahs.join(' ').split(' ').length,
      ayahText: (s, a) => forSystemFont(content.quran.ayah(s, a)),
    );
  }

  /// The reader's open duas, quoted at the moments a dua is most hoped to be
  /// answered, unless they asked to keep them off the lock screen.
  Future<List<String>> _duasForNotices() async {
    if (!await store.flag('dua_in_notice', fallback: true)) return const [];
    return [for (final row in await store.privateDuas('open')) row['body']! as String];
  }

  /// The day-long companion: adhkar, a dhikr to repeat, a surah, a hadith,
  /// Friday's hours and the last third of the night, about three hours apart.
  Future<void> planCompanion(PrayerSchedule schedule) async {
    await notifications.cancelRange(NoticeIds.companion, NoticeIds.companion + 39);
    if (!await store.flag('companion', fallback: true)) return;
    final planner = await _companion();
    final duas = await _duasForNotices();
    final night = await store.flag('night_third', fallback: true);
    final now = store.now;
    for (var d = 0; d < _companionDays; d++) {
      final date = now.add(Duration(days: d));
      final notices = planner.day(schedule.day(date), nightThird: schedule.lastThirdStart(date), duas: duas, night: night);
      for (final (i, notice) in notices.indexed) {
        if (notice.at.isBefore(now)) continue;
        await _schedule(
          LocalNotice(
            id: NoticeIds.companion + d * 20 + i,
            at: notice.at,
            title: notice.title,
            body: notice.body,
            channel: 'daily',
            payload: notice.route,
          ),
        );
      }
    }
  }

  /// Opening the app pushes this forward, so it only arrives on a day the
  /// reader did not open it: one gentle evening line and a verse on remembrance.
  Future<void> planMissedDay(AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.missed, NoticeIds.missed + 2);
    if (!await store.flag('missed_nudge', fallback: true)) return;
    const verses = [(13, 28, 0, null), (2, 152, 0, null), (57, 16, 0, 9), (33, 41, 0, null)];
    final now = store.now;
    for (var d = 1; d <= 2; d++) {
      final date = now.add(Duration(days: d));
      final (s, a, from, until) = verses[(date.difference(DateTime(2026)).inDays) % verses.length];
      await _schedule(
        LocalNotice(
          id: NoticeIds.missed + d,
          at: DateTime(date.year, date.month, date.day, 20, 30),
          title: l.noticeMissedTitle,
          body: '${content.quran.slice(s, a, from, until)} ﴿${content.quran.surah(s).name} $a﴾',
          channel: 'daily',
          payload: '/home',
        ),
      );
    }
  }

  /// Called whenever the app is left. Coming back cancels it through
  /// [cancelComeback], so it only arrives after a real absence.
  Future<void> planComeback() async {
    await cancelComeback();
    if (!await store.flag('missed_nudge', fallback: true)) return;
    final at = store.now.add(comebackAfter);
    if (at.hour < _comebackFrom || at.hour >= _comebackUntil) return;
    final planner = await _companion();
    final (title, body) = planner.comeback(CompanionPlanner.dayNumber(at) * 3 + at.hour ~/ 5);
    await _schedule(
      LocalNotice(id: NoticeIds.comeback, at: at, title: title, body: body, channel: 'daily', payload: '/quran'),
    );
  }

  Future<void> cancelComeback() => notifications.cancel(NoticeIds.comeback);

  /// A quarter of an hour before each adhan: time to make wudu and get ready.
  Future<void> planPreAdhan(PrayerSchedule schedule, AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.preAdhan, NoticeIds.preAdhan + 19);
    if (!await store.flag('adhan_enabled', fallback: true)) return;
    if (await store.setting('excused_since') != null && await store.flag('excused_quiet')) return;
    final now = store.now;
    final labels = [l.prayerFajr, l.prayerDhuhr, l.prayerAsr, l.prayerMaghrib, l.prayerIsha];
    final planner = await _companion();
    for (var d = 0; d < _preAdhanDays; d++) {
      final day = schedule.day(now.add(Duration(days: d)));
      for (final prayer in Prayer.values) {
        final at = day.timeOf(prayer).subtract(preAdhanLead);
        if (at.isBefore(now)) continue;
        await _schedule(
          LocalNotice(
            id: NoticeIds.preAdhan + d * 10 + prayer.index,
            at: at,
            title: l.noticePreAdhanTitle(labels[prayer.index]),
            body: planner.preAdhanBody(at, prayer.index),
            channel: 'daily',
            payload: '/prayer/log',
          ),
        );
      }
    }
  }

  Future<void> planAdhan(PrayerSchedule schedule, AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.adhan, NoticeIds.adhan + 99);
    if (!await store.flag('adhan_enabled', fallback: true)) return;
    if (await store.setting('excused_since') != null && await store.flag('excused_quiet')) return;
    final now = store.now;
    final labels = [l.prayerFajr, l.prayerDhuhr, l.prayerAsr, l.prayerMaghrib, l.prayerIsha];
    final planner = await _companion();
    final duas = await _duasForNotices();
    for (var d = 0; d < _adhanDays; d++) {
      final day = schedule.day(now.add(Duration(days: d)));
      for (final prayer in Prayer.values) {
        final at = day.timeOf(prayer);
        if (at.isBefore(now)) continue;
        await _schedule(
          LocalNotice(
            id: NoticeIds.adhan + d * 10 + prayer.index,
            at: at,
            title: l.noticeAdhanTitle(labels[prayer.index]),
            body: planner.adhanBody(at, prayer.index, duas),
            channel: 'adhan',
            fullSound: true,
            payload: '/prayer/log',
            actions: [NoticeAction('prayed:${prayer.index}', l.actionPrayed), NoticeAction('later', l.actionLater)],
          ),
        );
      }
    }
  }

  Future<void> planFajrAlarm(PrayerSchedule schedule, AppLocalizations l) async {
    for (var i = 0; i < fajrAttempts.length; i++) {
      await alarms.cancel(NoticeIds.fajrAlarm + i);
    }
    if (!await store.flag('fajr_alarm', fallback: false)) return;
    final now = store.now;
    var day = schedule.day(now);
    if (day.fajr.isBefore(now)) day = schedule.day(now.add(const Duration(days: 1)));
    final advance = int.tryParse(await store.setting('fajr_advance') ?? '') ?? 0;
    final vibrate = await store.flag('vibrate_only');
    for (var i = 0; i < fajrAttempts.length; i++) {
      final at = day.fajr.add(Duration(minutes: fajrAttempts[i] - advance));
      if (at.isAfter(day.sunrise) || at.isBefore(now)) continue;
      await alarms.schedule(
        AlarmRequest(
          id: NoticeIds.fajrAlarm + i,
          at: at,
          title: l.noticeFajrTitle,
          body: l.noticeFajrBody,
          vibrateOnly: vibrate,
        ),
      );
    }
  }

  Future<void> planQiyam(PrayerSchedule schedule, AppLocalizations l) async {
    await alarms.cancel(NoticeIds.qiyamAlarm);
    final plan = await store.setting('qiyam_plan');
    if (plan == null) return;
    final now = store.now;
    for (var d = 0; d < 7; d++) {
      final night = now.add(Duration(days: d));
      final eligible = switch (plan) {
        'nightly' => true,
        'thu_fri' => night.weekday == DateTime.thursday || night.weekday == DateTime.friday,
        _ => night.weekday == DateTime.thursday,
      };
      final at = schedule.lastThirdStart(night);
      if (eligible && at.isAfter(now)) {
        await alarms.schedule(
          AlarmRequest(id: NoticeIds.qiyamAlarm, at: at, title: l.noticeQiyamTitle, body: l.noticeQiyamBody),
        );
        return;
      }
    }
  }

  Future<void> planDailyName(AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.name, NoticeIds.name + 13);
    if (!await store.flag('daily_name', fallback: true)) return;
    final names = content.names;
    final now = store.now;
    final minutes = int.tryParse(await store.setting('name_minutes') ?? '') ?? 510;
    for (var d = 0; d < _dailyDays; d++) {
      final date = now.add(Duration(days: d));
      final at = DateTime(date.year, date.month, date.day).add(Duration(minutes: minutes));
      if (at.isBefore(now)) continue;
      final name = names[nameIndexFor(date, names.length)];
      await _schedule(
        LocalNotice(
          id: NoticeIds.name + d,
          at: at,
          title: l.noticeNameTitle(name['name'] as String),
          body: name['meaning'] as String,
          channel: 'daily',
          payload: '/names/${names.indexOf(name)}',
        ),
      );
    }
  }

  /// The verse of the day, timed for the evening unless the user moved it.
  Future<void> planDailyVerse(AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.verse, NoticeIds.verse + 13);
    if (!await store.flag('daily_verse', fallback: true)) return;
    final library = await _library();
    final now = store.now;
    final minutes = int.tryParse(await store.setting('verse_minutes') ?? '') ?? 1260;
    for (var d = 0; d < _dailyDays; d++) {
      final date = now.add(Duration(days: d));
      final at = DateTime(date.year, date.month, date.day).add(Duration(minutes: minutes));
      if (at.isBefore(now)) continue;
      final (topic, verse) = library.verseOfDay(date);
      final words = content.quran.ayah(verse.surah, verse.ayah).split(' ');
      final text = verse.hasSlice ? words.sublist(verse.from!, verse.until).join(' ') : words.join(' ');
      await _schedule(
        LocalNotice(
          id: NoticeIds.verse + d,
          at: at,
          title: l.noticeVerseTitle(topic.title),
          body: '$text ﴿${content.quran.surah(verse.surah).name} ${verse.ayah}﴾',
          channel: 'daily',
          payload: '/verse/${topic.key}/${topic.verses.indexOf(verse)}',
        ),
      );
    }
  }

  /// A gentle daily nudge while missed prayers or fasts are still owed.
  Future<void> planQada(AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.qada, NoticeIds.qada + 6);
    final raw = await store.setting('qada_plan');
    if (raw == null) return;
    final left = ((jsonDecode(raw) as Map<String, dynamic>)['left'] as List).cast<int>();
    final owed = left.fold<int>(0, (a, b) => a + b);
    if (owed == 0) return;
    final now = store.now;
    final minutes = int.tryParse(await store.setting('qada_minutes') ?? '') ?? 1290;
    for (var d = 0; d < _shortDays; d++) {
      final date = now.add(Duration(days: d));
      final at = DateTime(date.year, date.month, date.day).add(Duration(minutes: minutes));
      if (at.isBefore(now)) continue;
      await _schedule(
        LocalNotice(
          id: NoticeIds.qada + d,
          at: at,
          title: l.noticeQadaTitle,
          body: l.noticeQadaBody(owed),
          channel: 'daily',
          payload: '/qada',
        ),
      );
    }
  }

  static int nameIndexFor(DateTime date, int length) => date.difference(DateTime(2026)).inDays % length;

  Future<void> planHabit(AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.habit, NoticeIds.habit + 6);
    final run = await store.activeHabit();
    if (run == null) return;
    final minutes = run.reminderMinutes ?? _habitDefaultMinutes;
    final now = store.now;
    final progress = await store.habitProgress(run.id);
    for (var d = 0; d < _shortDays; d++) {
      final date = now.add(Duration(days: d));
      final at = DateTime(date.year, date.month, date.day).add(Duration(minutes: minutes));
      if (at.isBefore(now) || progress.isDone(date) || progress.isExcused(date)) continue;
      await _schedule(
        LocalNotice(
          id: NoticeIds.habit + d,
          at: at,
          title: run.title,
          body: l.noticeHabitBody,
          channel: 'daily',
          payload: '/habit',
        ),
      );
    }
  }

  /// Sends a follow-up only while the level the user chose still allows it.
  Future<bool> allowFollowUp() async {
    final level = int.tryParse(await store.setting('followup_level') ?? '') ?? 3;
    return await store.notificationsToday() < level;
  }

  Future<void> planDuaFollowUp(String label, String text, AppLocalizations l) async {
    await notifications.cancelRange(NoticeIds.dua, NoticeIds.dua + 2);
    final now = store.now;
    for (var d = 1; d <= 3; d++) {
      final date = now.add(Duration(days: d));
      await _schedule(
        LocalNotice(
          id: NoticeIds.dua + d - 1,
          at: DateTime(date.year, date.month, date.day, 10),
          title: l.noticeDuaTitle(label),
          body: text,
          channel: 'daily',
          payload: '/duas',
        ),
      );
    }
    await store.logEvent('dua_followup', ref: dateKey(now));
  }
}
