import 'dart:async';
import 'dart:typed_data';

import 'package:geolocator/geolocator.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

// Browser versions of the device services. Anything a web page cannot do on
// its own, such as scheduling a notification while closed or ringing an
// alarm, reports itself as unavailable instead of pretending to work.

class WebLocationService implements LocationService {
  @override
  Future<GeoPoint?> current() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Object {
      return null;
    }
  }

  @override
  Stream<CompassReading>? compass() => null;
}

/// Browsers give a page no way to wake the phone at a set time.
class WebAlarmService implements AlarmService {
  @override
  Future<void> init(void Function(int id) onRing) async {}

  @override
  Future<void> schedule(AlarmRequest request) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> stop(int id) async {}
}

/// Scheduled local notifications need the installed app. The web build keeps
/// every reminder setting so the same account behaves the same in the app.
class WebNotificationService implements NotificationService {
  @override
  Future<void> init(void Function(String? payload, String? action) onSelect) async {}

  @override
  Future<PermissionResult> requestPermission() async => PermissionResult.denied;

  @override
  Future<void> schedule(LocalNotice notice) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelRange(int from, int to) async {}
}

/// Records to an in-memory blob; the returned path is a blob URL the player
/// can open directly.
class WebRecorderService implements RecorderService {
  final _recorder = AudioRecorder();

  @override
  Future<bool> start(String name) async {
    if (!await _recorder.hasPermission()) return false;
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.wav), path: name);
    return true;
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> discard(String path) async {}
}

/// Files the page creates stay in memory and are shared as data, since a
/// browser has no writable folder.
class WebExternalService implements ExternalService {
  final _files = <String, List<int>>{};

  @override
  Future<void> call(String number) => launchUrl(Uri(scheme: 'tel', path: number));

  @override
  Future<bool> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !const {'https', 'http', 'geo', 'tel'}.contains(uri.scheme)) return false;
    return launchUrl(uri, webOnlyWindowName: '_blank');
  }

  @override
  Future<void> share(String text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Future<void> shareFile(String path, {String? text}) async {
    final bytes = _files[path];
    if (bytes == null) return;
    final name = path.split('/').last;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(Uint8List.fromList(bytes), name: name, mimeType: name.endsWith('.png') ? 'image/png' : null),
        ],
        fileNameOverrides: [name],
        text: text,
      ),
    );
  }

  /// A browser has no screen lock to ask for, so private spaces open directly.
  @override
  Future<bool> authenticate(String reason) async => true;

  @override
  Future<String> supportPath(String name) async => 'memory/$name';

  @override
  Future<void> writeBytes(String path, List<int> bytes) async {
    _files[path] = List.of(bytes);
  }
}
