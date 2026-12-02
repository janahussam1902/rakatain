import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/content/content.dart';
import 'package:rakatain/core/content/reciters.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';

String reciterName(BuildContext context, String id) => switch (id) {
  'minshawi' => context.l.recMinshawi,
  'husary' => context.l.recHusary,
  'abdulbasit' => context.l.recAbdulbasit,
  'alafasy' => context.l.recAlafasy,
  'sudais' => context.l.recSudais,
  'shuraim' => context.l.recShuraim,
  'hudhaify' => context.l.recHudhaify,
  'ajamy' => context.l.recAjamy,
  'ayyub' => context.l.recAyyub,
  _ => context.l.recJibreel,
};

final reciterProvider = storeQuery((s, _) async => reciterById(await s.setting('reciter')));

class QuranAudio {
  QuranAudio(this._ref);
  final Ref _ref;

  /// Queues verses in order. Failures surface through [AudioStatus.error].
  Future<void> playRange(BuildContext context, int surah, int from, int to, {int repeatEach = 1}) async {
    final content = _ref.read(contentProvider);
    final store = _ref.read(storeProvider);
    final reciter = reciterById(await store.setting('reciter'));
    final quran = content.quran;
    if (!context.mounted) return;
    final name = reciterName(context, reciter.id);
    final items = [
      for (var a = from; a <= to; a++)
        AudioQueueItem(
          url: reciter.urlFor(quran.absolute(surah, a)),
          title: '${quran.surah(surah).name} $a',
          subtitle: name,
          tag: '$surah:$a',
        ),
    ];
    final audio = _ref.read(audioServiceProvider);
    await audio.setQueue(items, repeatEach: repeatEach);
    await audio.play();
    await store.setSetting('last_audio', '$surah:$from:$to');
    await store.logEvent('ayah_listen', ref: '$surah:$from');
  }

  Future<void> playAyah(BuildContext context, int s, int a, {int repeat = 1}) =>
      playRange(context, s, a, a, repeatEach: repeat);
}

final quranAudioProvider = Provider((ref) => QuranAudio(ref));

/// Lazily loaded per surah; the file ships with the app so it works offline.
final tafsirProvider = FutureProvider.family<Map<int, String>, int>((ref, surah) async {
  return AppContent.loadTafsir(ref.read(assetBundleProvider), surah);
});

final assetBundleProvider = Provider<AssetBundle>((ref) => throw UnimplementedError());

Future<void> reportProblem(BuildContext context, WidgetRef ref, String refText) async {
  final note = context.l.reportReceived;
  await ref.read(accountServiceProvider).callFunction('submit-content', {'kind': 'report', 'body': refText});
  await ref.read(storeProvider).logEvent('report', ref: refText);
  if (context.mounted) showNote(context, note);
}
