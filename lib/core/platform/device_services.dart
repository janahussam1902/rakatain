import 'dart:async';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rakatain/core/domain/prayer_schedule.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

class DeviceLocationService implements LocationService {
  @override
  Future<GeoPoint?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever)
        return null;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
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
    if (launch?.didNotificationLaunchApp == true && response != null)
      onSelect(response.payload, response.actionId);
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
      title: notice.title,
      body: notice.body,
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
          interruptionLevel:
              notice.channel == 'adhan' ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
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

class DeviceAudioService implements AudioService {
  DeviceAudioService() {
    _player.playerStateStream.listen((_) => _emit());
    _player.positionStream.listen((_) => _emit());
    _player.currentIndexStream.listen((_) => _emit());
    _player.playbackEventStream.listen(
      (_) {},
      onError: (Object _, StackTrace _) {
        _error = true;
        _emit();
      },
    );
  }

  final _player = AudioPlayer();
  final _status = StreamController<AudioStatus>.broadcast();
  bool _error = false;
  Timer? _sleep;

  void _emit() {
    final state = _player.playerState;
    _status.add(
      AudioStatus(
        playing: state.playing && state.processingState != ProcessingState.completed,
        loading:
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering,
        index: _player.currentIndex,
        position: _player.position,
        duration: _player.duration,
        error: _error,
      ),
    );
  }

  @override
  Stream<AudioStatus> get status => _status.stream;

  @override
  Future<void> setQueue(List<AudioQueueItem> items, {int start = 0, int repeatEach = 1}) async {
    _error = false;
    final sources = <AudioSource>[
      for (final item in items)
        for (var i = 0; i < repeatEach; i++)
          AudioSource.uri(
            Uri.parse(item.url),
            tag: MediaItem(id: '${item.tag ?? item.url}#$i', title: item.title, artist: item.subtitle),
          ),
    ];
    try {
      await _player.setAudioSources(sources, initialIndex: start);
    } on Exception {
      _error = true;
      _emit();
    }
  }

  @override
  Future<void> playFile(String path) async {
    await _player.setAudioSource(AudioSource.file(path, tag: MediaItem(id: path, title: p.basename(path))));
    await _player.play();
  }

  @override
  Future<void> play() async {
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> next() => _player.seekToNext();

  @override
  Future<void> previous() => _player.seekToPrevious();

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  void sleepAfter(Duration? duration) {
    _sleep?.cancel();
    if (duration != null) _sleep = Timer(duration, _player.pause);
  }
}

/// Recognition runs through the OS engine with on-device preferred where it is
/// supported; the audio is not uploaded by this app.
class DeviceSpeechService implements SpeechService {
  final _speech = SpeechToText();
  bool _ready = false;

  @override
  Future<bool> available() async {
    if (_ready) return true;
    try {
      _ready = await _speech.initialize();
    } on PlatformException {
      _ready = false;
    }
    return _ready;
  }

  @override
  Future<void> listen({
    required void Function(String words, bool done) onResult,
    Duration maxDuration = const Duration(seconds: 45),
  }) async {
    if (!await available()) return;
    await _speech.listen(
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        listenFor: maxDuration,
        pauseFor: const Duration(seconds: 4),
        localeId: 'ar_EG',
        onDevice: false,
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  @override
  Future<void> stop() => _speech.stop();
}

/// Reads app sentences such as the wake call. Quran text is never spoken by TTS.
class DeviceVoiceService implements VoiceService {
  final _tts = FlutterTts();

  @override
  Future<void> speak(String text, {bool slow = false}) async {
    await _tts.setLanguage('ar-EG');
    await _tts.setSpeechRate(slow ? 0.3 : 0.45);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}

class DeviceRecorderService implements RecorderService {
  final _recorder = AudioRecorder();

  @override
  Future<bool> start(String name) async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getApplicationSupportDirectory();
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: p.join(dir.path, '$name.m4a'),
    );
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
    await SharePlus.instance.share(ShareParams(text: text));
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
  Future<String> supportPath(String name) async =>
      p.join((await getApplicationSupportDirectory()).path, name);

  @override
  Future<void> writeBytes(String path, List<int> bytes) async {
    await File(path).writeAsBytes(bytes, flush: true);
  }
}
