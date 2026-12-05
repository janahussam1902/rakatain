import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/theme/app_colors.dart';
import 'package:rakatain/core/theme/ui_scale.dart';
import 'package:rakatain/core/ui/cards.dart';
import 'package:rakatain/core/ui/islamic_text.dart';

/// Shown while a slow screen fetches from the network: a short verse or an
/// authenticated hadith to read instead of a bare spinner, changing every few
/// seconds. Quick local loads keep their plain indicators.
class VerseLoader extends ConsumerStatefulWidget {
  const VerseLoader({this.height, super.key});

  final double? height;

  @override
  ConsumerState<VerseLoader> createState() => _VerseLoaderState();
}

class _VerseLoaderState extends ConsumerState<VerseLoader> {
  // Verses as (surah, ayah, first word, end word), cut from the mushaf text itself.
  static const _verses = [
    (94, 6, 0, null),
    (2, 152, 0, null),
    (20, 114, 13, null),
    (65, 3, 5, 11),
    (13, 28, 6, null),
    (39, 53, 6, 11),
    (93, 5, 0, null),
    (50, 16, 8, null),
    (2, 153, 6, null),
    (65, 2, 24, null),
    (12, 87, 6, 11),
  ];

  // Short authenticated hadiths from the reviewed collection.
  static const _hadiths = [
    'adwam',
    'niyya',
    'hawqala',
    'maruf',
    'kalima',
    'salawat',
    'ghayb',
    'khair',
    'sadaqaMal',
    'yujab',
    'sifran',
  ];

  static const _every = Duration(seconds: 6);
  static final _random = Random();

  // Verses and hadiths alternate, starting anywhere, so two waits rarely look alike.
  late final List<Object> _order = _shuffled();
  int _index = 0;
  Timer? _timer;

  static List<Object> _shuffled() {
    final verses = [..._verses]..shuffle(_random);
    final hadiths = [..._hadiths]..shuffle(_random);
    return [
      for (var i = 0; i < max(verses.length, hadiths.length); i++) ...[
        if (i < verses.length) verses[i],
        if (i < hadiths.length) hadiths[i],
      ],
    ];
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_every, (_) => setState(() => _index = (_index + 1) % _order.length));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    final night = isNight(context);
    final item = _order[_index];
    final Widget text = switch (item) {
      (final int surah, final int ayah, final int from, final int? until) => Column(
        key: ValueKey('$surah:$ayah'),
        mainAxisSize: MainAxisSize.min,
        children: [
          QuranText(quran.ayah(surah, ayah).split(' ').sublist(from, until).join(' '), size: 13),
          RefLine(context.ayahLabel(surah, ayah)),
        ],
      ),
      final String id => HadithCard(id, key: ValueKey(id), size: 11, boxed: false),
      _ => const SizedBox.shrink(),
    };
    return SizedBox(
      height: widget.height ?? 140.u,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.u), child: text),
            ),
          ),
          SizedBox(height: 10.u),
          SizedBox(
            width: 60.u,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: night ? AppColors.nightInk : AppColors.pine,
                backgroundColor: night ? AppColors.nightLine : AppColors.line,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
