import 'package:rakatain/core/domain/arabic.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';

/// One gentle reminder in the day's companion plan.
class CompanionNotice {
  const CompanionNotice({required this.at, required this.slot, required this.title, required this.body, required this.route});

  final DateTime at;
  final String slot;
  final String title;
  final String body;
  final String route;
}

/// A sound hadith as it is shown in a reminder.
class CompanionHadith {
  const CompanionHadith(this.text, this.source);
  final String text;
  final String source;
}

/// Lays out the reminders of one day around its prayer times, roughly three
/// hours apart, with extra moments on Fridays and in the last third of the
/// night. Every wording is picked by the day, and each slot walks lists of
/// different lengths, so the same sentence comes back only after weeks and the
/// same pairing of title, wording and content after months.
class CompanionPlanner {
  CompanionPlanner({
    required Map<String, dynamic> content,
    required this.hadith,
    required this.hadithOfDay,
    required this.surahName,
    required this.surahWords,
    this.ayahText,
  }) : _slots = content['slots'] as Map<String, dynamic>,
       _dhikr = (content['dhikr'] as List).cast<Map<String, dynamic>>(),
       _surahs = (content['surahs'] as List).cast<int>();

  final Map<String, dynamic> _slots;
  final List<Map<String, dynamic>> _dhikr;
  final List<int> _surahs;

  /// Looks up a hadith by id; null when it is missing or not sound.
  final CompanionHadith? Function(String id) hadith;

  /// The sound hadith for the evening slot on a given day number.
  final CompanionHadith Function(int day) hadithOfDay;

  final String Function(int surah) surahName;
  final int Function(int surah) surahWords;

  /// The exact text of a verse, for the comeback nudges that quote one.
  final String Function(int surah, int ayah)? ayahText;

  static const baqara = 2;
  static const kahf = 18;
  static const mulk = 67;

  /// Reading pace used for the minutes shown with a surah suggestion.
  static const wordsPerMinute = 70;

  static int dayNumber(DateTime date) => DateTime(date.year, date.month, date.day).difference(DateTime(2026)).inDays;

  static int minutesFor(int words) => (words / wordsPerMinute).ceil().clamp(2, 60);

  /// The reminders for [times.date]. [duas] are the reader's own open duas;
  /// one of them is quoted at moments when a dua is most hoped to be answered.
  List<CompanionNotice> day(PrayerDay times, {required DateTime nightThird, List<String> duas = const [], bool night = true}) {
    final date = times.date;
    final n = dayNumber(date);
    final friday = date.weekday == DateTime.friday;
    final dua = duas.isEmpty ? null : duas[n % duas.length];
    final out = <CompanionNotice>[];

    void add(String slot, DateTime at, String body, String route, {int salt = 0}) {
      final titles = (_slots[slot]['titles'] as List).cast<String>();
      out.add(CompanionNotice(at: at, slot: slot, title: _pick(titles, n + salt), body: body, route: route));
    }

    String body(String slot, {int salt = 0}) => _pick((_slots[slot]['bodies'] as List).cast<String>(), n + salt);

    add('morning', times.sunrise.add(const Duration(minutes: 25)), body('morning'), '/adhkar/morning');

    final mid = times.sunrise.add(const Duration(hours: 3, minutes: 15));
    if (friday) {
      final salawat = hadith(_slots['salawat']['hadith'] as String);
      add('salawat', mid, _withSource(body('salawat'), salawat), '/tasbih');
    } else {
      final dhikr = _dhikr[n % _dhikr.length];
      final line = body('dhikr', salt: n ~/ _dhikr.length).replaceAll('{dhikr}', dhikr['text'] as String);
      final virtue = (_slots['dhikr']['virtue'] as String)
          .replaceAll('{virtue}', dhikr['virtue'] as String)
          .replaceAll('{src}', dhikr['src'] as String);
      add('dhikr', mid, '$line\n$virtue', '/tasbih');
    }

    final noon = times.dhuhr.add(const Duration(minutes: 45));
    if (friday) {
      final virtue = hadith('kahfFriday');
      final line = (_slots['surah']['kahf'] as String)
          .replaceAll('{virtue}', virtue?.text ?? '')
          .replaceAll('{src}', virtue?.source ?? '');
      add('surah', noon, line, '/mushaf?surah=$kahf&visit=1');
    } else {
      final surah = _surahs[n % _surahs.length];
      final line = body('surah', salt: n ~/ _surahs.length)
          .replaceAll('{surah}', surahName(surah))
          .replaceAll('{minutes}', toArabicDigits(minutesFor(surahWords(surah))));
      add('surah', noon, line, '/mushaf?surah=$surah&visit=1');
    }

    add('evening', times.asr.add(const Duration(minutes: 25)), body('evening'), '/adhkar/evening');

    if (friday) {
      final hourStart = _later(times.maghrib.subtract(const Duration(hours: 1)), times.asr.add(const Duration(minutes: 40)));
      add('jumuaHour', hourStart, _withDua(body('jumuaHour'), 'jumuaHour', dua), '/my-duas');
      add(
        'jumuaLast',
        times.maghrib.subtract(const Duration(minutes: 12)),
        _withDua(body('jumuaLast'), 'jumuaLast', dua),
        '/my-duas',
      );
    }

    final evening = hadithOfDay(n);
    add('hadith', times.maghrib.add(const Duration(minutes: 40)), _withSource(evening.text, evening), '/home');

    final sleepAt = _earlier(times.isha.add(const Duration(minutes: 100)), DateTime(date.year, date.month, date.day, 23));
    final mulkAt = _later(times.isha.add(const Duration(minutes: 30)), sleepAt.subtract(const Duration(minutes: 40)));
    final mulkVirtue = hadith(_pick((_slots['mulk']['hadith'] as List).cast<String>(), n));
    add('mulk', mulkAt, _withSource(_quoted(body('mulk'), mulkVirtue), mulkVirtue), '/mushaf?surah=$mulk&visit=1');
    add('sleep', sleepAt, body('sleep'), '/adhkar/sleep');

    // The night before Friday: standing in prayer and al-Baqarah, with its last
    // two verses offered to anyone for whom the whole surah is too much.
    if (night && date.weekday == DateTime.thursday) {
      final ease = hadith(_slots['qiyam']['hadith'] as String);
      add('qiyam', nightThird, _withDua(_withSource(_quoted(body('qiyam'), ease), ease), 'qiyam', dua), '/mushaf?surah=$baqara&visit=1');
    } else if (night) {
      add('night', nightThird, _withDua(body('night'), 'night', dua), '/my-duas');
    }

    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  /// The body of the adhan notice: a reminder that dua between the adhan and
  /// the iqama is answered, carrying the reader's own dua when there is one.
  String adhanBody(DateTime date, int prayer, List<String> duas) {
    final n = dayNumber(date) * 5 + prayer;
    final adhan = _slots['adhan'] as Map<String, dynamic>;
    if (duas.isEmpty) return _pick((adhan['plain'] as List).cast<String>(), n);
    final dua = duas[n % duas.length];
    return _pick((adhan['withDua'] as List).cast<String>(), n).replaceAll('{dua}', dua);
  }

  /// The body of the notice a quarter of an hour before the adhan.
  String preAdhanBody(DateTime date, int prayer) =>
      _pick((_slots['preAdhan']['bodies'] as List).cast<String>(), dayNumber(date) * 5 + prayer);

  /// Title and body of the nudge sent after the app has been left for a while.
  /// Nudges alternate between a verse and a sound hadith, and [n] walks both
  /// lists, so the same line comes back only after hundreds of nudges.
  (String, String) comeback(int n) {
    final slot = _slots['comeback'] as Map<String, dynamic>;
    final title = _pick((slot['titles'] as List).cast<String>(), n);
    final verse = ayahText;
    if (verse != null && n.isEven) {
      final refs = (slot['verses'] as List).cast<List<dynamic>>();
      final ref = refs[(n ~/ 2) % refs.length];
      final (surah, ayah) = (ref[0] as int, ref[1] as int);
      final lead = _pick((slot['verseLeads'] as List).cast<String>(), n ~/ 2);
      return (title, '$lead\n﴿${verse(surah, ayah)}﴾ (${surahName(surah)} ${toArabicDigits(ayah)})');
    }
    final list = (slot['sayings'] as List).cast<Map<String, dynamic>>();
    final h = list[(verse == null ? n : n ~/ 2) % list.length];
    return (title, '${slot['hadithLead']} «${h['text']}» (${h['src']})');
  }

  String _withDua(String line, String slot, String? dua) {
    if (dua == null) return line;
    return '$line\n${(_slots[slot]['withDua'] as String).replaceAll('{dua}', dua)}';
  }

  static String _quoted(String line, CompanionHadith? h) => h == null ? line : '$line\n«${h.text}»';

  static String _withSource(String line, CompanionHadith? source) =>
      source == null ? line : '$line\n(${source.source})';

  static String _pick(List<String> list, int n) => list[n % list.length];

  static DateTime _later(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

  static DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
}
