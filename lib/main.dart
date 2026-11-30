import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:rakatain/app/app.dart';
import 'package:rakatain/app/app_events.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/content/content.dart';
import 'package:rakatain/core/data/app_store.dart';
import 'package:rakatain/core/data/sync_service.dart';
import 'package:rakatain/core/db/sql_db.dart';
import 'package:rakatain/core/platform/device_services.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/platform/supabase_account.dart';
import 'package:rakatain/features/quran/quran_common.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.rakatain.app.audio',
    androidNotificationChannelName: 'Quran audio',
    androidNotificationOngoing: true,
  );

  final content = await AppContent.load(rootBundle);
  final db = await SqlDb.open();
  final AccountService account = await _connectAccount();
  final notifications = DeviceNotificationService();
  final alarms = DeviceAlarmService();

  late final ProviderContainer container;
  final store = AppStore(db, onChanged: () => container.read(revisionProvider.notifier).bump());
  container = ProviderContainer(
    overrides: [
      contentProvider.overrideWithValue(content),
      assetBundleProvider.overrideWithValue(rootBundle),
      storeProvider.overrideWithValue(store),
      accountServiceProvider.overrideWithValue(account),
      notificationServiceProvider.overrideWithValue(notifications),
      alarmServiceProvider.overrideWithValue(alarms),
      locationServiceProvider.overrideWithValue(DeviceLocationService()),
      audioServiceProvider.overrideWithValue(DeviceAudioService()),
      speechServiceProvider.overrideWithValue(DeviceSpeechService()),
      voiceServiceProvider.overrideWithValue(DeviceVoiceService()),
      recorderServiceProvider.overrideWithValue(DeviceRecorderService()),
      externalServiceProvider.overrideWithValue(DeviceExternalService()),
    ],
  );

  final events = AppEvents(container);
  await notifications.init(events.onNotification);
  await alarms.init(events.onAlarm);
  SyncService(store, account).start();
  await store.logEvent('app_open');
  final onboarded = await store.flag('onboarded');
  final active = await store.activeProfile();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: RakatainApp(
        startLocation: !onboarded ? '/welcome' : (active?.isChild ?? false ? '/kid' : '/home'),
      ),
    ),
  );
  unawaited(events.afterLaunch());
}

Future<AccountService> _connectAccount() async {
  if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) return OfflineAccountService();
  try {
    return await SupabaseAccountService.connect(url: _supabaseUrl, anonKey: _supabaseKey);
  } on Exception {
    return OfflineAccountService();
  }
}
