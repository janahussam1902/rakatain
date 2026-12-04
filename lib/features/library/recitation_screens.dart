import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/domain/arabic.dart';
import 'package:rakatain/core/platform/recitation_library.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/library/library_common.dart';

final _recitersProvider = FutureProvider.family<List<LibraryReciter>, bool>((ref, refresh) async {
  final library = await ref.watch(recitationLibraryProvider.future);
  return library.reciters(refresh: refresh);
});

/// Full-surah recitations by many reciters, streamed or kept for offline use.
class RecitationsScreen extends ConsumerStatefulWidget {
  const RecitationsScreen({super.key});

  @override
  ConsumerState<RecitationsScreen> createState() => _RecitationsScreenState();
}

class _RecitationsScreenState extends ConsumerState<RecitationsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reciters = ref.watch(_recitersProvider(false));
    final q = normalizeArabic(_query);
    return AppScreen(
      title: context.l.recitationsTitle,
      children: [
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: context.l.searchReciter,
            prefixIcon: Icon(Ic.search, size: 13.u),
          ),
        ),
        ...switch (reciters) {
          AsyncData(:final value) => [
            for (final r in value.where((r) => q.isEmpty || normalizeArabic(r.name).contains(q)).take(150))
              AppCard(
                onTap: () => context.push('/recitations/${r.id}'),
                child: Row(
                  children: [
                    Icon(Ic.headphones, size: 13.u, color: AppColors.amber),
                    SizedBox(width: 6.u),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Heading(r.name, size: 10.5),
                          Muted(r.moshafs.map((m) => m.name).join(' · '), size: 8.8),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          AsyncError() => [
            EmptyNote(context.l.recitationsOffline, icon: Ic.triangleAlert),
            AppButton(context.l.retry, tone: ButtonTone.soft, onTap: () => ref.invalidate(_recitersProvider(false))),
          ],
          _ => [
            SizedBox(
              height: 60.u,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ],
        },
        Muted(context.l.recitationsSource, size: 8.8, center: true),
      ],
    );
  }
}

class ReciterScreen extends ConsumerStatefulWidget {
  const ReciterScreen({required this.id, super.key});

  final int id;

  @override
  ConsumerState<ReciterScreen> createState() => _ReciterScreenState();
}

class _ReciterScreenState extends ConsumerState<ReciterScreen> {
  int _moshaf = 0;
  int? _loadedFor;
  Set<int> _saved = {};
  final Map<int, double> _progress = {};

  Future<void> _loadSaved(RecitationLibrary library, Moshaf moshaf) async {
    final saved = await library.downloaded(moshaf);
    if (mounted) setState(() => _saved = saved);
  }

  Future<void> _play(RecitationLibrary library, LibraryReciter reciter, Moshaf moshaf, int surah) async {
    final quran = ref.read(contentProvider).quran;
    final order = moshaf.surahs.where((s) => s >= surah).toList()..sort();
    final items = [
      for (final s in order)
        AudioQueueItem(
          url: await library.sourceFor(moshaf, s),
          title: quran.surah(s).name,
          subtitle: reciter.name,
          tag: '$s:1',
        ),
    ];
    final audio = ref.read(audioServiceProvider);
    await audio.setQueue(items);
    await audio.play();
    await ref.read(storeProvider).logEvent('surah_listen', ref: '$surah');
    if (mounted) context.push('/player');
  }

  Future<void> _download(RecitationLibrary library, Moshaf moshaf, int surah) async {
    setState(() => _progress[surah] = 0);
    final failed = context.l.downloadFailed;
    final run = library.download(moshaf, surah);
    library.progress(moshaf, surah)?.listen((p) {
      if (mounted) setState(() => _progress[surah] = p);
    });
    try {
      await run;
      if (mounted) setState(() => _saved = {..._saved, surah});
    } on Object {
      if (mounted) showNote(context, failed);
    } finally {
      if (mounted) setState(() => _progress.remove(surah));
    }
  }

  Future<void> _remove(RecitationLibrary library, Moshaf moshaf, int surah) async {
    await library.remove(moshaf, surah);
    if (mounted) setState(() => _saved = {..._saved}..remove(surah));
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    final library = ref.watch(recitationLibraryProvider).value;
    final reciters = ref.watch(_recitersProvider(false)).value;
    final reciter = reciters?.where((r) => r.id == widget.id).firstOrNull;
    if (library == null || reciter == null) {
      return AppScreen(
        title: context.l.recitationsTitle,
        children: [
          SizedBox(
            height: 60.u,
            child: const Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    final moshaf = reciter.moshafs[_moshaf.clamp(0, reciter.moshafs.length - 1)];
    if (_loadedFor != moshaf.id) {
      _loadedFor = moshaf.id;
      _loadSaved(library, moshaf);
    }
    final surahs = moshaf.surahs.toList()..sort();
    return AppScreen(
      title: reciter.name,
      children: [
        if (reciter.moshafs.length > 1)
          Wrap(
            spacing: 4.u,
            runSpacing: 4.u,
            children: [
              for (final (i, m) in reciter.moshafs.indexed)
                Pill(
                  m.name,
                  selected: i == _moshaf,
                  onTap: () {
                    setState(() {
                      _moshaf = i;
                      _saved = {};
                    });
                  },
                ),
            ],
          ),
        Muted(context.l.moshafCount(toArabicDigits(surahs.length)), size: 9.4),
        for (final s in surahs)
          AppCard(
            padding: EdgeInsets.symmetric(horizontal: 9.u, vertical: 6.u),
            child: Row(
              children: [
                SizedBox(width: 18.u, child: Muted(toArabicDigits(s), size: 9)),
                Expanded(child: Heading(quran.surah(s).name, size: 10.5)),
                if (_progress[s] case final p?)
                  SizedBox(
                    width: 16.u,
                    height: 16.u,
                    child: CircularProgressIndicator(value: p == 0 ? null : p, strokeWidth: 2),
                  )
                else if (!RecitationLibrary.canDownload)
                  const SizedBox.shrink()
                else if (_saved.contains(s))
                  IconButton(
                    tooltip: context.l.removeDownload,
                    icon: Icon(Ic.circleCheck, size: 14.u, color: AppColors.pine),
                    onPressed: () => _remove(library, moshaf, s),
                  )
                else
                  IconButton(
                    tooltip: context.l.downloadSurah,
                    icon: Icon(Ic.chevronDown, size: 14.u, color: AppColors.muted),
                    onPressed: () => _download(library, moshaf, s),
                  ),
                IconButton(
                  tooltip: context.l.play,
                  icon: Icon(Ic.play, size: 14.u, color: AppColors.amber),
                  onPressed: () => _play(library, reciter, moshaf, s),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
