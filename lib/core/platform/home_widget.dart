import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rakatain/core/content/quran_data.dart';

class WidgetPrayer {
  const WidgetPrayer(this.name, this.time, this.at);
  final String name;
  final String time;
  final DateTime at;
}

/// Pushes what the home screen widget shows. Android only for now: the iOS
/// widget needs a WidgetKit extension target added in Xcode.
class HomeWidgetBridge {
  const HomeWidgetBridge();

  static const _channel = MethodChannel('rakatain/widget');

  Future<void> update({
    required String label,
    required List<WidgetPrayer> prayers,
    required String verse,
    required String reference,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final data = jsonEncode({
      'label': label,
      'prayers': [
        for (final p in prayers) {'name': p.name, 'time': p.time, 'at': p.at.millisecondsSinceEpoch},
      ],
      'verse': forSystemFont(verse),
      'ref': reference,
    });
    try {
      await _channel.invokeMethod<bool>('update', data);
    } on PlatformException {
      // A missing widget host is not an error worth surfacing.
    } on MissingPluginException {
      // Engines started without the activity, such as background isolates.
    }
  }
}
