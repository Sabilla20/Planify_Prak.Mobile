import 'package:flutter_test/flutter_test.dart';
import 'package:projek_akhir/core/error/app_failure.dart';
import 'package:projek_akhir/core/storage/local_box.dart';
import 'package:projek_akhir/core/storage/local_database.dart';
import 'package:projek_akhir/core/storage/secure_key_value_store.dart';
import 'package:projek_akhir/features/auth/data/local_auth_repository.dart';
import 'package:projek_akhir/features/auth/domain/auth_event.dart';
import 'package:projek_akhir/features/auth/domain/auth_user.dart';

void main() {
  group('LocalAuthRepository', () {
    late InMemoryKeyValueStore store;

    setUp(() => store = InMemoryKeyValueStore());

    test('daftar → sesi aktif & password tidak disimpan mentah', () async {
      final LocalAuthRepository repo = await LocalAuthRepository.open(store);
      final SignUpOutcome outcome = await repo.signUp(
        fullName: 'Budi Santoso',
        email: ' Budi@Contoh.id ',
        password: 'rahasia123',
      );
      expect(outcome, SignUpOutcome.signedIn);
      expect(repo.currentUser?.email, 'budi@contoh.id');
      expect(repo.currentUser?.displayName, 'Budi Santoso');
      expect(store.values.values.join(), isNot(contains('rahasia123')));
    });

    test('sesi dipulihkan saat aplikasi dibuka ulang', () async {
      final LocalAuthRepository a = await LocalAuthRepository.open(store);
      await a.signUp(fullName: 'A', email: 'a@x.id', password: 'rahasia123');
      final LocalAuthRepository b = await LocalAuthRepository.open(store);
      expect(b.currentUser?.email, 'a@x.id');
    });

    test('masuk: password benar berhasil, salah ditolak', () async {
      final LocalAuthRepository repo = await LocalAuthRepository.open(store);
      await repo.signUp(fullName: 'A', email: 'a@x.id', password: 'rahasia123');
      await repo.signOut();
      expect(repo.currentUser, isNull);

      await expectLater(
        repo.signInWithPassword(email: 'a@x.id', password: 'salah12345'),
        throwsA(isA<AppFailure>()),
      );
      final AuthUser user =
          await repo.signInWithPassword(email: 'A@X.id', password: 'rahasia123');
      expect(user.email, 'a@x.id');
    });

    test('email ganda ditolak', () async {
      final LocalAuthRepository repo = await LocalAuthRepository.open(store);
      await repo.signUp(fullName: 'A', email: 'a@x.id', password: 'rahasia123');
      await expectLater(
        repo.signUp(fullName: 'B', email: 'A@x.id', password: 'rahasia456'),
        throwsA(isA<AppFailure>()),
      );
    });

    test('pemulihan password mengganti password lama', () async {
      final LocalAuthRepository repo = await LocalAuthRepository.open(store);
      await repo.signUp(fullName: 'A', email: 'a@x.id', password: 'lama12345');
      await repo.signOut();

      final Future<AuthEvent> recovery = repo.events.first;
      await repo.startPasswordRecovery('a@x.id');
      expect((await recovery).type, AuthEventType.passwordRecovery);

      await repo.updatePassword('baru12345');
      expect(repo.currentUser?.email, 'a@x.id');
      await repo.signOut();

      await expectLater(
        repo.signInWithPassword(email: 'a@x.id', password: 'lama12345'),
        throwsA(isA<AppFailure>()),
      );
      await repo.signInWithPassword(email: 'a@x.id', password: 'baru12345');
    });

    test('pemulihan untuk email yang tidak ada ditolak', () async {
      final LocalAuthRepository repo = await LocalAuthRepository.open(store);
      await expectLater(
        repo.startPasswordRecovery('tidakada@x.id'),
        throwsA(isA<AppFailure>()),
      );
    });
  });

  group('LocalDatabase.forUser', () {
    test('setiap akun hanya melihat datanya sendiri', () async {
      final LocalDatabase device = LocalDatabase.inMemory();
      final LocalDatabase a = device.forUser('user-a');
      final LocalDatabase b = device.forUser('user-b');

      await a.tasks.putJson('t1', <String, dynamic>{'title': 'Tugas A'});
      await b.tasks.putJson('t2', <String, dynamic>{'title': 'Tugas B'});

      expect(a.tasks.keys, <String>['t1']);
      expect(b.tasks.keys, <String>['t2']);
      expect(b.tasks.getJson('t1'), isNull);

      await a.clearUserData();
      expect(a.tasks.keys, isEmpty);
      expect(b.tasks.keys, <String>['t2']);
    });

    test('box perangkat tetap bersama', () async {
      final LocalDatabase device = LocalDatabase.inMemory();
      await device.forUser('user-a').deviceSettings.putRaw('theme_mode', 'dark');
      expect(device.forUser('user-b').deviceSettings.getRaw('theme_mode'), 'dark');
    });
  });
}
