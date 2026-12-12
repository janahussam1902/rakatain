import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rakatain/core/content/quran_data.dart';

import '../support/repo.dart';

/// Religious content is the product. These checks keep every verse tied to the
/// mushaf text, every hadith tied to a source, and every link pointing at a
/// screen that exists.
void main() {
  final quran = QuranData.fromJson(readJson('assets/content/quran.json')! as Json);
  final hadith = (readJson('assets/content/hadith.json')! as Map).cast<String, Map<String, dynamic>>();

  bool weak(String id) => (hadith[id]!['grade'] as String? ?? '').contains('ضعيف');

  group('mushaf', () {
    test('the verse text matches its recorded fingerprint', () {
      // docs/quran.sha256 is the SHA-256 of every verse, in order, joined with
      // nothing between them, exactly as stored in the bundled file.
      final raw = readJson('assets/content/quran.json')! as Map<String, dynamic>;
      final text = StringBuffer();
      for (final s in raw['surahs'] as List) {
        for (final a in (s as Map)['ayahs'] as List) {
          text.write(a);
        }
      }
      final recorded = readText('docs/quran.sha256').trim().split(RegExp(r'\s+')).first;
      expect(sha256.convert(utf8.encode(text.toString())).toString(), recorded);
    });

    test('114 surahs and 6236 verses', () {
      var total = 0;
      for (var s = 1; s <= 114; s++) {
        total += quran.surah(s).count;
      }
      expect(total, 6236);
    });

    test('pages run from 1 to 604 in reading order', () {
      expect(quran.pageOf(1, 1), 1);
      expect(quran.pageOf(114, 6), 604);
      var last = 1;
      for (var s = 1; s <= 114; s++) {
        for (var a = 1; a <= quran.surah(s).count; a++) {
          final p = quran.pageOf(s, a);
          expect(p >= last, isTrue, reason: '$s:$a');
          last = p;
        }
      }
    });

    test('no character the mushaf font cannot draw is left in the text', () {
      for (var s = 1; s <= 114; s++) {
        for (var a = 1; a <= quran.surah(s).count; a++) {
          expect(quran.ayah(s, a).contains('ٞ'), isFalse, reason: '$s:$a');
        }
      }
    });

    test('slices are exact word ranges with nothing added', () {
      final words = quran.ayah(2, 255).split(' ');
      expect(quran.slice(2, 255, 2, 5), words.sublist(2, 5).join(' '));
      expect(quran.slice(2, 255, 0, null), quran.ayah(2, 255));
    });
  });

  group('hadith', () {
    test('every hadith names at least one source', () {
      for (final MapEntry(:key, :value) in hadith.entries) {
        expect((value['src'] as List?)?.isNotEmpty ?? false, isTrue, reason: key);
        expect((value['text'] as String).trim(), isNotEmpty, reason: key);
      }
    });
  });

  group('verse references', () {
    void checkVerse(List<dynamic> q, String where) {
      final s = q[0] as int, a = q[1] as int;
      expect(s, inInclusiveRange(1, 114), reason: where);
      expect(a, inInclusiveRange(1, quran.surah(s).count), reason: where);
      if (q.length > 2) {
        final words = quran.ayah(s, a).split(' ').length;
        final from = q[2] as int;
        final until = q.length > 3 ? q[3] as int? : null;
        expect(from, inInclusiveRange(0, words - 1), reason: where);
        if (until != null) expect(until, inInclusiveRange(from + 1, words), reason: where);
      }
    }

    test('the loading lines point at real verses and authentic hadith only', () {
      final lines = (readJson('assets/content/daily.json')! as List).cast<Map<String, dynamic>>();
      expect(lines.length, greaterThanOrEqualTo(365));
      for (final line in lines) {
        if (line['q'] != null) {
          checkVerse(line['q'] as List, 'daily $line');
        } else {
          final id = line['h'] as String;
          expect(hadith.containsKey(id), isTrue, reason: id);
          expect(weak(id), isFalse, reason: id);
        }
      }
    });

    test('the web start screen quotes the mushaf word for word', () {
      final page = File('web/index.html').readAsStringSync();
      final words = quran.ayah(13, 28).split(' ');
      expect(page, contains(words.sublist(words.length - 5).join(' ')));
    });

    test('the start screen rotates through 365 whole verses, each exactly as in the mushaf', () {
      final page = File('web/index.html').readAsStringSync();
      final list = RegExp(r'var verses = (\[.*?\]);\n', dotAll: true).firstMatch(page)!.group(1)!;
      final verses = (jsonDecode(list) as List).cast<List<dynamic>>();
      expect(verses.length, 365);
      expect(verses.map((v) => v[0]).toSet().length, 365);
      String digits(String s) => s.split('').map((c) {
        final i = '٠١٢٣٤٥٦٧٨٩'.indexOf(c);
        return i < 0 ? c : '$i';
      }).join();
      for (final v in verses) {
        final ref = (v[1] as String).split(' ');
        final number = int.parse(digits(ref.last));
        final name = ref.sublist(0, ref.length - 1).join(' ');
        final surah = quran.surahs.indexWhere((s) => s.name == name) + 1;
        expect(surah, greaterThan(0), reason: v[1] as String);
        expect(v[0], quran.ayah(surah, number), reason: v[1] as String);
      }
    });

    test('every dua points at a real verse or an authentic hadith', () {
      for (final situation in (readJson('assets/content/duas.json')! as List).cast<Map<String, dynamic>>()) {
        for (final item in (situation['items'] as List).cast<Map<String, dynamic>>()) {
          final q = item['quran'] as Map<String, dynamic>?;
          if (q != null) {
            checkVerse([
              q['s'],
              q['a'],
              if (q['from'] != null || q['until'] != null) ...[q['from'] ?? 0, q['until']],
            ], '${situation['key']}');
            expect(q['b'] as int? ?? q['a'] as int, greaterThanOrEqualTo(q['a'] as int));
          } else {
            final id = item['hadith'] as String;
            expect(hadith.containsKey(id), isTrue, reason: id);
            expect(weak(id), isFalse, reason: id);
          }
        }
      }
    });

    test('every habit cites a hadith that exists', () {
      for (final h in (readJson('assets/content/habits.json')! as List).cast<Map<String, dynamic>>()) {
        final id = h['hadith'] as String?;
        if (id != null) expect(hadith.containsKey(id), isTrue, reason: '${h['key']} -> $id');
      }
    });
  });

  group('navigation targets in content', () {
    final patterns = RegExp(r"AppRoute\(\s*'([^']+)'")
        .allMatches(readText('lib/app/routes.dart'))
        .map((m) => RegExp('^${m.group(1)!.replaceAll(RegExp(r':\w+'), r'[^/]+')}\$'))
        .toList();

    bool exists(String route) => patterns.any((p) => p.hasMatch(route.split('?').first));

    test('the app map Rafiq uses only opens real screens', () {
      for (final e in (readJson('assets/content/guide.json')! as List).cast<Map<String, dynamic>>()) {
        expect(exists(e['route'] as String), isTrue, reason: e['route'] as String);
      }
    });

    test('habit shortcuts only open real screens', () {
      for (final h in (readJson('assets/content/habits.json')! as List).cast<Map<String, dynamic>>()) {
        final route = h['route'] as String?;
        if (route != null) expect(exists(route), isTrue, reason: route);
      }
    });
  });
}
