import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/session_controller.dart';
import 'local_box.dart';

/// Nama box Hive. Terpusat agar tidak ada salah ketik.
abstract final class BoxNames {
  static const String tasks = 'tasks';
  static const String habits = 'habits';
  static const String habitLogs = 'habit_logs';
  static const String focusSessions = 'focus_sessions';
  static const String deviceSettings = 'device_settings';
  static const String timerState = 'timer_state';
  static const String reminderMap = 'reminder_map';
  static const String gameScores = 'game_scores';
  static const String achievements = 'achievements';
  static const String currencyCache = 'currency_cache';
  static const String feedbackOutbox = 'feedback_outbox';
  static const String preferences = 'preferences';

  static const List<String> all = <String>[
    tasks,
    habits,
    habitLogs,
    focusSessions,
    deviceSettings,
    timerState,
    reminderMap,
    gameScores,
    achievements,
    currencyCache,
    feedbackOutbox,
    preferences,
  ];

  /// Box berisi data milik akun. Setiap akun di perangkat yang sama hanya
  /// melihat datanya sendiri (key diberi awalan ID pengguna, lihat
  /// [ScopedLocalBox]).
  static const List<String> userData = <String>[
    tasks,
    habits,
    habitLogs,
    focusSessions,
    timerState,
    reminderMap,
    achievements,
    feedbackOutbox,
    preferences,
  ];
}

/// Kumpulan box yang sudah dibuka.
class LocalDatabase {
  LocalDatabase(Map<String, LocalBox> boxes) : _boxes = boxes;

  /// Database di memori (test dan fallback bila Hive gagal dibuka).
  factory LocalDatabase.inMemory() => LocalDatabase(<String, LocalBox>{
        for (final String name in BoxNames.all) name: MemoryLocalBox(name),
      });

  final Map<String, LocalBox> _boxes;

  LocalBox box(String name) {
    final LocalBox? box = _boxes[name];
    if (box == null) {
      throw StateError('Box "$name" belum dibuka.');
    }
    return box;
  }

  LocalBox get tasks => box(BoxNames.tasks);
  LocalBox get habits => box(BoxNames.habits);
  LocalBox get habitLogs => box(BoxNames.habitLogs);
  LocalBox get focusSessions => box(BoxNames.focusSessions);
  LocalBox get deviceSettings => box(BoxNames.deviceSettings);
  LocalBox get timerState => box(BoxNames.timerState);
  LocalBox get reminderMap => box(BoxNames.reminderMap);
  LocalBox get gameScores => box(BoxNames.gameScores);
  LocalBox get achievements => box(BoxNames.achievements);
  LocalBox get currencyCache => box(BoxNames.currencyCache);
  LocalBox get feedbackOutbox => box(BoxNames.feedbackOutbox);
  LocalBox get preferences => box(BoxNames.preferences);

  /// Tampilan database untuk satu akun: box data pengguna dibatasi ke key
  /// milik [userId]; box perangkat (tema, skor game, kurs) tetap bersama.
  /// Tanpa pengguna, box data pengguna memakai ruang kosong `_guest`.
  LocalDatabase forUser(String? userId) {
    final String scope = userId ?? '_guest';
    return LocalDatabase(<String, LocalBox>{
      for (final MapEntry<String, LocalBox> e in _boxes.entries)
        e.key: BoxNames.userData.contains(e.key)
            ? ScopedLocalBox(e.value, scope)
            : e.value,
    });
  }

  /// Menghapus seluruh data akun ini (hanya pada database hasil [forUser]).
  Future<void> clearUserData() async {
    for (final String name in BoxNames.userData) {
      await box(name).clear();
    }
  }
}

/// Membatasi sebuah [LocalBox] ke key berawalan `"$scope::"`.
class ScopedLocalBox implements LocalBox {
  ScopedLocalBox(this._inner, String scope) : _prefix = '$scope::';

  final LocalBox _inner;
  final String _prefix;

  @override
  String get name => _inner.name;

  @override
  Iterable<String> get keys => _inner.keys
      .where((String k) => k.startsWith(_prefix))
      .map((String k) => k.substring(_prefix.length));

  @override
  String? getRaw(String key) => _inner.getRaw('$_prefix$key');

  @override
  Future<void> putRaw(String key, String value) =>
      _inner.putRaw('$_prefix$key', value);

  @override
  Future<void> delete(String key) => _inner.delete('$_prefix$key');

  @override
  Future<void> clear() async {
    for (final String k in _inner.keys.where((String k) => k.startsWith(_prefix)).toList()) {
      await _inner.delete(k);
    }
  }

  @override
  Stream<void> get changes => _inner.changes;
}

/// Database mentah seluruh perangkat. Diisi di `main.dart` lewat
/// `overrideWithValue` setelah Hive dibuka; bawaan (memori) untuk test.
final Provider<LocalDatabase> deviceDatabaseProvider =
    Provider<LocalDatabase>((Ref ref) => LocalDatabase.inMemory());

/// Database untuk akun yang sedang masuk. Dibangun ulang saat akun berganti
/// sehingga semua repository otomatis membaca data akun yang benar.
final Provider<LocalDatabase> localDatabaseProvider =
    Provider<LocalDatabase>((Ref ref) {
  final String? userId =
      ref.watch(sessionControllerProvider.select((s) => s.user?.id));
  return ref.watch(deviceDatabaseProvider).forUser(userId);
});
