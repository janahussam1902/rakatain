import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/routes.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/content/library_content.dart';
import 'package:rakatain/core/content/quran_data.dart';
import 'package:rakatain/core/domain/arabic.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/library/library_common.dart';
import 'package:rakatain/features/quran/quran_common.dart';

/// One search box for the whole app: features, surahs, names and topics.
class AppSearchScreen extends ConsumerStatefulWidget {
  const AppSearchScreen({super.key});

  @override
  ConsumerState<AppSearchScreen> createState() => _AppSearchScreenState();
}

class _AppSearchScreenState extends ConsumerState<AppSearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(contentProvider);
    final guide = ref.watch(guideProvider).value;
    final library = ref.watch(libraryProvider).value;
    final q = skeleton(_query);
    final features = guide?.search(_query) ?? const [];
    final surahs = q.length < 2
        ? const <SurahInfo>[]
        : content.quran.surahs.where((s) => skeleton(s.name).contains(q)).take(5);
    final names = [
      if (q.length >= 2)
        for (final (i, n) in content.names.indexed)
          if (skeleton(n['name'] as String).contains(q)) (i, n),
    ].take(5);
    final topics = q.length < 2
        ? const <VerseTopic>[]
        : (library?.match(_query) ?? const <VerseTopic>[]).take(4).toList();
    final empty = features.isEmpty && surahs.isEmpty && names.isEmpty && topics.isEmpty;
    return AppScreen(
      title: context.l.searchAll,
      children: [
        TextField(
          autofocus: true,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: context.l.searchAllHint,
            prefixIcon: Icon(Ic.search, size: 13.u),
          ),
        ),
        if (q.length < 2) ...[
          Muted(context.l.searchAllIntro, size: 10),
          AppCard(
            onTap: () => context.push('/rafiq'),
            child: Row(
              children: [
                FeatureArt(Ic.messageCircle, size: 12),
                SizedBox(width: 6.u),
                Expanded(child: Body(context.l.askRafiqWhere, size: 10.2)),
              ],
            ),
          ),
        ],
        if (features.isNotEmpty) SectionLabel(context.l.searchFeatures),
        for (final f in features)
          AppCard(
            onTap: () => openRoute(context, f.route),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Heading(f.title, size: 10.5), Muted(f.about, size: 9.2), Muted(f.where, size: 8.4)],
            ),
          ),
        if (surahs.isNotEmpty) SectionLabel(context.l.searchSurahs),
        for (final s in surahs)
          AppCard(
            onTap: () => context.push('/mushaf?surah=${s.number}'),
            child: Row(
              children: [
                Expanded(child: Heading(context.l.surahNamed(s.name), size: 10.5)),
                Muted(context.l.ayatCount(toArabicDigits(s.count)), size: 9),
              ],
            ),
          ),
        if (names.isNotEmpty) SectionLabel(context.l.namesTitle),
        for (final (i, n) in names)
          AppCard(
            onTap: () => context.push('/names/$i'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Heading(n['name'] as String, size: 10.5), Muted(n['meaning'] as String, size: 9.2)],
            ),
          ),
        if (topics.isNotEmpty) SectionLabel(context.l.verseForYou),
        for (final t in topics)
          AppCard(onTap: () => context.push('/verse/${t.key}'), child: Heading(t.title, size: 10.5)),
        if (q.length >= 2 && empty) EmptyNote(context.l.verseNoMatch, icon: Ic.search),
      ],
    );
  }
}

/// Listens to a recitation and names the verse.
class IdentifyScreen extends ConsumerStatefulWidget {
  const IdentifyScreen({super.key});

  @override
  ConsumerState<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends ConsumerState<IdentifyScreen> {
  bool _listening = false;
  bool _unavailable = false;
  String _heard = '';
  List<QuranSearchHit> _hits = const [];

  @override
  void dispose() {
    if (_listening) unawaited(ref.read(speechServiceProvider).stop());
    super.dispose();
  }

  Future<void> _toggle() async {
    final speech = ref.read(speechServiceProvider);
    if (_listening) {
      await speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!await speech.available()) {
      if (mounted) setState(() => _unavailable = true);
      return;
    }
    setState(() {
      _listening = true;
      _heard = '';
      _hits = const [];
    });
    await speech.listen(
      maxDuration: const Duration(seconds: 20),
      onResult: (words, done) {
        if (!mounted) return;
        final hits = ref.read(contentProvider).quran.identify(words);
        setState(() {
          _heard = words;
          if (hits.isNotEmpty || done) _hits = hits;
          if (done) _listening = false;
        });
        if (done && words.isEmpty) noteSpeechMiss(context, ref.read(speechServiceProvider).lastMiss);
        if (done && words.isNotEmpty) unawaited(ref.read(storeProvider).logEvent('identify', ref: hits.firstOrNull?.position.id));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.identifyTitle,
      children: [
        Muted(context.l.identifyIntro, size: 10),
        Center(
          child: Pressable(
            onTap: _toggle,
            semanticLabel: context.l.micLabel,
            child: AnimatedContainer(
              duration: Motion.medium,
              width: 74.u,
              height: 74.u,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _listening ? context.tone.amber : context.tone.pine,
                boxShadow: [if (_listening) BoxShadow(color: context.tone.amber.withValues(alpha: .35), blurRadius: 18.u)],
              ),
              child: Icon(_listening ? Ic.square : Ic.mic, size: 26.u, color: Colors.white),
            ),
          ),
        ),
        Center(child: Muted(_listening ? context.l.identifyListening : context.l.identifyTap, size: 10)),
        if (_unavailable) InfoCard(color: context.tone.amberLight, child: Body(context.l.identifyMicOff, size: 10)),
        if (_heard.isNotEmpty && _hits.isEmpty && !_listening) EmptyNote(context.l.identifyNone, icon: Ic.search),
        for (final (i, h) in _hits.indexed)
          Reveal(
            index: i,
            child: AppCard(
              onTap: () => context.push('/mushaf?surah=${h.position.surah}&ayah=${h.position.ayah}&visit=1'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (i == 0) Muted(context.l.identifyBest, size: 9),
                  QuranText(h.text, size: i == 0 ? 13 : 11),
                  RefLine(context.ayahLabel(h.position.surah, h.position.ayah)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Near-repeat verses, with the differing words picked out.
class SimilarScreen extends ConsumerWidget {
  const SimilarScreen({this.surah, this.ayah, super.key});

  final int? surah;
  final int? ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quran = ref.watch(contentProvider).quran;
    final position = ref.watch(readPositionProvider).value;
    final s = surah ?? position?['surah'] as int? ?? 2;
    final a = ayah ?? position?['ayah'] as int? ?? 1;
    final here = AyahPosition(s, a);
    final similar = quran.similar(s, a);
    return AppScreen(
      title: context.l.similarTitle,
      children: [
        Muted(context.l.similarIntro, size: 10),
        AyahCard(surah: s, ayah: a, size: 13),
        if (similar.isEmpty) EmptyNote(context.l.similarNone, icon: Ic.circleCheck),
        for (final other in similar)
          AppCard(
            onTap: () => context.push('/ayah/${other.surah}/${other.ayah}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Diff(quran.ayah(other.surah, other.ayah), quran.sharedWords(here, other)),
                RefLine(context.ayahLabel(other.surah, other.ayah)),
              ],
            ),
          ),
        if (similar.isNotEmpty) Muted(context.l.similarLegend, size: 9, center: true),
      ],
    );
  }
}

class _Diff extends StatelessWidget {
  const _Diff(this.text, this.shared);

  final String text;
  final List<bool> shared;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    if (words.length != shared.length) return QuranText(text, size: 11.5);
    final base = TextStyle(fontFamily: AppFonts.quran, fontSize: 11.5.u, height: 2.05, color: context.tone.pineText);
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < words.length; i++)
            TextSpan(
              text: '${words[i]} ',
              style: shared[i] ? base : base.copyWith(color: context.tone.clay, backgroundColor: context.tone.clayLight),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }
}

/// The verses read before sleep, played back to back with a stop timer.
class SleepScreen extends ConsumerStatefulWidget {
  const SleepScreen({super.key});

  @override
  ConsumerState<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends ConsumerState<SleepScreen> {
  int _minutes = 20;

  static const _passages = [(2, 255, 255), (2, 285, 286), (112, 1, 4), (113, 1, 5), (114, 1, 6)];

  Future<void> _start() async {
    final audio = ref.read(audioServiceProvider);
    await ref.read(quranAudioProvider).playPassages(context, _passages);
    audio.sleepAfter(Duration(minutes: _minutes));
    await ref.read(storeProvider).logEvent('sleep_mode');
    if (mounted) context.push('/player');
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    return AppScreen(
      title: context.l.sleepTitle,
      night: true,
      children: [
        SkyBackdrop(
          image: Sky.night,
          radius: 18,
          drift: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(14.u, 64.u, 14.u, 12.u),
            child: Text(context.l.sleepIntro, style: onSky(10.5, alpha: 0.95)),
          ),
        ),
        for (final (s, a, b) in _passages)
          AppCard(
            child: Row(
              children: [
                FeatureArt(Ic.moonStar, size: 12),
                SizedBox(width: 6.u),
                Expanded(child: Heading(context.ayahLabel(s, a, b == a ? null : b), size: 10.5)),
                Muted(quran.surah(s).name, size: 9),
              ],
            ),
          ),
        const HadithCard('muawwidh', size: 10.5),
        SectionLabel(context.l.sleepStopAfter),
        Wrap(
          spacing: 4.u,
          runSpacing: 5.u,
          children: [
            for (final m in const [10, 20, 30, 45])
              Pill(context.l.nMinutes(m), selected: _minutes == m, onTap: () => setState(() => _minutes = m)),
          ],
        ),
        AppButton(context.l.sleepStart, icon: Ic.play, onTap: _start),
        AppButton(context.l.adhkarSleep, tone: ButtonTone.soft, onTap: () => context.push('/adhkar/sleep/run')),
        AppButton(context.l.surahMulk, tone: ButtonTone.text, onTap: () => context.push('/mushaf?surah=67&visit=1')),
      ],
    );
  }
}
