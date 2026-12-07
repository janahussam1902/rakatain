import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:geolocator/geolocator.dart';
import 'package:rakatain/core/content/quran_data.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web/web.dart' as web;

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
  Stream<CompassReading>? compass() => _compass ??= _openCompass();

  Stream<CompassReading>? _compass;

  Stream<CompassReading>? _openCompass() {
    final bridge = _compassBridge;
    if (bridge == null) return null;
    late final StreamController<CompassReading> readings;
    JSFunction? listener;
    readings = StreamController<CompassReading>.broadcast(
      onListen: () {
        listener = ((web.Event event) {
          final detail = (event as web.CustomEvent).detail as _Heading?;
          if (detail == null) return;
          final accuracy = detail.accuracy.toDartDouble;
          readings.add(CompassReading(detail.heading.toDartDouble, accuracy < 0 ? null : accuracy));
        }).toJS;
        web.window.addEventListener('rakatain-heading', listener);
        bridge.start();
      },
      onCancel: () {
        bridge.stop();
        if (listener != null) web.window.removeEventListener('rakatain-heading', listener);
      },
    );
    return readings.stream;
  }

  @override
  bool get compassNeedsPermission => _compassBridge?.needsPermission().toDart ?? false;

  @override
  Future<bool> allowCompass() async {
    final bridge = _compassBridge;
    if (bridge == null) return false;
    try {
      return (await bridge.requestPermission().toDart).toDart;
    } on Object {
      return false;
    }
  }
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
    await SharePlus.instance.share(ShareParams(text: forSystemFont(text)));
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

/// The browser keeps the app and the recordings in Cache Storage; `sw.js`
/// answers from it when the network is gone, so playback needs no rewriting.
class WebOfflineStore implements OfflineStore {
  static const _app = 'rakatain-shell';
  static const _audio = 'rakatain-verse-audio';

  Future<web.Cache> _open(String name) => web.window.caches.open(name).toDart;

  String _absolute(String path) => web.URL(path, web.document.baseURI).href;

  /// Asks the browser not to clear saved copies when space runs low.
  void _keep() => unawaited(web.window.navigator.storage.persist().toDart);

  @override
  bool get appNeedsSaving => true;

  @override
  Future<bool> appSaved() async {
    if (!(await web.window.caches.has(_app).toDart).toDart) return false;
    return await (await _open(_app)).match(_absolute('main.dart.js').toJS).toDart != null;
  }

  @override
  Future<void> saveApp({void Function(int done, int total)? onProgress}) async {
    _keep();
    final listing = await web.window.fetch('offline-manifest.json'.toJS, web.RequestInit(cache: 'no-store')).toDart;
    if (!listing.ok) throw StateError('offline manifest unavailable: ${listing.status}');
    final paths = ((await listing.json().toDart) as JSArray<JSString>).toDart.map((p) => p.toDart).toList();
    final cache = await _open(_app);
    var done = 0;
    for (final path in paths) {
      final url = _absolute(path);
      final response = await web.window.fetch(url.toJS, web.RequestInit(cache: 'reload')).toDart;
      if (!response.ok) throw StateError('could not save $path: ${response.status}');
      await cache.put(url.toJS, response).toDart;
      onProgress?.call(++done, paths.length);
    }
  }

  @override
  Future<void> removeApp() => web.window.caches.delete(_app).toDart;

  @override
  Future<void> saveAudio(List<String> urls, {void Function(int done)? onProgress}) async {
    _keep();
    final cache = await _open(_audio);
    var done = 0;
    for (final url in urls) {
      if (await cache.match(url.toJS).toDart == null) {
        await cache.put(url.toJS, await _download(url)).toDart;
      }
      onProgress?.call(++done);
    }
  }

  /// Readable when the host allows it; otherwise kept as an opaque copy,
  /// which the worker can still hand to the audio element.
  Future<web.Response> _download(String url) async {
    try {
      final response = await web.window.fetch(url.toJS).toDart;
      if (response.ok) return response;
      throw StateError('download failed: ${response.status}');
    } on StateError {
      rethrow;
    } on Object {
      return web.window.fetch(url.toJS, web.RequestInit(mode: 'no-cors')).toDart;
    }
  }

  @override
  Future<void> removeAudio(List<String> urls) async {
    final cache = await _open(_audio);
    for (final url in urls) {
      await cache.delete(url.toJS).toDart;
    }
  }

  @override
  Future<String> resolve(String url) async => url;
}

/// Talks to the small install bridge in index.html, which catches the
/// browser's install offer before the app has started.
class WebInstallService implements InstallService {
  WebInstallService() {
    web.window.addEventListener('rakatain-install', ((web.Event _) => _changes.add(mode)).toJS);
  }

  final _changes = StreamController<InstallMode>.broadcast();

  @override
  Stream<InstallMode> get changes => _changes.stream;

  @override
  InstallMode get mode => switch (_installBridge?.mode().toDart) {
    'installed' => InstallMode.installed,
    'prompt' => InstallMode.prompt,
    'ios' => InstallMode.shareSheet,
    _ => InstallMode.unavailable,
  };

  @override
  Future<bool> install() async {
    final bridge = _installBridge;
    if (bridge == null) return false;
    try {
      return (await bridge.prompt().toDart).toDart;
    } on Object {
      return false;
    }
  }
}

@JS('rakatainInstall')
external _InstallBridge? get _installBridge;

extension type _InstallBridge(JSObject _) implements JSObject {
  external JSString mode();
  external JSPromise<JSBoolean> prompt();
}

void clearLaunchQuery() {
  final location = web.window.location;
  if (location.search.isEmpty) return;
  web.window.history.replaceState(null, '', '${location.pathname}${location.hash}');
}

class WebPushService implements PushService {
  @override
  bool get supported => _pushBridge?.supported().toDart ?? false;

  @override
  Future<String?> subscribe(String publicKey) async {
    final bridge = _pushBridge;
    if (bridge == null || publicKey.isEmpty) return null;
    final json = (await bridge.subscribe(publicKey.toJS).toDart).toDart;
    return json.isEmpty ? null : json;
  }

  @override
  Future<String?> unsubscribe() async {
    final bridge = _pushBridge;
    if (bridge == null) return null;
    final endpoint = (await bridge.unsubscribe().toDart).toDart;
    return endpoint.isEmpty ? null : endpoint;
  }

  @override
  String get timeZone => _pushBridge?.timeZone().toDart ?? '';
}

@JS('rakatainPush')
external _PushBridge? get _pushBridge;

extension type _PushBridge(JSObject _) implements JSObject {
  external JSBoolean supported();
  external JSPromise<JSString> subscribe(JSString publicKey);
  external JSPromise<JSString> unsubscribe();
  external JSString timeZone();
}

@JS('rakatainCompass')
external _CompassBridge? get _compassBridge;

extension type _CompassBridge(JSObject _) implements JSObject {
  external JSBoolean needsPermission();
  external JSPromise<JSBoolean> requestPermission();
  external void start();
  external void stop();
}

extension type _Heading(JSObject _) implements JSObject {
  external JSNumber get heading;
  external JSNumber get accuracy;
}
