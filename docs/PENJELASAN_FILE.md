# Penjelasan File Proyek PLANIFY

Dokumen ini menjelaskan setiap file di proyek: **fungsinya** dan **cara memakainya**.
PLANIFY adalah aplikasi Flutter yang berjalan sepenuhnya lokal (tanpa server).
Semua data disimpan di perangkat memakai Hive dan penyimpanan aman (secure storage).

## Daftar isi

1. [Gambaran arsitektur](#1-gambaran-arsitektur)
2. [Menjalankan aplikasi](#2-menjalankan-aplikasi)
3. [File di root proyek](#3-file-di-root-proyek)
4. [`lib/` — titik masuk](#4-lib--titik-masuk)
5. [`lib/app/` — kerangka aplikasi](#5-libapp--kerangka-aplikasi)
6. [`lib/core/` — fondasi bersama](#6-libcore--fondasi-bersama)
7. [`lib/theme/` — tampilan](#7-libtheme--tampilan)
8. [`lib/features/` — fitur](#8-libfeatures--fitur)
9. [`test/` — pengujian](#9-test--pengujian)
10. [Folder platform dan aset](#10-folder-platform-dan-aset)
11. [Resep: menambah fitur baru](#11-resep-menambah-fitur-baru)

---

## 1. Gambaran arsitektur

Setiap fitur di `lib/features/<nama_fitur>/` dibagi menjadi tiga lapisan:

| Lapisan | Isi | Contoh |
|---|---|---|
| `domain/` | Model data dan logika murni. Tidak memakai Flutter, Hive, atau jaringan, jadi mudah diuji. | `task.dart`, `streak_calculator.dart` |
| `data/` | Repository: membaca dan menulis data (Hive, sensor, API). | `task_repository.dart` |
| `presentation/` | Halaman, widget, dan controller (state) untuk UI. | `planner_page.dart` |

Alur data umumnya seperti ini:

```
Halaman (Widget)
   │  ref.watch(...Provider)        ← membaca data, otomatis rebuild saat data berubah
   │  ref.read(...Provider).aksi()  ← menjalankan aksi (simpan, hapus)
   ▼
Controller / Repository  (Riverpod Provider)
   ▼
EntityStore / LocalBox   (Hive, disimpan per akun)
```

Library utama:

- **Riverpod** (`flutter_riverpod`): manajemen state dan dependency injection. Semua yang
  berakhiran `Provider` dibaca lewat `ref.watch(...)` atau `ref.read(...)`.
- **go_router**: navigasi antar halaman (`context.go(...)`, `context.push(...)`).
- **Hive**: database lokal key-value. Setiap record disimpan sebagai string JSON.
- **flutter_secure_storage**: menyimpan akun dan sesi secara terenkripsi.

---

## 2. Menjalankan aplikasi

```bash
flutter pub get        # unduh dependensi
flutter run            # jalankan di HP/emulator (atau tekan F5 di VS Code)
flutter test           # jalankan semua test
flutter analyze        # cek error dan warning
flutter build apk      # buat APK release
```

Tidak ada konfigurasi tambahan. Satu-satunya nilai opsional adalah API key Geoapify untuk
fitur "Tempat Produktif":

```bash
flutter run --dart-define=GEOAPIFY_API_KEY=isi_key_kamu
```

Tanpa key ini, fitur tersebut tetap bisa membuka pencarian di Google Maps.

---

## 3. File di root proyek

| File | Fungsi | Cara pakai |
|---|---|---|
| `pubspec.yaml` | Daftar dependensi, aset (logo, lisensi font), dan font Plus Jakarta Sans. | Tambah paket di bagian `dependencies:`, lalu jalankan `flutter pub get`. Aset baru didaftarkan di `flutter: assets:`. |
| `pubspec.lock` | Versi persis setiap paket. Dibuat otomatis. | Jangan diedit manual. |
| `analysis_options.yaml` | Aturan lint untuk `flutter analyze`. | Ubah bagian `linter: rules:` untuk menyalakan atau mematikan aturan. |
| `README.md` | Readme bawaan Flutter. | Bisa diganti dengan deskripsi proyek. |
| `.gitignore` | Daftar file yang tidak ikut ke git (`build/`, `.dart_tool/`, dll). | — |
| `projek_akhir.iml`, `.idea/` | Konfigurasi Android Studio / IntelliJ. | Dibuat otomatis oleh IDE. |
| `.metadata` | Metadata versi Flutter proyek. | Dibuat otomatis. |

---

## 4. `lib/` — titik masuk

### `lib/main.dart`
**Fungsi:** titik awal aplikasi. Memanggil `bootstrap()`, lalu menjalankan `PlanifyApp` di dalam
`ProviderScope`. Layanan nyata dimasukkan lewat `overrides`: database Hive, akun lokal,
notifikasi, konektivitas, dan sensor.

**Cara pakai:** jika menambah layanan yang harus dibuka sebelum aplikasi tampil, buka layanan
itu di `bootstrap.dart`, lalu tambahkan `xxxProvider.overrideWithValue(...)` di sini.

### `lib/bootstrap.dart`
**Fungsi:** menyiapkan semua hal sebelum `runApp`:
format tanggal Indonesia (`id_ID`), lisensi font, zona waktu perangkat, membuka semua box Hive,
membaca akun lokal (`LocalAuthRepository.open`), dan menyiapkan notifikasi.
Hasilnya dikembalikan sebagai `AppServices`.

**Cara pakai:** dipanggil sekali di `main()`. Kalau Hive gagal dibuka, aplikasi tetap jalan
dengan database di memori.

---

## 5. `lib/app/` — kerangka aplikasi

### `lib/app/app.dart`
**Fungsi:** widget akar `PlanifyApp`. Isinya: `MaterialApp.router`, tema terang/gelap,
bahasa Indonesia, dan penanganan ketukan notifikasi (membuka detail tugas atau halaman Focus).
Saat akun mulai aktif (login, daftar, atau aplikasi dibuka ulang), file ini menjadwalkan ulang
pengingat tugas milik akun itu dan memakai tema yang tersimpan di akunnya.

**Cara pakai:** tidak dipanggil langsung; sudah dijalankan oleh `main.dart`.

### `lib/app/launch_animation_controller.dart`
**Fungsi:** menandai apakah animasi pembuka (splash) sudah selesai, supaya animasi hanya
muncul sekali per peluncuran aplikasi.

**Cara pakai:** dibaca oleh router dan `SplashPage`. Tidak perlu diubah.

### `lib/app/theme_mode_controller.dart`
**Fungsi:** menyimpan mode tema aktif (terang, gelap, atau mengikuti sistem).
Nilainya disimpan di perangkat sehingga langsung berlaku saat aplikasi dibuka.

**Cara pakai:**
```dart
final ThemeMode mode = ref.watch(themeModeProvider);   // baca
ref.read(themeModeProvider.notifier).setMode(ThemeMode.dark); // ubah
```

### `lib/app/router/routes.dart`
**Fungsi:** daftar konstanta path semua halaman (`AppRoutes.home`, `AppRoutes.planner`, dll),
dan `publicRoutes`, yaitu halaman yang boleh dibuka tanpa login.

**Cara pakai:** selalu pakai konstanta ini, jangan menulis path manual:
```dart
context.go(AppRoutes.planner);                 // pindah tab
context.push(AppRoutes.taskDetail(task.id));   // buka halaman detail
```

### `lib/app/router/app_router.dart`
**Fungsi:** konfigurasi `GoRouter`: memetakan setiap path ke halamannya, membungkus lima tab
utama dengan `MainShell`, dan memasang guard login. Galeri komponen hanya ada di mode debug.

**Cara pakai:** untuk menambah halaman, tambahkan path di `routes.dart`, lalu tambahkan
`GoRoute(path: ..., builder: ...)` di file ini.

### `lib/app/router/auth_redirect.dart`
**Fungsi:** fungsi murni yang menentukan ke mana pengguna dialihkan:
belum siap → `/splash`; belum login → `/login`; mode pemulihan password → `/reset-password`;
terkunci → `/lock`; sudah login tapi membuka halaman auth → `/home`.

**Cara pakai:** dipanggil otomatis oleh router setiap kali status sesi berubah.

### `lib/app/router/not_found_page.dart`
**Fungsi:** halaman "tidak ditemukan" untuk path yang tidak dikenal.

### `lib/app/shell/main_shell.dart`
**Fungsi:** kerangka dengan bottom navigation lima tab (Home, Planner, Focus, AI, Profile).
Juga mengatur tombol back: di tab lain kembali ke Home, dan di Home harus ditekan dua kali untuk keluar.

### `lib/app/dev/component_gallery_page.dart`
**Fungsi:** galeri semua komponen UI (tombol, banner, progres, dll) untuk dicek di mode terang
dan gelap. Hanya ada di mode debug.

**Cara pakai:** Profile → "Galeri komponen" (hanya muncul saat `flutter run` mode debug).

---

## 6. `lib/core/` — fondasi bersama

Kode di `core/` dipakai oleh banyak fitur.

### `lib/core/error/app_failure.dart`
**Fungsi:** `AppFailure`, satu-satunya jenis error yang ditampilkan ke pengguna. Punya `kind`
(network, unauthorized, validation, notFound, external, unknown), judul, dan pesan yang ramah.

**Cara pakai:**
```dart
throw const AppFailure(AppFailureKind.validation, message: 'Judul wajib diisi.');

// Mengubah error apa pun menjadi AppFailure untuk ditampilkan:
final AppFailure f = AppFailure.from(error);
Text('${f.title}. ${f.userMessage}');
```

### `lib/core/network/connectivity_source.dart`
**Fungsi:** memberi tahu apakah perangkat punya koneksi jaringan (memakai `connectivity_plus`).
Dipakai oleh fitur yang butuh internet (kurs, peta).

**Cara pakai:** `await ref.read(connectivityProvider).isOnline()`.
Di test, pakai `AlwaysOnlineConnectivity`.

### `lib/core/notifications/notification_service.dart`
**Fungsi:** pembungkus `flutter_local_notifications`: meminta izin, menjadwalkan notifikasi
pada jam tertentu (pengingat tugas, Pomodoro selesai), membatalkan notifikasi, dan meneruskan
ketukan notifikasi ke aplikasi. `NoopNotificationService` dipakai di Web dan test.

**Cara pakai:** biasanya tidak dipanggil langsung. Pakai `ReminderScheduler` untuk pengingat
tugas, atau `PomodoroController` untuk timer.

### `lib/core/sensors/motion_source.dart`
**Fungsi:** pembungkus sensor accelerometer dan gyroscope (`sensors_plus`). Dipakai oleh Focus
Otomatis dan Balance Game. `NoMotionSource` dipakai untuk test dan Web.

**Cara pakai:** `ref.read(motionSourceProvider).accelerometer()` mengembalikan `Stream<MotionSample>`.
Selalu batalkan subscription saat halaman ditutup.

### `lib/core/storage/local_box.dart`
**Fungsi:** interface `LocalBox` (penyimpanan key → string JSON) dan helper `getJson`, `putJson`,
dan `allJson`. `MemoryLocalBox` adalah versi di memori untuk test.

**Cara pakai:**
```dart
await box.putJson('id-1', {'title': 'Belajar'});
final Map<String, dynamic>? data = box.getJson('id-1');
```

### `lib/core/storage/hive_local_box.dart`
**Fungsi:** implementasi `LocalBox` di atas Hive, dan `openHiveDatabase()` yang membuka semua
box saat aplikasi mulai.

### `lib/core/storage/local_database.dart`
**Fungsi:** kumpulan semua box Hive (`tasks`, `habits`, `focus_sessions`, dll), plus
**pemisahan data per akun**. `ScopedLocalBox` memberi awalan `userId::` pada setiap key,
sehingga setiap akun di HP yang sama hanya melihat datanya sendiri. Box perangkat
(`device_settings`, `game_scores`, `currency_cache`) tetap dipakai bersama.

| Provider | Isi |
|---|---|
| `deviceDatabaseProvider` | Database mentah seluruh perangkat (diisi di `main.dart`). |
| `localDatabaseProvider` | Database untuk akun yang sedang login. Dibangun ulang otomatis saat akun berganti. |

**Cara pakai:** di repository, selalu pakai `localDatabaseProvider`:
```dart
final LocalBox box = ref.watch(localDatabaseProvider).tasks;
```
Untuk menambah box baru: tambahkan namanya di `BoxNames` dan `BoxNames.all`. Jika isinya data
milik akun, tambahkan juga ke `BoxNames.userData`.

### `lib/core/storage/secure_key_value_store.dart`
**Fungsi:** penyimpanan kecil yang terenkripsi (Android Keystore / iOS Keychain) untuk akun,
sesi, dan kredensial biometrik. `InMemoryKeyValueStore` dipakai untuk test.
`SecureKeys` berisi nama-nama kunci yang dipakai.

**Cara pakai:** `await store.write(key, value)`, `await store.read(key)`, `await store.delete(key)`.

### `lib/core/sync/sync_entity.dart`
**Fungsi:** dasar penyimpanan record (tugas, habit, sesi fokus, preferensi):
- `SyncEntity`: interface yang wajib dimiliki setiap model (punya `localKey`, `toRow()`, dll).
- `EntityStore<T>`: membaca dan menulis satu jenis model ke box Hive. Method-nya: `get`, `all`,
  `watch` (stream yang otomatis update), `saveLocal`, dan `put`.

> Nama "sync" adalah sisa dari versi yang dulu memakai server. Sekarang kelas ini hanya
> menyimpan data secara lokal. Field `sync_status` dan `version` di dalam record tidak dipakai
> lagi, tapi tidak mengganggu.

**Cara pakai:**
```dart
final EntityStore<Task> store = EntityStore<Task>(box, Task.spec, Task.fromJson);
await store.saveLocal(task);              // simpan
final List<Task> semua = store.all();     // baca semua (tanpa yang dihapus)
store.watch();                            // Stream<List<Task>> untuk UI
```

### `lib/core/sync/local_change_signal.dart`
**Fungsi:** sinyal "ada data yang berubah", dipanggil repository setelah menyimpan.
Dulu dipakai untuk memicu sinkron ke server; sekarang tidak ada yang mendengarkannya.

### `lib/core/utils/app_date_format.dart`
**Fungsi:** format tanggal dan jam dalam bahasa Indonesia, misalnya "Selasa, 20 Okt 2026" dan "14.30".

**Cara pakai:** `AppDateFormat.fullDate(now)`, `AppDateFormat.time(dt)`, `AppDateFormat.shortDate(dt)`.

### `lib/core/utils/date_only.dart`
**Fungsi:**
- `DateOnly`: tanggal tanpa jam, disimpan sebagai `yyyy-MM-dd` supaya tidak bergeser karena zona waktu.
- `TimeOfDayMinutes`: mengubah menit sejak 00:00 ke format `HH:mm:ss` dan sebaliknya.
- `Ids`: membuat UUID baru.
- `parseTimestamp`: membaca tanggal dari JSON dengan aman.

**Cara pakai:** `DateOnly.format(date)`, `DateOnly.parse('2026-11-26')`, `Ids.newId()`
dan `TimeOfDayMinutes.label(menit)`.

### `lib/core/widgets/` — komponen UI siap pakai

| File | Komponen | Cara pakai singkat |
|---|---|---|
| `app_button.dart` | `AppButton`: tombol standar (primary, tonal, outline, text, destructive). Saat `isLoading`, tombol menampilkan spinner dan tidak bisa diketuk dua kali. | `AppButton(label: 'Simpan', isLoading: loading, onPressed: _save)` |
| `app_text_field.dart` | `AppTextField`: input berlabel dengan pesan error, helper, dan penghitung karakter. Validasi dijalankan saat field ditinggalkan atau saat form disubmit. | `AppTextField(label: 'Judul', controller: c, validator: TaskValidator.title)` |
| `password_field.dart` | `PasswordField`: input password dengan tombol tampilkan/sembunyikan. | `PasswordField(label: 'Password', controller: c)` |
| `app_progress.dart` | `AppProgressRing` (lingkaran progres), `AppLinearProgress` (bar), `WeeklyBars` (grafik 7 hari). | `AppProgressRing(value: 0.6)` |
| `async_view.dart` | `AsyncView`: menampilkan loading, error, kosong, atau konten dari `AsyncValue` Riverpod. | `AsyncView(value: ref.watch(tasksProvider), builder: (ctx, data) => ...)` |
| `confirm_dialog.dart` | `showConfirmDialog`: dialog konfirmasi yang mengembalikan `ConfirmResult`. | `if (await showConfirmDialog(context, title: 'Hapus?', message: '...', confirmLabel: 'Hapus') == ConfirmResult.confirm) {...}` |
| `empty_state.dart` | `EmptyState`: ikon, judul, pesan, dan tombol aksi saat data kosong. | `EmptyState(icon: Icons.inbox, title: 'Belum ada tugas', message: '...')` |
| `error_state.dart` | `ErrorState`: pesan error ramah dengan tombol "Coba lagi". | `ErrorState(failure: f, onRetry: _load)` |
| `loading_indicator.dart` | `LoadingIndicator` (spinner yang muncul setelah jeda singkat agar tidak berkedip) dan `SkeletonBox` (placeholder berdenyut). | `const LoadingIndicator()` |
| `page_container.dart` | `PageContainer`: membatasi lebar konten maksimal 720 dp dengan margin 16 dp. | Bungkus isi halaman: `PageContainer(child: ...)` |
| `planify_logo.dart` | `PlanifyLogo` (ikon + tulisan), `PlanifyMark` (ikon saja), `PlanifyBrand` (warna merek). Logo digambar sebagai vektor, jadi tajam di semua ukuran dan menyesuaikan dark mode. | `const PlanifyLogo(width: 200)`, `const PlanifyMark(size: 48)` |
| `priority_badge.dart` | `PriorityBadge`: label prioritas berwarna (Tinggi/Sedang/Rendah). | `PriorityBadge(priority: task.priority)` |
| `quick_action_tile.dart` | `QuickActionTile`: tile ikon + label untuk "Akses cepat" di Home. | Lihat `_QuickActions` di `home_page.dart`. |
| `section_header.dart` | `SectionHeader`: judul bagian dengan aksi opsional di kanan. | `SectionHeader(title: 'Hari ini', actionLabel: 'Semua', onAction: ...)` |
| `settings_tile.dart` | `SettingsTile.navigation` (baris menu) dan `SettingsTile.toggle` (baris dengan switch). | `SettingsTile.toggle(icon: ..., title: 'Notifikasi', value: on, onChanged: ...)` |
| `status_banner.dart` | `StatusBanner`: banner info, sukses, peringatan, error, atau offline. | `StatusBanner(type: StatusBannerType.info, message: '...')` |
| `stage_placeholder.dart` | `StagePlaceholderPage`: halaman sementara dari tahap pengembangan awal. Saat ini tidak dipakai di mana pun. | Boleh dihapus. |

---

## 7. `lib/theme/` — tampilan

| File | Fungsi | Cara pakai |
|---|---|---|
| `app_colors.dart` | `AppPalette` berisi semua kode warna (terang dan gelap). `AppColors` berisi warna tambahan di luar `ColorScheme` (success, warning, textSecondary, dll). | Di widget, jangan tulis kode HEX langsung. Pakai `Theme.of(context).colorScheme.primary` atau `context.appColors.textSecondary`. |
| `app_theme.dart` | `AppTheme.light()` dan `AppTheme.dark()` (Material 3), serta `AppTypography` (font Plus Jakarta Sans dan ukuran teks). | Sudah dipasang di `app.dart`. Pakai gaya teks lewat `Theme.of(context).textTheme.titleMedium`. |
| `app_tokens.dart` | Ukuran baku: `AppSpacing` (jarak, kelipatan 4), `AppRadius` (sudut), `AppSizes`, dan `AppDurations` (durasi animasi). | `SizedBox(height: AppSpacing.md)`, `BorderRadius.circular(AppRadius.md)` |

---

## 8. `lib/features/` — fitur

### 8.1 `auth/` — akun dan login

Cara kerja singkat: akun disimpan di secure storage HP. Password **tidak** disimpan apa adanya;
yang disimpan hanya hash PBKDF2-SHA256 dengan salt acak. Setelah login, ID akun disimpan
sebagai sesi sehingga aplikasi langsung terbuka saat dijalankan lagi.

#### Domain

| File | Fungsi |
|---|---|
| `domain/auth_repository.dart` | Interface `AuthRepository`: `signInWithPassword`, `signUp`, `startPasswordRecovery`, `updatePassword`, `updateDisplayName`, `signOut`, `currentUser`, dan `events`. |
| `domain/auth_user.dart` | Model `AuthUser` (id, email, displayName). `shortName` dipakai untuk sapaan. |
| `domain/auth_event.dart` | Jenis peristiwa auth (`signedIn`, `signedOut`, `passwordRecovery`, `userUpdated`, ...) dan `SignUpOutcome`. |
| `domain/auth_validators.dart` | Validasi form: email, nama, dan password (minimal 8 karakter, ada huruf dan angka). Contoh: `validator: AuthValidators.email`. |

#### Data

| File | Fungsi | Cara pakai |
|---|---|---|
| `data/local_auth_repository.dart` | Implementasi `AuthRepository` yang sepenuhnya lokal: daftar, login (cek hash), ganti password, ganti nama, keluar. Hashing dijalankan di isolate (`compute`) supaya UI tidak macet. | Dibuka sekali di `bootstrap.dart` dengan `LocalAuthRepository.open(store)`. Di tempat lain, akses lewat `ref.read(authRepositoryProvider)`. |
| `data/biometric_authenticator.dart` | Verifikasi sidik jari, wajah, atau PIN/pola HP (`local_auth`). Mengembalikan `BiometricOutcome` (success, cancelled, lockedOut, ...). | `await ref.read(biometricAuthenticatorProvider).authenticate(reason: '...')` |

#### Application (state)

| File | Fungsi | Cara pakai |
|---|---|---|
| `application/auth_providers.dart` | Kumpulan provider: `authRepositoryProvider`, `secureStoreProvider`, `biometricAuthenticatorProvider`, `clockProvider`, dan info biometrik untuk halaman login. | `ref.read(authRepositoryProvider)` |
| `application/session_state.dart` | `SessionState`: fase sesi (initializing, unauthenticated, authenticated, passwordRecovery), user aktif, dan status biometrik. | Dibaca lewat `sessionControllerProvider`. |
| `application/session_controller.dart` | **Sumber kebenaran status login.** Mendengarkan event dari repository, lalu mengatur keluar, aktif/nonaktif login biometrik, dan penyelesaian pemulihan password. | `ref.watch(sessionControllerProvider).user` untuk user aktif. `ref.read(sessionControllerProvider.notifier).signOut()` untuk keluar. |
| `application/auth_action_controller.dart` | Aksi tombol di form auth: `signIn`, `signInWithBiometric`, `signUp`, `sendPasswordReset` (verifikasi perangkat lalu mode pemulihan), dan `updatePassword`. Juga mengelola status loading dan error. | `await ref.read(authActionProvider.notifier).signIn(email: e, password: p)` |

#### Presentation (halaman)

| File | Halaman | Cara membuka |
|---|---|---|
| `presentation/splash_page.dart` | Layar pembuka dengan logo dan animasi saat aplikasi mulai. | Otomatis. |
| `presentation/login_page.dart` | Masuk dengan email dan password, atau dengan biometrik jika sudah diaktifkan. | Otomatis saat belum login. |
| `presentation/register_page.dart` | Daftar akun baru. Setelah berhasil, langsung masuk ke Home. | Login → "Daftar". |
| `presentation/forgot_password_page.dart` | Lupa password: isi email → verifikasi sidik jari/kunci layar → halaman password baru. | Login → "Lupa password?". |
| `presentation/reset_password_page.dart` | Membuat password baru. Hanya bisa dibuka lewat alur lupa password. | Otomatis setelah verifikasi. |
| `presentation/lock_page.dart` | Layar kunci biometrik. | Otomatis jika kunci aktif. |
| `presentation/sign_out_flow.dart` | Fungsi `confirmAndSignOut`: dialog konfirmasi, keluar, lalu membatalkan pengingat. **Data tidak dihapus.** | `confirmAndSignOut(context, ref)` (dipakai di Profile). |
| `presentation/app_lifecycle_lock_observer.dart` | Memberi tahu `SessionController` saat aplikasi masuk atau keluar dari background. | Sudah dipasang di `app.dart`. |
| `presentation/widgets/auth_layout.dart` | `AuthLayout` (kerangka halaman auth), `AuthHeader` (logo dan judul), `AuthSecurityNote`. | Dipakai oleh semua halaman auth. |
| `presentation/widgets/auth_failure_banner.dart` | Banner error di atas form auth. | `AuthFailureBanner(failure: action.failure)` |

---

### 8.2 `planner/` — tugas

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/task.dart` | Model `Task` (judul, deskripsi, tanggal dan jam tenggat, kategori, prioritas, selesai, pengingat, sumber). `TaskCategory`: Kuliah, Pekerjaan, Pribadi, Lainnya. `TaskSource`: manual, AI, atau berbasis aturan. | `Task.fromJson(json)`, `task.copyWith(isCompleted: true)` |
| `domain/task_priority.dart` | Enum `TaskPriority`: low (1), medium (2), high (3), beserta label Indonesia. | `TaskPriority.high.label` → "Tinggi" |
| `domain/task_validator.dart` | Aturan validasi form tugas dan `ReminderOption` (misalnya "30 menit sebelum"). | `validator: TaskValidator.title` |
| `domain/task_filter.dart` | `TaskFilter` (status, kategori, prioritas, pencarian), `sortTasks`, dan `DaySummary` (ringkasan hari ini untuk Home). | `filter.apply(tasks, DateTime.now())`, `filter.matches(task, now)` |
| `data/task_repository.dart` | `TaskRepository`: `create`, `update`, `toggle`, `delete` (soft delete), `all`, `byId`. Juga mengatur pengingat setiap kali tugas disimpan. `tasksProvider` adalah stream semua tugas. `currentUserIdProvider` berisi ID akun yang login. | `await ref.read(taskRepositoryProvider).create(draft)`, `ref.watch(tasksProvider)` |
| `presentation/planner_controller.dart` | State tampilan Planner (mode per hari atau semua, tanggal terpilih, filter), `buildSections` (mengelompokkan tugas), dan `toggleTaskWithUndo` (centang dengan tombol "Urungkan"). | Dipakai oleh `planner_page.dart`. |
| `presentation/planner_page.dart` | Tab **Planner**: strip minggu, kalender, pencarian, filter, dan daftar tugas. | Tab Planner. |
| `presentation/task_form_page.dart` | Form tambah/edit tugas. | Planner → tombol "+ Tugas", atau Detail → Edit. |
| `presentation/task_detail_page.dart` | Detail tugas: tandai selesai, edit, hapus, mulai fokus. | Ketuk kartu tugas. |
| `presentation/widgets/task_card.dart` | `TaskCard`: kartu tugas dengan checkbox, prioritas, tenggat, dan pengingat. | `TaskCard(task: t, onTap: ..., onToggle: ...)` |
| `presentation/widgets/planner_calendar.dart` | `WeekStrip` (7 hari) dan `showMonthCalendarSheet` (kalender bulanan). | `final DateTime? d = await showMonthCalendarSheet(context, initial: hari, hasTasks: (d) => ...)` |
| `presentation/widgets/task_filter_sheet.dart` | Lembar bawah untuk filter dan urutan. | `final TaskFilter? f = await showTaskFilterSheet(context, current)` |

### 8.3 `reminder/` — pengingat

| File | Fungsi | Cara pakai |
|---|---|---|
| `reminder_scheduler.dart` | Penghubung tugas dan notifikasi. `syncTask` menjadwalkan atau membatalkan pengingat satu tugas. `reconcile` mencocokkan ulang semua tugas saat aplikasi dibuka. `cancelAll` membatalkan semua pengingat. | Dipanggil otomatis oleh `TaskRepository` dan `app.dart`. |

### 8.4 `home/` — beranda

| File | Fungsi |
|---|---|
| `presentation/home_page.dart` | Tab **Home**: sapaan, progres tugas hari ini, tugas berikutnya, ringkasan habit dan fokus, serta "Akses cepat" ke Kebiasaan, Tempat, Kurs, Zona waktu, Balance game, dan Hash-chain. |

### 8.5 `focus/` — Pomodoro

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/pomodoro_engine.dart` | Logika timer murni: `PomodoroSettings` (25/5/15 menit, istirahat panjang setiap 4 sesi), `TimerState`, dan perhitungan sisa waktu dari jam dinding (tetap akurat walau aplikasi ditutup). | Dipakai oleh `PomodoroController`. |
| `domain/focus_session.dart` | Model `FocusSession` (mode, durasi rencana dan aktual, selesai atau dibatalkan) dan `FocusStats`. | — |
| `data/focus_repository.dart` | Menyimpan riwayat sesi, pengaturan, dan status timer. `focusStatsProvider` berisi statistik hari ini dan minggu ini. | `ref.watch(focusStatsProvider)` |
| `presentation/pomodoro_controller.dart` | Controller timer: mulai, jeda, lanjut, reset, dan lewati. Juga menjadwalkan notifikasi "sesi selesai". Timer tetap berjalan saat pindah tab. | `ref.read(pomodoroControllerProvider.notifier).start()`, `.pause()`, `.resume()`, `.reset()`, `.skip()` |
| `presentation/focus_page.dart` | Tab **Focus**: dial timer, pilihan mode, pilih tugas, kontrol, serta kartu Focus Otomatis, Habit, dan Game. | Tab Focus. |
| `presentation/focus_history_page.dart` | Riwayat dan statistik sesi fokus. | Focus → ikon riwayat. |
| `presentation/widgets/pomodoro_settings_sheet.dart` | Lembar pengaturan durasi Pomodoro (hanya saat timer berhenti). | Focus → ikon pengaturan. |

### 8.6 `auto_focus/` — Focus Otomatis

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/face_down_detector.dart` | Mendeteksi HP diletakkan telungkup dan diam lewat accelerometer (logika murni). `FaceDownConfig` berisi ambang batasnya. | — |
| `presentation/auto_focus_controller.dart` | Membaca sensor hanya jika fitur aktif, halaman Focus terbuka, dan timer diam. Jika HP telungkup, aplikasi **menawarkan** sesi fokus; sesi tidak dimulai otomatis. | Aktifkan di Pengaturan → "Focus Otomatis". |

### 8.7 `habit/` — kebiasaan

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/habit.dart` | Model `Habit` (nama, hari target, warna, ikon) dan `HabitLog` (catatan selesai per tanggal). | — |
| `domain/streak_calculator.dart` | Menghitung streak dan progres. Hanya hari target yang dihitung, dan hari ini yang belum dicentang tidak memutus streak. | `StreakCalculator.current(...)`, `.best(...)`, `.completionRate(...)` |
| `data/habit_repository.dart` | Membuat, mengubah, menghapus habit, serta mencentang hari (boleh susulan maksimal 7 hari). `habitProgressProvider` berisi progres semua habit hari ini. | `ref.watch(habitProgressProvider)` |
| `presentation/habits_page.dart` | Daftar habit dengan centang harian dan statistik. | Home → Kebiasaan. |
| `presentation/habit_form_page.dart` | Form buat/ubah habit. | Kebiasaan → "+". |
| `presentation/habit_detail_page.dart` | Statistik dan riwayat 5 minggu; hari yang sudah lewat bisa dicentang susulan. | Ketuk sebuah habit. |

### 8.8 `hash_chain/` — Habit Record

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/hash_chain.dart` | Simulasi hash chain lokal (bukan blockchain publik). `Block` menyimpan data dan hash blok sebelumnya; `HashChain.validate` mendeteksi data yang diubah. | — |
| `data/achievement_repository.dart` | Menyimpan rantai blok pencapaian (tugas selesai, habit, sesi fokus) di Hive dan memvalidasi integritasnya. | `ref.watch(achievementChainProvider)` |
| `presentation/hash_chain_page.dart` | Halaman Habit Record: ringkasan konsistensi, kalender 7 hari, daftar blok, dan status integritas. | Home → Hash-chain. |

### 8.9 `ai_assistant/` — penyusun jadwal

Tanpa server, usulan jadwal dibuat oleh `RuleBasedScheduler` di HP dan diberi label
"berbasis aturan (bukan AI)".

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/schedule_models.dart` | Model permintaan dan hasil: `ScheduleActivity` (kegiatan), `TimeWindow` (waktu kosong), `ScheduleSuggestion`, `ScheduledItem`. | — |
| `domain/rule_based_scheduler.dart` | Penyusun jadwal berbasis aturan: urutkan berdasarkan tenggat, lalu prioritas, lalu durasi, kemudian isi slot paling awal yang muat. | `RuleBasedScheduler.schedule(request, now: DateTime.now())` |
| `domain/schedule_validator.dart` | Validasi permintaan (maksimal 20 kegiatan, durasi 5–480 menit) dan pemeriksaan usulan (tidak tumpang tindih, tidak lewat tenggat). | — |
| `data/ai_repository.dart` | `AiRepository.suggest`: memakai layanan AI jika ada, kalau tidak memakai aturan. `aiScheduleServiceProvider` saat ini bernilai `null` (mode lokal). | Untuk memasang AI sungguhan nanti, implementasikan `AiScheduleService` dan kembalikan dari provider tersebut. |
| `presentation/ai_controller.dart` | State halaman: daftar kegiatan, waktu kosong, pesan percakapan, usulan, dan penyimpanan usulan ke Planner. | — |
| `presentation/ai_assistant_page.dart` | Tab **AI**: tambah kegiatan (atau ambil dari tugas), atur waktu kosong, tekan "Susun usulan". | Tab AI. |
| `presentation/ai_review_page.dart` | Tinjau usulan, pilih yang disetujui, lalu "Simpan" ke Planner. Tidak ada yang berubah sebelum tombol Simpan ditekan. | Otomatis setelah usulan dibuat. |
| `presentation/widgets/ai_editors.dart` | Lembar ubah kegiatan (`showActivitySheet`) dan rentang waktu (`showWindowSheet`). | — |

### 8.10 `balance_game/` — Balance Focus Game

| File | Fungsi |
|---|---|
| `domain/balance_physics.dart` | Fisika bola dari gyroscope, kalibrasi titik nol (`GyroCalibrator`), tingkat sensitivitas, dan kondisi menang/kalah. |
| `presentation/balance_game_page.dart` | Halaman game: cek sensor → kalibrasi → main → hasil. Skor tertinggi disimpan. Sensor dimatikan saat halaman ditinggalkan. Dibuka dari Home → Balance game. |

### 8.11 `currency/` — Budget Helper (kurs dan anggaran)

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/currency.dart` | Enum `Currency` (IDR, USD, MYR, SGD), `RateSnapshot`, dan `CurrencyConverter`. | `CurrencyConverter.convert(...)` (lihat file) |
| `domain/budget_item.dart` | Model anggaran kegiatan. | — |
| `data/currency_repository.dart` | Mengambil kurs dari Frankfurter API (tanpa API key) dan menyimpannya sebagai cache. Saat offline, kurs terakhir dipakai. | `ref.watch(currencyRepositoryProvider)` |
| `data/budget_repository.dart` | Menyimpan daftar anggaran di Hive. | `ref.watch(budgetsProvider)` |
| `presentation/currency_page.dart` | Halaman konversi mata uang dan daftar anggaran. | Home → Kurs. Butuh internet untuk kurs terbaru. |

### 8.12 `navigator/` — Tempat Produktif

| File | Fungsi | Cara pakai |
|---|---|---|
| `domain/place.dart` | Model `Place` (perpustakaan, kafe, coworking), perhitungan jarak (haversine), dan parser respons Geoapify/Overpass. | — |
| `data/navigator_services.dart` | Mengambil lokasi HP (`geolocator`), mencari tempat di Geoapify, dan membuka Google Maps. | Butuh `--dart-define=GEOAPIFY_API_KEY=...`. Tanpa key, gunakan tombol "Buka di Google Maps". |
| `presentation/places_page.dart` | Halaman: minta lokasi → cari → peta (`flutter_map`) → rute. | Home → Tempat. |

### 8.13 `timezone_converter/` — Time Zone Planner

| File | Fungsi |
|---|---|
| `domain/tz_converter.dart` | Konversi waktu antara WIB, WITA, WIT, dan London memakai basis data IANA (bekerja offline), termasuk deteksi masalah DST. |
| `presentation/timezone_page.dart` | Halaman konversi zona waktu; hasilnya bisa dijadikan agenda baru di Planner. Dibuka dari Home → Zona waktu. |

### 8.14 `profile/` — profil dan pengaturan

| File | Fungsi | Cara pakai |
|---|---|---|
| `data/preferences_repository.dart` | `UserPreferences` (tema dan pengingat bawaan per akun) dan `PreferencesRepository` (simpan tema perangkat dan preferensi akun). | `ref.read(preferencesRepositoryProvider).save(themeMode: ThemeMode.dark)` |
| `presentation/profile_page.dart` | Tab **Profile**: kartu akun (ubah nama), menu Alat, Pengaturan, Lainnya, dan tombol Keluar. | Tab Profile. |
| `presentation/settings_page.dart` | Pengaturan: tema, pengingat bawaan, login biometrik, Focus Otomatis, sensitivitas game, dan izin notifikasi. | Profile → Pengaturan. |
| `presentation/about_page.dart` | Tentang PLANIFY: versi, teknologi, privasi, dan lisensi. | Profile → Tentang, atau dari halaman Login. |

### 8.15 `feedback/` — Kesan & Saran

| File | Fungsi | Cara pakai |
|---|---|---|
| `data/feedback_repository.dart` | Menyimpan masukan (kategori, rating, pesan) di perangkat, per akun. `FeedbackValidator` mengatur panjang pesan (10–1000 karakter). | `ref.read(feedbackRepositoryProvider).submit(...)` |
| `presentation/feedback_page.dart` | Form kesan dan saran. | Profile → Kesan & Saran. |

---

## 9. `test/` — pengujian

| File | Fungsi | Cara pakai |
|---|---|---|
| `widget_test.dart` | Contoh test widget sederhana. | `flutter test` |
| `local_auth_repository_test.dart` | Menguji akun lokal (daftar, login, password salah, email ganda, lupa password) dan pemisahan data antar akun. | `flutter test test/local_auth_repository_test.dart` |
| `tool/export_brand_assets_test.dart` | **Bukan test biasa**: alat untuk membuat ulang semua PNG logo dan ikon aplikasi (Android, iOS, web) dari `planify_logo.dart`. Dilewati saat `flutter test` biasa. | Setelah mengubah logo: `flutter test test/tool/export_brand_assets_test.dart --dart-define=EXPORT_BRAND=true` |

---

## 10. Folder platform dan aset

| Path | Fungsi | Catatan |
|---|---|---|
| `assets/branding/planify-logo.png`, `planify-mark.png` | PNG logo (dibuat dari widget logo). | Jangan diedit manual; buat ulang dengan alat ekspor di atas. |
| `assets/fonts/PlusJakartaSans-*.ttf`, `OFL.txt` | Font aplikasi dan lisensinya (SIL OFL). | Didaftarkan di `pubspec.yaml`. |
| `android/app/src/main/AndroidManifest.xml` | Nama aplikasi "PLANIFY", izin (internet, biometrik, notifikasi, alarm, lokasi), dan penerima notifikasi setelah HP restart. | Tambahkan izin baru di sini. |
| `android/app/src/main/kotlin/.../MainActivity.kt` | Activity Android. Memakai `FlutterFragmentActivity` karena dibutuhkan `local_auth`. | — |
| `android/app/build.gradle.kts` | Konfigurasi build Android (desugaring untuk notifikasi, signing). | Ganti `applicationId` dan signing sebelum rilis ke Play Store. |
| `android/app/src/main/res/mipmap-*/ic_launcher.png` | Ikon aplikasi Android. | Dibuat oleh alat ekspor logo. |
| `ios/Runner/Info.plist` | Nama aplikasi dan alasan izin Face ID serta lokasi untuk iOS. | — |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/` | Ikon aplikasi iOS. | Dibuat oleh alat ekspor logo. |
| `web/`, `windows/`, `linux/`, `macos/` | Folder bawaan Flutter untuk platform lain. | Aplikasi ini ditujukan untuk Android/iOS; sensor dan biometrik tidak tersedia di web/desktop. |
| `build/`, `.dart_tool/` | Hasil build dan cache. | Dibuat otomatis; aman dihapus (`flutter clean`). |

---

## 11. Resep: menambah fitur baru

Contoh: fitur "Catatan" yang tersimpan per akun.

1. **Model** — `lib/features/notes/domain/note.dart`: buat kelas `Note implements SyncEntity<Note>`
   dengan `spec` (nama box), `fromJson`, `toRow`, dan `localKey`. Contek pola `task.dart`.
2. **Box** — di `local_database.dart`, tambahkan `static const String notes = 'notes';` ke
   `BoxNames`, `BoxNames.all`, dan `BoxNames.userData`, plus getter `LocalBox get notes`.
3. **Repository** — `lib/features/notes/data/note_repository.dart`:
   ```dart
   final Provider<EntityStore<Note>> noteStoreProvider = Provider((ref) =>
       EntityStore<Note>(ref.watch(localDatabaseProvider).notes, Note.spec, Note.fromJson));

   final StreamProvider<List<Note>> notesProvider =
       StreamProvider((ref) => ref.watch(noteStoreProvider).watch());
   ```
4. **Halaman** — `lib/features/notes/presentation/notes_page.dart`:
   ```dart
   AsyncView<List<Note>>(
     value: ref.watch(notesProvider),
     builder: (context, notes) => ListView(...),
   )
   ```
5. **Rute** — tambahkan path di `routes.dart` dan `GoRoute` di `app_router.dart`, lalu buka dengan
   `context.push(AppRoutes.notes)`.
6. **Uji** — tulis test di `test/` dengan `LocalDatabase.inMemory()` agar tidak perlu HP.

Karena box didaftarkan di `BoxNames.userData`, setiap akun otomatis hanya melihat catatannya sendiri.
