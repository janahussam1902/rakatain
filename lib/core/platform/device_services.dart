import 'dart:async';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rakatain/core/content/quran_data.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

class DeviceLocationService implements LocationService {
  @override
  bool get compassNeedsPermission => false;

  @override
  Future<bool> allowCompass() async => true;

  @override
  Future<GeoPoint?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Exception {
      return null;
    }
  }

  @override
  Stream<CompassReading>? compass() {
    final events = FlutterCompass.events;
    if (events == null) return null;
    return events.where((e) => e.heading != null).map((e) => CompassReading(e.heading!, e.accuracy));
  }
}

class DeviceAlarmService implements AlarmService {
  StreamSubscription<AlarmSet>? _subscription;
  final Set<int> _handled = {};

  static const _sound = 'assets/audio/wake_chime.wav';

  @override
  Future<void> init(void Function(int id) onRing) async {
    await Alarm.init();
    await _subscription?.cancel();
    _subscription = Alarm.ringing.listen((set) {
      for (final alarm in set.alarms) {
        if (_handled.add(alarm.id)) onRing(alarm.id);
      }
      _handled.retainAll(set.alarms.map((a) => a.id));
    });
  }

  @override
  Future<void> schedule(AlarmRequest request) async {
    await Alarm.set(
      alarmSettings: AlarmSettings(
        id: request.id,
        dateTime: request.at,
        assetAudioPath: request.vibrateOnly ? null : _sound,
        vibrate: true,
        volumeSettings: VolumeSettings.fade(
          fadeDuration: const Duration(seconds: 12),
          volume: request.vibrateOnly ? 0 : 0.9,
        ),
        notificationSettings: NotificationSettings(title: request.title, body: request.body),
        warningNotificationOnKill: Platform.isIOS,
        androidStopAlarmOnTermination: false,
      ),
    );
  }

  @override
  Future<void> cancel(int id) async {
    await Alarm.stop(id);
  }

  @override
  Future<void> stop(int id) async {
    await Alarm.stop(id);
  }
}

class DeviceNotificationService implements NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _channels = {
    'adhan': ('Adhan', Importance.max),
    'daily': ('Daily', Importance.defaultImportance),
    'hifz': ('Memorization', Importance.defaultImportance),
    'reminders': ('Reminders', Importance.high),
  };

  @override
  Future<void> init(void Function(String? payload, String? action) onSelect) async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onSelect(r.payload, r.actionId),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true && response != null) onSelect(response.payload, response.actionId);
  }

  @override
  Future<PermissionResult> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final granted =
        await android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
        false;
    await android?.requestExactAlarmsPermission();
    return granted ? PermissionResult.granted : PermissionResult.denied;
  }

  @override
  Future<void> schedule(LocalNotice notice) async {
    final channel = _channels[notice.channel] ?? _channels['reminders']!;
    await _plugin.zonedSchedule(
      id: notice.id,
      title: forSystemFont(notice.title),
      body: forSystemFont(notice.body),
      payload: notice.payload,
      scheduledDate: tz.TZDateTime.from(notice.at.toUtc(), tz.UTC),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          notice.channel,
          channel.$1,
          importance: channel.$2,
          priority: channel.$2 == Importance.max ? Priority.max : Priority.defaultPriority,
          category: notice.channel == 'adhan' ? AndroidNotificationCategory.reminder : null,
          actions: [
            for (final a in notice.actions)
              AndroidNotificationAction(a.id, a.label, showsUserInterface: a.id != 'later'),
          ],
          styleInformation: BigTextStyleInformation(notice.body),
        ),
        iOS: DarwinNotificationDetails(
          interruptionLevel: notice.channel == 'adhan' ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
        ),
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelRange(int from, int to) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final n in pending) {
      if (n.id >= from && n.id <= to) await _plugin.cancel(id: n.id);
    }
  }
}

class DeviceRecorderService implements RecorderService {
  final _recorder = AudioRecorder();

  @override
  Future<bool> start(String name) async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getApplicationSupportDirectory();
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: p.join(dir.path, '$name.m4a'));
    return true;
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> discard(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}

class DeviceExternalService implements ExternalService {
  final _auth = LocalAuthentication();

  @override
  Future<void> call(String number) => launchUrl(Uri(scheme: 'tel', path: number));

  @override
  Future<bool> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !const {'https', 'http', 'geo', 'tel'}.contains(uri.scheme)) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Future<void> share(String text) async {
    await SharePlus.instance.share(ShareParams(text: forSystemFont(text)));
  }

  @override
  Future<void> shareFile(String path, {String? text}) async {
    await SharePlus.instance.share(ShareParams(files: [XFile(path)], text: text));
  }

  /// Falls back to open access only on devices with no lock configured at all.
  @override
  Future<bool> authenticate(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return true;
      return await _auth.authenticate(localizedReason: reason);
    } on Exception catch (e) {
      debugPrint('Authentication failed: ${e.runtimeType}');
      return false;
    }
  }

  @override
  Future<String> supportPath(String name) async => p.join((await getApplicationSupportDirectory()).path, name);

  @override
  Future<void> writeBytes(String path, List<int> bytes) async {
    await File(path).writeAsBytes(bytes, flush: true);
  }
}

/// The install already carries the app and the mushaf text; recordings are
/// saved as files in the app's support folder.
class DeviceOfflineStore implements OfflineStore {
  Directory? _dir;

  Future<Directory> _folder() async {
    final dir = _dir ??= Directory(p.join((await getApplicationSupportDirectory()).path, 'verse_audio'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _file(String url) async =>
      File(p.join((await _folder()).path, url.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_')));

  @override
  bool get appNeedsSaving => false;

  @override
  Future<bool> appSaved() async => true;

  @override
  Future<void> saveApp({void Function(int done, int total)? onProgress}) async {}

  @override
  Future<void> removeApp() async {}

  @override
  Future<void> saveAudio(List<String> urls, {void Function(int done)? onProgress}) async {
    final client = http.Client();
    try {
      var done = 0;
      for (final url in urls) {
        final file = await _file(url);
        if (!file.existsSync()) {
          final response = await client.get(Uri.parse(url));
          if (response.statusCode != 200) throw HttpException('download failed: ${response.statusCode}');
          // Written beside the target first so an interrupted download never looks saved.
          final partial = File('${file.path}.part');
          await partial.writeAsBytes(response.bodyBytes, flush: true);
          await partial.rename(file.path);
        }
        onProgress?.call(++done);
      }
    } finally {
      client.close();
    }
  }

  @override
  Future<void> removeAudio(List<String> urls) async {
    for (final url in urls) {
      final file = await _file(url);
      if (file.existsSync()) await file.delete();
    }
  }

  @override
  Future<String> resolve(String url) async {
    final file = await _file(url);
    return file.existsSync() ? Uri.file(file.path).toString() : url;
  }
}
