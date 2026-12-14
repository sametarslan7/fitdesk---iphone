import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/auth/auth_service.dart';
import '../../core/data/activity_cloud.dart';
import '../../core/storage/app_prefs.dart';
import '../../core/theme/app_colors.dart';
import '../auth/auth_flow.dart';

/// Destek ve KVKK başvuruları için e-posta adresi.
const supportEmail = 'fitdesktr@gmail.com';

/// E-posta uygulamasını açar; açılamazsa adresi panoya kopyalar.
Future<void> contactSupport(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri(scheme: 'mailto', path: supportEmail, query: 'subject=FitDesk'),
    );
  } catch (e) {
    debugPrint('E-posta uygulaması açılamadı: $e');
  }
  if (opened) return;
  await Clipboard.setData(const ClipboardData(text: supportEmail));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(content: Text('E-posta adresi kopyalandı: $supportEmail')),
    );
}

/// Onay ve kimlik doğrulamasından sonra hesabı ve buluttaki tüm verisini
/// siler, giriş ekranına döner.
Future<void> deleteAccountFlow(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => const DeleteAccountDialog(),
  );
  if (deleted != true || !context.mounted) return;
  showLogin(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Hesabın ve verilerin silindi.')),
  );
}

/// Ne silineceğini anlatır; şifreli hesapta şifre, Google hesabında Google
/// doğrulaması ister. Silme bitince `true` ile kapanır.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  late final SignInMethod? _method = AuthService.instance.signInMethod;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// Kimlik doğrulandı; son onay adımı gösteriliyor.
  bool _verified = false;

  /// 1. adım: şifre ya da Google ile kimliği doğrular.
  Future<void> _verify() async {
    if (_method == SignInMethod.password && _password.text.isEmpty) {
      setState(() => _error = 'Onaylamak için şifreni yaz.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final verified = await AuthService.instance.reauthenticate(
        password: _password.text,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _verified = verified;
      });
    } on AuthException catch (e) {
      _fail(e.message);
    } catch (e) {
      debugPrint('Kimlik doğrulanamadı: $e');
      _fail('Doğrulanamadı. İnternet bağlantını kontrol edip tekrar dene.');
    }
  }

  /// 2. adım (son onaydan sonra): veriyi ve hesabı siler.
  Future<void> _delete() async {
    final auth = AuthService.instance;
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Hesap silinince kurallar veriye erişimi kapatır; önce veri silinir.
      await ActivityCloud.forUser(uid).deleteAll();
      await auth.deleteAccount();
      await AppPrefs.clearActivity();
      await AppPrefs.clearBreakSession();
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      _fail(e.message);
    } catch (e) {
      debugPrint('Hesap silinemedi: $e');
      _fail('Hesap silinemedi. İnternet bağlantını kontrol edip tekrar dene.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final usesPassword = _method == SignInMethod.password;
    final error = _error;

    final errorText = error == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error,
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          );
    final cancel = TextButton(
      onPressed: _busy ? null : () => Navigator.of(context).pop(false),
      child: const Text('Vazgeç'),
    );
    Widget danger(String label, VoidCallback onPressed) => TextButton(
      onPressed: _busy ? null : onPressed,
      style: TextButton.styleFrom(foregroundColor: AppColors.error),
      child: _busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );

    // 2. adım: kimlik doğrulandıktan sonra son onay.
    if (_verified) {
      return PopScope(
        canPop: !_busy,
        child: AlertDialog(
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.error,
            size: 32,
          ),
          title: const Text('Son onay'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Hesabın ve bütün verilerin şimdi kalıcı olarak silinecek. '
                'Bu işlem geri alınamaz. Emin misin?',
              ),
              ?errorText,
            ],
          ),
          actions: [cancel, danger('Evet, hesabımı sil', _delete)],
        ),
      );
    }

    // 1. adım: ne silineceğini anlat, kimliği doğrula.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Hesabını silmek istediğine emin misin?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Hesabın, egzersiz geçmişin, istatistiklerin ve rozetlerin '
                'kalıcı olarak silinir. Bu işlem geri alınamaz.',
              ),
              const SizedBox(height: 12),
              if (usesPassword)
                TextField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _verify(),
                  decoration: InputDecoration(
                    labelText: 'Şifren',
                    helperText: 'Güvenliğin için şifreni tekrar gir.',
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Şifreyi göster' : 'Şifreyi gizle',
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                )
              else
                Text(
                  _method == SignInMethod.apple
                      ? 'Güvenliğin için devam edince Apple ile doğrulaman '
                            'istenecek.'
                      : 'Güvenliğin için devam edince Google hesabını seçmen '
                            'istenecek.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ?errorText,
            ],
          ),
        ),
        actions: [cancel, danger('Devam', _verify)],
      ),
    );
  }
}
