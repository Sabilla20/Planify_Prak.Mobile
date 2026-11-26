import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../focus/presentation/pomodoro_controller.dart';
import '../../reminder/reminder_scheduler.dart';
import '../application/session_controller.dart';

/// Konfirmasi lalu keluar (S-50).
///
/// Data akun TETAP tersimpan di perangkat (aplikasi sepenuhnya lokal) dan
/// muncul lagi saat akun yang sama masuk kembali. Yang dibersihkan hanya
/// pengingat terjadwal dan notifikasi Pomodoro milik akun ini.
Future<void> confirmAndSignOut(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Keluar dari PLANIFY?',
  String message = 'Datamu tetap tersimpan di perangkat ini dan muncul lagi '
      'saat kamu masuk kembali.',
  String confirmLabel = 'Keluar',
}) async {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

  final ConfirmResult result = await showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
  );

  if (!context.mounted || result != ConfirmResult.confirm) {
    return;
  }

  // Ambil semua dependensi sebelum sesi berakhir (widget bisa dilepas).
  final ReminderScheduler reminders = ref.read(reminderSchedulerProvider);
  final NotificationService notifications =
      ref.read(notificationServiceProvider);
  final ProviderContainer container = ProviderScope.containerOf(context);

  try {
    await ref.read(sessionControllerProvider.notifier).signOut();
  } catch (error) {
    final AppFailure failure = AppFailure.from(error);
    messenger.showSnackBar(
      SnackBar(content: Text('${failure.title}. ${failure.userMessage}')),
    );
    return;
  }

  try {
    await reminders.cancelAll();
    await notifications.cancel(kPomodoroNotificationId);
    container.invalidate(pomodoroControllerProvider);
  } catch (error) {
    debugPrint('Pembersihan pengingat setelah keluar gagal: $error');
  }
}
