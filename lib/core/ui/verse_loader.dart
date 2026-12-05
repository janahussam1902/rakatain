import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/theme/app_colors.dart';
import 'package:rakatain/core/theme/ui_scale.dart';
import 'package:rakatain/core/ui/cards.dart';
import 'package:rakatain/core/ui/islamic_text.dart';

/// Shown while a slow screen fetches from the network: a short verse to read
/// instead of a bare spinner. Quick local loads keep their plain indicators.
class VerseLoader extends ConsumerStatefulWidget {
  const VerseLoader({this.height, super.key});

  final double? height;

  @override
  ConsumerState<VerseLoader> createState() => _VerseLoaderState();
}

class _VerseLoaderState extends ConsumerState<VerseLoader> {
  // (surah, ayah, first word, end word) taken from the mushaf text itself.
  static const _verses = [
    (94, 6, 0, null),
    (2, 152, 0, null),
    (20, 114, 13, null),
    (65, 3, 5, 11),
    (13, 28, 6, null),
  ];

  late final _verse = _verses[Random().nextInt(_verses.length)];

  @override
  Widget build(BuildContext context) {
    final quran = ref.watch(contentProvider).quran;
    final (surah, ayah, from, until) = _verse;
    final words = quran.ayah(surah, ayah).split(' ');
    final night = isNight(context);
    return SizedBox(
      height: widget.height ?? 120.u,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          QuranText(words.sublist(from, until).join(' '), size: 13),
          SizedBox(height: 2.u),
          RefLine(context.ayahLabel(surah, ayah)),
          SizedBox(height: 8.u),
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
