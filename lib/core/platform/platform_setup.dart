import 'package:rakatain/core/db/local_db.dart';
import 'package:rakatain/core/platform/services.dart';

/// Everything that differs between the installed app and the web build.
class PlatformSetup {
  const PlatformSetup({
    required this.db,
    required this.notifications,
    required this.alarms,
    required this.location,
    required this.recorder,
    required this.external,
    required this.offline,
    required this.isWeb,
  });

  final LocalDb db;
  final NotificationService notifications;
  final AlarmService alarms;
  final LocationService location;
  final RecorderService recorder;
  final ExternalService external;
  final OfflineStore offline;
  final bool isWeb;
}
