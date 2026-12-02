import 'package:rakatain/core/domain/arabic.dart';

typedef Json = Map<String, dynamic>;

class SurahInfo {
  SurahInfo(this.number, this.name, this.revelation, this.ayahs);
  final int number;
  final String name;
  final String revelation;
  final List<String> ayahs;
  int get count => ayahs.length;
}

class AyahPosition {
  const AyahPosition(this.surah, this.ayah);
  final int surah;
  final int ayah;
  String get id => '$surah:$ayah';
}

class QuranSearchHit {
  const QuranSearchHit(this.position, this.text);
  final AyahPosition position;
  final String text;
}

/// The mushaf, indexed by surah, page and juz. All verse text shown anywhere in
/// the app is read from here.
class QuranData {
  QuranData._(this._surahs, this._pageStarts, this._juzStarts, this._offsets, this._folded);

  factory QuranData.fromJson(Json json) {
    final surahs = [
      for (final s in json['surahs'] as List)
        SurahInfo(
          s['n'] as int,
          s['name'] as String,
          s['type'] as String,
          (s['ayahs'] as List).cast<String>(),
        ),
    ];
    final offsets = <int>[];
    final folded = <String>[];
    var running = 0;
    for (final s in surahs) {
      offsets.add(running);
      running += s.count;
      folded.addAll(s.ayahs.map(skeleton));
    }
    return QuranData._(
      surahs,
      (json['pageStarts'] as List).cast<int>(),
      (json['juzStarts'] as List).cast<int>(),
      offsets,
      folded,
    );
  }

  final List<SurahInfo> _surahs;
  final List<int> _pageStarts;
  final List<int> _juzStarts;
  final List<int> _offsets;
  final List<String> _folded;

  static const pageCount = 604;
  static const totalAyahs = 6236;

  List<SurahInfo> get surahs => _surahs;
  SurahInfo surah(int n) => _surahs[n - 1];
  String ayah(int s, int a) => _surahs[s - 1].ayahs[a - 1];
  bool isValid(int s, int a) => s >= 1 && s <= 114 && a >= 1 && a <= _surahs[s - 1].count;

  /// 1-based position across the whole mushaf; also the audio file index.
  int absolute(int s, int a) => _offsets[s - 1] + a;

  AyahPosition fromAbsolute(int index) {
    var low = 0, high = _offsets.length - 1;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_offsets[mid] < index) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return AyahPosition(low + 1, index - _offsets[low]);
  }

  int pageOf(int s, int a) => _locate(_pageStarts, absolute(s, a));
  int juzOf(int s, int a) => _locate(_juzStarts, absolute(s, a));
  AyahPosition juzStart(int juz) => fromAbsolute(_juzStarts[juz - 1]);
  AyahPosition pageStart(int page) => fromAbsolute(_pageStarts[page - 1]);

  List<AyahPosition> ayahsOnPage(int page) {
    final start = _pageStarts[page - 1];
    final end = page == pageCount ? totalAyahs + 1 : _pageStarts[page];
    return [for (var i = start; i < end; i++) fromAbsolute(i)];
  }

  int _locate(List<int> starts, int index) {
    var low = 0, high = starts.length - 1;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (starts[mid] <= index) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low + 1;
  }

  /// Slice of an ayah's words with ellipses where it was cut.
  String slice(int s, int a, int from, int? until, {bool mark = false}) {
    final words = ayah(s, a).split(' ');
    final end = until ?? words.length;
    final buffer = StringBuffer();
    if (from > 0) buffer.write('… ');
    buffer.write(words.sublist(from, end).join(' '));
    if (end < words.length) buffer.write(' …');
    if (mark) buffer.write(' ﴿${toArabicDigits(a)}﴾');
    return buffer.toString();
  }

  String range(int s, int from, int to) =>
      [for (var a = from; a <= to; a++) '${ayah(s, a)} ﴿${toArabicDigits(a)}﴾'].join(' ');

  List<QuranSearchHit> search(String query, {int limit = 60}) {
    final q = skeleton(query);
    if (q.length < 2) return const [];
    final hits = <QuranSearchHit>[];
    for (var i = 0; i < _folded.length && hits.length < limit; i++) {
      if (_folded[i].contains(q)) {
        final p = fromAbsolute(i + 1);
        hits.add(QuranSearchHit(p, ayah(p.surah, p.ayah)));
      }
    }
    return hits;
  }
}
