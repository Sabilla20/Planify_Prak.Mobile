import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/routes.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_tokens.dart';
import '../application/auth_action_controller.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_failure_banner.dart';
import 'widgets/auth_layout.dart';

/// S-04 Lupa password (mode lokal).
///
/// Akun tersimpan di perangkat, jadi tidak ada email pemulihan. Pengguna
/// memasukkan email akunnya, memverifikasi diri dengan biometrik/kunci layar
/// perangkat, lalu router membuka halaman "Buat password baru".
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  final FocusNode _emailFocus = FocusNode();

  @override
  void dispose() {
    _email.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authActionProvider).isLoading) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      _emailFocus.requestFocus();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    // Bila berhasil, sesi masuk mode pemulihan dan router berpindah sendiri.
    await ref.read(authActionProvider.notifier).sendPasswordReset(_email.text);
  }

  void _backToLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthActionState action = ref.watch(authActionProvider);
    final ThemeData theme = Theme.of(context);

    return AuthLayout(
      showBackButton: true,
      children: <Widget>[
        const AuthHeader(
          title: 'Lupa password?',
          subtitle: 'Masukkan email akunmu di perangkat ini. Setelah '
              'verifikasi sidik jari atau kunci layar, kamu bisa membuat '
              'password baru.',
        ),
        AuthFailureBanner(failure: action.failure),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTextField(
                label: 'Email',
                controller: _email,
                focusNode: _emailFocus,
                validator: AuthValidators.email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.email],
                prefixIcon: const Icon(Icons.mail_outline_rounded),
                enabled: !action.isLoading,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Verifikasi & buat password baru',
                expand: true,
                isLoading: action.isLoading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Data akun hanya tersimpan di perangkat ini. Jika aplikasi '
                'dihapus, akun dan datanya ikut terhapus.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: context.appColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Align(
          child: TextButton(
            onPressed: _backToLogin,
            child: const Text('Kembali ke halaman masuk'),
          ),
        ),
      ],
    );
  }
}
