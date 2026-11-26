import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'core/notifications/notification_service.dart';
import 'core/storage/hive_local_box.dart';
import 'core/storage/local_database.dart';
import 'core/storage/secure_key_value_store.dart';
import 'features/auth/data/local_auth_repository.dart';

/// Layanan yang dibuka sebelum `runApp` dan disuntik ke ProviderScope.
class AppServices {
  const AppServices({
    required this.database,
    required this.notifications,
    required this.auth,
  });

  final LocalDatabase database;
  final NotificationService notifications;
  final LocalAuthRepository auth;
}

/// Inisialisasi sebelum `runApp`: lokal Indonesia, lisensi font, zona waktu,
/// Hive, akun lokal, dan notifikasi. Semua data tersimpan di perangkat.
Future<AppServices> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  Intl.defaultLocale = 'id_ID';
  await initializeDateFormatting('id_ID');
  LicenseRegistry.addLicense(_fontLicense);

  await _initTimezone();

  LocalDatabase database;
  try {
    database = await openHiveDatabase();
  } catch (error) {
    // Sangat jarang (penyimpanan penuh/rusak). Aplikasi tetap terbuka dengan
    // data di memori.
    debugPrint('Hive gagal dibuka, memakai memori: $error');
    database = LocalDatabase.inMemory();
  }

  final LocalAuthRepository auth =
      await LocalAuthRepository.open(FlutterSecureKeyValueStore());

  final NotificationService notifications =
      kIsWeb ? NoopNotificationService() : LocalNotificationService();
  await notifications.initialize();

  return AppServices(
    database: database,
    notifications: notifications,
    auth: auth,
  );
}

/// Zona lokal untuk `zonedSchedule`. Fallback ke Asia/Jakarta.
Future<void> _initTimezone() async {
  tzdata.initializeTimeZones();
  String name = 'Asia/Jakarta';
  if (!kIsWeb) {
    try {
      final TimezoneInfo info = await FlutterTimezone.getLocalTimezone();
      name = info.identifier;
    } catch (error) {
      debugPrint('Zona waktu perangkat tidak terbaca: $error');
    }
  }
  try {
    tz.setLocalLocation(tz.getLocation(name));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
  }
}

Stream<LicenseEntry> _fontLicense() async* {
  final String text = await rootBundle.loadString('assets/fonts/OFL.txt');
  yield LicenseEntryWithLineBreaks(const <String>['Plus Jakarta Sans'], text);
}
