import 'package:rakatain/core/domain/arabic.dart';

enum WordState { pending, correct, missed }

/// Compares what speech recognition heard with the mushaf words, in order, with
/// a small look-ahead so one misheard word does not derail the rest. This checks
/// memorization only; it never claims to assess pronunciation or tajweed.
List<WordState> alignRecitation(List<String> ayahWords, String heard) {
  final target = ayahWords.map(skeleton).toList();
  final spoken = skeleton(heard).split(' ').where((w) => w.isNotEmpty).toList();
  final result = List.filled(target.length, WordState.pending);
  var cursor = 0;
  for (final word in spoken) {
    for (var look = 0; look < 3 && cursor + look < target.length; look++) {
      if (_close(word, target[cursor + look])) {
        for (var skipped = 0; skipped < look; skipped++) {
          result[cursor + skipped] = WordState.missed;
        }
        result[cursor + look] = WordState.correct;
        cursor += look + 1;
        break;
      }
    }
  }
  return result;
}

bool _close(String a, String b) {
  if (a == b) return true;
  if ((a.length - b.length).abs() > 1 || a.isEmpty || b.isEmpty) return false;
  var i = 0, j = 0, edits = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (++edits > 1) return false;
    if (a.length > b.length) {
      i++;
    } else if (b.length > a.length) {
      j++;
    } else {
      i++;
      j++;
    }
  }
  return b.length >= 4;
}
