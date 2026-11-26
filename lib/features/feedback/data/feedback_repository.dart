import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/local_box.dart';
import '../../../core/storage/local_database.dart';
import '../../planner/data/task_repository.dart';

enum FeedbackCategory {
  kesan('Kesan'),
  saran('Saran'),
  bug('Bug'),
  lainnya('Lainnya');

  const FeedbackCategory(this.label);

  final String label;
}

abstract final class FeedbackValidator {
  static const int minLength = 10;
  static const int maxLength = 1000;

  static String? message(String? v) {
    final int n = v?.trim().length ?? 0;
    if (n == 0) {
      return 'Pesan wajib diisi.';
    }
    if (n < minLength) {
      return 'Minimal $minLength karakter.';
    }
    if (n > maxLength) {
      return 'Maksimal $maxLength karakter.';
    }
    return null;
  }
}

/// Kesan & saran (FR-046): disimpan di perangkat, per akun. `id` dibuat di
/// klien sehingga ketuk ganda tidak membuat entri dobel.
class FeedbackRepository {
  FeedbackRepository(this._box, this._userId);

  final LocalBox _box;
  final String? Function() _userId;

  static const String appVersion = '0.1.0';

  int get count => _box.keys.length;

  /// Menyimpan masukan. `true` bila berhasil tersimpan.
  Future<bool> submit({
    required String id,
    required FeedbackCategory category,
    required String message,
    int? rating,
  }) async {
    final String? user = _userId();
    if (user == null) {
      return false;
    }
    await _box.putJson(id, <String, dynamic>{
      'id': id,
      'user_id': user,
      'category': category.name,
      'rating': rating,
      'message': message.trim(),
      'app_version': appVersion,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    return true;
  }
}

final Provider<FeedbackRepository> feedbackRepositoryProvider =
    Provider<FeedbackRepository>((Ref ref) {
  return FeedbackRepository(
    ref.watch(localDatabaseProvider).feedbackOutbox,
    () => ref.read(currentUserIdProvider),
  );
});
