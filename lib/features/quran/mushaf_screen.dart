import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/content/content.dart';
import 'package:rakatain/core/data/app_store.dart';
import 'package:rakatain/core/domain/arabic.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/quran/quran_common.dart';

/// Screen 15. Pages follow the Madinah pagination and flip right to left.
class MushafScreen extends ConsumerStatefulWidget {
  const MushafScreen({this.page, this.surah, this.ayah, this.visit = false, this.khatma = false, super.key});

  final int? page;
  final int? surah;
  final int? ayah;

  /// Opened to look at one passage (Mulk at night, a search hit, a bookmark):
  /// the reader's own place in the mushaf is left where it was.
  final bool visit;

  /// Opened from the khatma plan: pages turned here advance the khatma.
  final bool khatma;

  @override
  ConsumerState<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends ConsumerState<MushafScreen> {
  PageController? _controller;
  int _page = 1;
  int? _sessionStart;
  int _furthest = 1;

  /// Memorization check: verse text is covered until tapped, marks stay.
  bool _veiled = false;
  DateTime _pageSince = DateTime.now();
  late final AppStore _store = ref.read(storeProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final quran = ref.read(contentProvider).quran;
    final saved = ref.read(readPositionProvider).value;
    _page =
        widget.page ??
        (widget.surah != null
            ? quran.pageOf(widget.surah!, widget.ayah ?? 1)
            : (saved?['page'] as int? ?? 1));
    _page = _page.clamp(1, QuranData.pageCount);
    _sessionStart = _page;
    _furthest = _page;
    _controller = PageController(initialPage: _page - 1);
    _save(_page);
  }

  void _save(int page) {
    if (widget.visit) return;
    final start = ref.read(contentProvider).quran.pageStart(page);
    _store.saveReadPosition(start.surah, start.ayah, page);
  }

  void _onPage(int index) {
    setState(() {
      _page = index + 1;
      _pageSince = DateTime.now();
      if (_page > _furthest) _furthest = _page;
    });
    _save(_page);
  }

  @override
  void dispose() {
    final read = (_page - (_sessionStart ?? _page)).abs();
    if (read > 0) unawaited(_store.logPagesRead(read));
    if (widget.khatma) {
      // A page counts once it is turned past, or after a real stay on the last one.
      final stayed = _page == _furthest && DateTime.now().difference(_pageSince).inSeconds >= 20;
      unawaited(_store.markKhatmaUpTo(stayed ? _furthest : _furthest - 1));
    }
    _controller?.dispose();
    super.dispose();
  }

  void _toggleVeil() {
    setState(() => _veiled = !_veiled);
    if (_veiled) showNote(context, context.l.veilHint);
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    final first = quran.pageStart(_page);
    // Turn the page with the recitation so the highlighted verse stays in view.
    ref.listen(playingAyahProvider, (_, next) {
      final now = next.value;
      if (now == null || _controller == null) return;
      final page = quran.pageOf(now.surah, now.ayah);
      if (page != _page) _controller!.animateToPage(page - 1, duration: Motion.medium, curve: Curves.easeOut);
    });
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 11.u, vertical: 3.u),
                  child: TopBar(
                    title: context.l.surahNamed(quran.surah(first.surah).name),
                    trailing: BarIcon(
                      Ic.headphones,
                      label: context.l.playerTitle,
                      onTap: () async {
                        final ayahs = quran.ayahsOnPage(_page);
                        await ref
                            .read(quranAudioProvider)
                            .playRange(
                              context,
                              ayahs.first.surah,
                              ayahs.first.ayah,
                              quran.surah(ayahs.first.surah).count,
                            );
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: QuranData.pageCount,
                    onPageChanged: _onPage,
                    itemBuilder:
                        (context, index) => _MushafPage(
                          page: index + 1,
                          veiled: _veiled,
                          highlight:
                              index + 1 == _page && widget.ayah != null
                                  ? AyahPosition(widget.surah ?? 0, widget.ayah!)
                                  : null,
                        ),
                  ),
                ),
                const _ListeningBar(),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 11.u, vertical: 2.u),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24.u,
                        child: BarIcon(
                          _veiled ? Ic.eye : Ic.eyeOff,
                          label: _veiled ? context.l.veilOff : context.l.veilOn,
                          color: _veiled ? AppColors.amber : AppColors.muted,
                          onTap: _toggleVeil,
                        ),
                      ),
                      Expanded(
                        child: Muted(
                          context.l.pageJuz(
                            toArabicDigits(_page),
                            toArabicDigits(quran.juzOf(first.surah, first.ayah)),
                          ),
                          center: true,
                        ),
                      ),
                      SizedBox(width: 24.u),
                    ],
                  ),
                ),
              ],
            ),
            const PositionedDirectional(end: 0, bottom: 0, child: RafiqButton()),
          ],
        ),
      ),
    );
  }
}

class _MushafPage extends ConsumerStatefulWidget {
  const _MushafPage({required this.page, required this.veiled, this.highlight});

  final int page;
  final bool veiled;
  final AyahPosition? highlight;

  @override
  ConsumerState<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends ConsumerState<_MushafPage> {
  final List<TapGestureRecognizer> _recognizers = [];
  final Set<int> _revealed = {};

  @override
  void didUpdateWidget(_MushafPage old) {
    super.didUpdateWidget(old);
    if (old.veiled != widget.veiled) _revealed.clear();
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final ink = isNight(context) ? AppColors.nightInk : AppColors.ink;
    final marked = ref.watch(playingAyahProvider).value ?? widget.highlight;
    final markColor = isNight(context) ? AppColors.recitingNight : AppColors.reciting;
    final veil = isNight(context) ? AppColors.nightLine : AppColors.goldSoft;
    final groups = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      groups.add(
        Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: TextStyle(fontFamily: AppFonts.quran, fontSize: 14.u, height: 2.15, color: ink),
        ),
      );
      spans = [];
    }

    for (final p in quran.ayahsOnPage(widget.page)) {
      if (p.ayah == 1) {
        flush();
        groups.add(_SurahBanner(surah: p.surah));
      }
      final key = p.surah * 1000 + p.ayah;
      final covered = widget.veiled && !_revealed.contains(key);
      final tap =
          TapGestureRecognizer()
            ..onTap =
                covered
                    ? () => setState(() => _revealed.add(key))
                    : () => context.push('/ayah/${p.surah}/${p.ayah}');
      _recognizers.add(tap);
      final highlighted = marked?.surah == p.surah && marked?.ayah == p.ayah;
      spans.add(
        TextSpan(
          text: '${quran.ayah(p.surah, p.ayah)} ',
          recognizer: tap,
          style:
              covered
                  ? TextStyle(color: veil, backgroundColor: veil)
                  : highlighted
                  ? TextStyle(backgroundColor: markColor)
                  : null,
        ),
      );
      spans.add(
        TextSpan(
          text: '\u06DD${toArabicDigits(p.ayah)} ',
          style: const TextStyle(color: AppColors.amber),
          recognizer: tap,
        ),
      );
    }
    flush();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(11.u, 2.u, 11.u, 30.u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: groups),
    );
  }
}

class _SurahBanner extends ConsumerWidget {
  const _SurahBanner({required this.surah});
  final int surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(contentProvider).quran.surah(surah);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: EdgeInsets.only(top: 6.u, bottom: 3.u),
          padding: EdgeInsets.symmetric(vertical: 4.u),
          decoration: BoxDecoration(color: AppColors.sage, borderRadius: BorderRadius.circular(9.u)),
          child: Heading(context.l.surahNamed(info.name), size: 12, center: true),
        ),
        if (surah != 1 && surah != 9) QuranText(ref.watch(contentProvider).quran.ayah(1, 1), size: 13),
      ],
    );
  }
}

/// Screen 16.
class AyahMenuScreen extends ConsumerWidget {
  const AyahMenuScreen({required this.surah, required this.ayah, super.key});

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(bookmarksProvider).value?.any((b) => b['id'] == '$surah:$ayah') ?? false;
    final quran = ref.watch(contentProvider).quran;
    final actions = [
      (Ic.lightbulb, context.l.actExplain, () => context.push('/ayah/$surah/$ayah/explain')),
      (Ic.bookText, context.l.actTafsir, () => context.push('/ayah/$surah/$ayah/explain?tab=1')),
      (Ic.repeat, context.l.actRepeat, () => context.push('/ayah/$surah/$ayah/repeat')),
      (Ic.layoutGrid, context.l.actSimilar, () => context.push('/similar?surah=$surah&ayah=$ayah')),
      (Ic.brain, context.l.actMemorize, () => context.push('/hifz/ayah?surah=$surah&ayah=$ayah')),
      (
        Ic.volume2,
        context.l.actListen,
        () async {
          await ref.read(quranAudioProvider).playAyah(context, surah, ayah);
          if (context.mounted) context.push('/player');
        },
      ),
      (
        saved ? Ic.bookmarkCheck : Ic.bookmark,
        context.l.actSave,
        () => ref.read(storeProvider).toggleBookmark(surah, ayah),
      ),
      (Ic.stickyNote, context.l.actNote, () => _note(context, ref)),
      (
        Ic.share2,
        context.l.actShare,
        () => ref
            .read(externalServiceProvider)
            .share('${quran.ayah(surah, ayah)}\n${context.ayahLabel(surah, ayah)}'),
      ),
    ];
    return AppScreen(
      title: context.l.surahNamed(quran.surah(surah).name),
      rafiq: false,
      children: [
        AyahCard(surah: surah, ayah: ayah, size: 14, mark: true),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6.u,
          crossAxisSpacing: 6.u,
          childAspectRatio: 0.82,
          children: [
            for (final (icon, label, onTap) in actions)
              AppCard(
                onTap: onTap,
                padding: EdgeInsets.all(3.u),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 15.u, color: AppColors.pine),
                    SizedBox(height: 3.u),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(fontSize: 8.4.u, height: 1.2),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _note(BuildContext context, WidgetRef ref) async {
    final store = ref.read(storeProvider);
    final controller = TextEditingController(text: await store.note(surah, ayah));
    if (!context.mounted) return;
    final saved = await showAppSheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(context.l.actNote),
          SizedBox(height: 6.u),
          TextField(
            controller: controller,
            maxLines: 4,
            decoration: InputDecoration(hintText: context.l.noteHint),
          ),
          SizedBox(height: 6.u),
          AppButton(context.l.save, onTap: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (saved == true) await store.saveNote(surah, ayah, controller.text);
    controller.dispose();
  }
}

/// Screen 17. Tafsir text is shown unaltered, with its source.
class AyahExplainScreen extends ConsumerStatefulWidget {
  const AyahExplainScreen({required this.surah, required this.ayah, this.tab = 0, super.key});

  final int surah;
  final int ayah;
  final int tab;

  @override
  ConsumerState<AyahExplainScreen> createState() => _AyahExplainScreenState();
}

class _AyahExplainScreenState extends ConsumerState<AyahExplainScreen> {
  late final _reflection = TextEditingController();

  @override
  void initState() {
    super.initState();
    ref.read(storeProvider).logEvent('ayah_tafsir', ref: '${widget.surah}:${widget.ayah}');
  }

  @override
  void dispose() {
    _reflection.dispose();
    super.dispose();
  }

  late int _tab = widget.tab.clamp(0, 2);

  /// Al-Wasit sometimes explains a group of verses in one passage, stored
  /// under its first verse.
  (String, int)? _wasitFor(Map<int, String> all) {
    for (var a = widget.ayah; a >= 1; a--) {
      if (all[a] case final t?) return (t, a);
    }
    return null;
  }

  Widget _tafsirBody(BuildContext context) {
    switch (_tab) {
      case 1:
        final wasit = ref.watch(wasitProvider(widget.surah));
        return switch (wasit) {
          AsyncData(:final value) => () {
            final hit = _wasitFor(value);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hit != null && hit.$2 != widget.ayah) Muted(context.l.wasitGrouped(hit.$2), size: 9),
                Body(hit?.$1 ?? context.l.tafsirPending),
                Padding(padding: EdgeInsets.only(top: 3.u), child: Muted(context.l.sourceWasit)),
              ],
            );
          }(),
          AsyncError() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Body(context.l.wasitOffline, size: 10),
              AppButton(context.l.retry, tone: ButtonTone.soft, onTap: () => ref.invalidate(wasitProvider(widget.surah))),
            ],
          ),
          _ => Column(
            children: [
              VerseLoader(height: 90.u),
              Muted(context.l.wasitLoading, center: true),
            ],
          ),
        };
      case 2:
        final english = ref.watch(englishProvider).value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              english?[widget.surah - 1][widget.ayah - 1] ?? '',
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 11.u, height: 1.6),
            ),
            Padding(padding: EdgeInsets.only(top: 3.u), child: Muted(context.l.sourceEnglish)),
          ],
        );
      default:
        final text = ref.watch(tafsirProvider(widget.surah)).value?[widget.ayah];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Body(text ?? context.l.tafsirPending),
            if (text != null) Padding(padding: EdgeInsets.only(top: 3.u), child: Muted(context.l.sourceMuyassar)),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.explainTitle,
      children: [
        AyahCard(surah: widget.surah, ayah: widget.ayah, size: 14, mark: true),
        Segmented(
          items: [context.l.tabMuyassar, context.l.tabWasit, context.l.tabEnglish],
          selected: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Heading(_tab == 2 ? context.l.translationLabel : context.l.itsMeaningSimple),
              SizedBox(height: 3.u),
              _tafsirBody(context),
            ],
          ),
        ),
        AppButton(
          context.l.similarTitle,
          icon: Ic.layoutGrid,
          tone: ButtonTone.outline,
          onTap: () => context.push('/similar?surah=${widget.surah}&ayah=${widget.ayah}'),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Heading(context.l.thinkAboutIt), Muted(context.l.thinkPrompt)],
          ),
        ),
        Center(
          child: AppButton(
            context.l.reportError,
            tone: ButtonTone.text,
            onTap: () => reportProblem(context, ref, '${widget.surah}:${widget.ayah}'),
          ),
        ),
      ],
    );
  }
}

/// Screen 18: repetition counter with a progressive word mask.
class AyahRepeatScreen extends ConsumerStatefulWidget {
  const AyahRepeatScreen({required this.surah, required this.ayah, super.key});

  final int surah;
  final int ayah;

  @override
  ConsumerState<AyahRepeatScreen> createState() => _AyahRepeatScreenState();
}

class _AyahRepeatScreenState extends ConsumerState<AyahRepeatScreen> {
  int _count = 0;
  int _hidden = 0;
  static const _target = 100;
  late final AppStore _store;

  @override
  void initState() {
    super.initState();
    _store = ref.read(storeProvider);
  }

  @override
  void dispose() {
    if (_count > 0)
      unawaited(_store.logEvent('ayah_repeat', ref: '${widget.surah}:${widget.ayah}', amount: _count));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(contentProvider).quran.ayah(widget.surah, widget.ayah).split(' ');
    final shown = words.length - _hidden;
    return AppScreen(
      title: context.l.repeatTitle,
      rafiq: false,
      footer: Row(
        children: [
          Expanded(
            child: AppButton(
              context.l.hideMore,
              tone: ButtonTone.soft,
              onTap: _hidden < words.length ? () => setState(() => _hidden++) : null,
            ),
          ),
          SizedBox(width: 5.u),
          Expanded(
            child: AppButton(
              context.l.reciteVoice,
              icon: Ic.mic,
              onTap: () => context.push('/test/recite?surah=${widget.surah}&ayah=${widget.ayah}'),
            ),
          ),
        ],
      ),
      children: [
        AppCard(
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                textDirection: TextDirection.rtl,
                spacing: 5.u,
                runSpacing: 4.u,
                children: [
                  for (var i = 0; i < words.length; i++)
                    AnimatedOpacity(
                      duration: Motion.medium,
                      opacity: i < shown ? 1 : 0.0,
                      child: Text(
                        words[i],
                        style: TextStyle(
                          fontFamily: AppFonts.quran,
                          fontSize: 15.u,
                          height: 1.9,
                          color: AppColors.pine,
                        ),
                      ),
                    ),
                ],
              ),
              RefLine(context.ayahLabel(widget.surah, widget.ayah)),
            ],
          ),
        ),
        Pressable(
          onTap: () async {
            setState(() => _count = (_count + 1).clamp(0, _target));
            await ref.read(quranAudioProvider).playAyah(context, widget.surah, widget.ayah);
          },
          child: Center(
            child: Container(
              width: 100.u,
              height: 100.u,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.sage,
                border: Border.all(color: AppColors.pineLight, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$_count',
                    style: TextStyle(fontSize: 30.u, fontWeight: FontWeight.w700, color: AppColors.pine),
                  ),
                  Muted(context.l.ofTotal(_target)),
                ],
              ),
            ),
          ),
        ),
        Muted(context.l.repeatHint, center: true),
      ],
    );
  }
}

/// Shown under the page while a recitation started here is playing.
class _ListeningBar extends ConsumerStatefulWidget {
  const _ListeningBar();

  @override
  ConsumerState<_ListeningBar> createState() => _ListeningBarState();
}

class _ListeningBarState extends ConsumerState<_ListeningBar> {
  String? _closed;

  @override
  Widget build(BuildContext context) {
    final audio = ref.watch(audioServiceProvider);
    return StreamBuilder<AudioStatus>(
      stream: audio.status,
      builder: (context, snap) {
        final status = snap.data;
        final parts = status?.tag?.split(':');
        final surah = parts?.length == 2 ? int.tryParse(parts![0]) : null;
        final ayah = parts?.length == 2 ? int.tryParse(parts![1]) : null;
        final active = status != null && (status.playing || status.loading || status.position > Duration.zero);
        if (status == null || surah == null || ayah == null || !active) return const SizedBox.shrink();
        if (_closed == status.tag && !status.playing) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.fromLTRB(11.u, 3.u, 11.u, 0),
          child: AppCard(
            padding: EdgeInsets.symmetric(horizontal: 6.u, vertical: 4.u),
            child: Row(
              children: [
                Pressable(
                  onTap: status.playing ? audio.pause : audio.play,
                  semanticLabel: status.playing ? context.l.pause : context.l.play,
                  child: Container(
                    width: 26.u,
                    height: 26.u,
                    decoration: const BoxDecoration(color: AppColors.pine, shape: BoxShape.circle),
                    child: Icon(status.playing ? Ic.pause : Ic.play, size: 12.u, color: Colors.white),
                  ),
                ),
                SizedBox(width: 6.u),
                Expanded(
                  child: Pressable(
                    onTap: () => context.push('/player'),
                    child: Body(context.ayahLabel(surah, ayah), size: 10),
                  ),
                ),
                Pressable(
                  onTap: () async {
                    setState(() => _closed = status.tag);
                    await audio.stop();
                  },
                  semanticLabel: context.l.stopListening,
                  child: Padding(
                    padding: EdgeInsets.all(4.u),
                    child: Icon(Ic.x, size: 13.u, color: AppColors.muted),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
