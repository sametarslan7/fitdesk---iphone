import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../firebase_options.dart';

/// Giriş yapmış kullanıcı.
@immutable
class AppUser {
  const AppUser({required this.uid, this.name, this.email});

  final String uid;
  final String? name;
  final String? email;

  /// Ad yoksa e-postanın @ öncesi; ikisi de yoksa null.
  String? get displayName {
    if (name case final name? when name.trim().isNotEmpty) return name.trim();
    if (email case final email? when email.contains('@')) {
      return email.substring(0, email.indexOf('@'));
    }
    return null;
  }

  /// Selamlamalar için ilk ad ("Samet Arslan" → "Samet").
  String? get firstName => displayName?.split(RegExp(r'\s+')).first;

  @override
  bool operator ==(Object other) =>
      other is AppUser &&
      other.uid == uid &&
      other.name == name &&
      other.email == email;

  @override
  int get hashCode => Object.hash(uid, name, email);
}

/// Kullanıcıya gösterilecek Türkçe hata mesajıyla giriş hatası.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Apple ile Giriş yalnızca iOS uygulamasında sunulur (App Store kuralı
/// yalnızca iOS'u kapsar; Android ve web için ayrı Apple ayarı gerekir).
bool get appleSignInSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Google ya da Apple ile girişin sonucu.
enum SocialSignInOutcome {
  /// Kullanıcı giriş penceresini kapattı.
  canceled,

  /// Bu Google/Apple hesabıyla daha önce açılmış hesaba girildi.
  existingAccount,

  /// İlk kez girildi, yeni hesap açıldı.
  newAccount,
}

/// Hesabın giriş yöntemi; hassas işlemlerden (hesap silme) önce kimlik bu
/// yolla yeniden doğrulanır.
enum SignInMethod { password, google, apple }

/// Hesap işlemlerinin ince sarmalayıcısı. Testler [instance]ı sahtesiyle
/// değiştirir.
abstract class AuthService {
  static AuthService instance = FirebaseAuthService();

  AppUser? get currentUser;

  /// Giriş/çıkışta ve ad değişince yeni değeri yayınlar.
  Stream<AppUser?> get userChanges;

  /// Uygulama açılışında kayıtlı oturum geri yüklenince tamamlanır.
  Future<AppUser?> restoreSession();

  Future<void> signIn({required String email, required String password});

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<SocialSignInOutcome> signInWithGoogle();

  /// Yalnızca [appleSignInSupported] iken çağrılır.
  Future<SocialSignInOutcome> signInWithApple();

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Girişli hesabın giriş yöntemi; girişli değilse null.
  SignInMethod? get signInMethod;

  /// Kimliği yeniden doğrular: şifreli hesapta [password] ile, Google ya da
  /// Apple hesabında o pencereyle. Pencere kapatılırsa false.
  Future<bool> reauthenticate({String? password});

  /// Hesabı kalıcı olarak siler. Önce [reauthenticate] çağrılmalı.
  Future<void> deleteAccount();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuth get _auth => FirebaseAuth.instance;

  Future<void>? _googleReady;

  /// Son Apple girişinin/doğrulamasının yetki kodu; hesap silinirken
  /// Apple'daki izni kaldırmak için kullanılır (kod ~5 dk geçerli).
  String? _appleAuthorizationCode;

  static AppleAuthProvider get _appleProvider => AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  /// Apple penceresi kapatılınca gelen hata.
  static bool _isAppleCancel(FirebaseAuthException e) =>
      e.code == 'canceled' || e.code == 'web-context-canceled';

  /// Apple hatasını Türkçe mesaja çevirir; bilinmeyen kodda [fallback].
  static AuthException _appleError(FirebaseAuthException e, String fallback) {
    debugPrint('Apple hatası: ${e.code} ${e.message}');
    return AuthException(
      _knownCodes.contains(e.code) ? _message(e.code) : fallback,
    );
  }

  static AppUser? _toAppUser(User? user) => user == null
      ? null
      : AppUser(uid: user.uid, name: user.displayName, email: user.email);

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> get userChanges => _auth.userChanges().map(_toAppUser);

  @override
  Future<AppUser?> restoreSession() async =>
      _toAppUser(await _auth.authStateChanges().first);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _guard(() async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.updateDisplayName(name.trim());
    // userChanges'in yeni adı yayınlaması için.
    await credential.user?.reload();
  });

  @override
  Future<SocialSignInOutcome> signInWithGoogle() async {
    if (kIsWeb) {
      return _outcome(
        await _guard(() => _auth.signInWithPopup(GoogleAuthProvider())),
      );
    }
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        // iOS'ta istemci kimliği Info.plist yerine buradan verilir.
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? DefaultFirebaseOptions.ios.iosClientId
            : null,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      return _outcome(
        await _guard(
          () => _auth.signInWithCredential(
            GoogleAuthProvider.credential(idToken: idToken),
          ),
        ),
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return SocialSignInOutcome.canceled;
      }
      debugPrint('Google ile giriş hatası: $e');
      throw const AuthException(
        'Google ile giriş yapılamadı. Biraz sonra tekrar dene.',
      );
    }
  }

  @override
  Future<SocialSignInOutcome> signInWithApple() async {
    try {
      final credential = await _auth.signInWithProvider(_appleProvider);
      _appleAuthorizationCode =
          credential.additionalUserInfo?.authorizationCode;
      return _outcome(credential);
    } on FirebaseAuthException catch (e) {
      if (_isAppleCancel(e)) return SocialSignInOutcome.canceled;
      throw _appleError(
        e,
        'Apple ile giriş yapılamadı. Biraz sonra tekrar dene.',
      );
    }
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  SignInMethod? get signInMethod {
    final user = _auth.currentUser;
    if (user == null) return null;
    final providers = user.providerData.map((p) => p.providerId);
    if (providers.contains('password')) return SignInMethod.password;
    if (providers.contains('apple.com')) return SignInMethod.apple;
    return SignInMethod.google;
  }

  @override
  Future<bool> reauthenticate({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException('Önce giriş yapmalısın.');

    if (signInMethod == SignInMethod.password) {
      try {
        await _guard(
          () => user.reauthenticateWithCredential(
            EmailAuthProvider.credential(
              email: user.email ?? '',
              password: password ?? '',
            ),
          ),
        );
      } on AuthException catch (e) {
        // Genel "e-posta ya da şifre hatalı" yerine yalnızca şifre.
        if (e.message == _message('wrong-password')) {
          throw const AuthException('Şifre hatalı.');
        }
        rethrow;
      }
      return true;
    }

    if (signInMethod == SignInMethod.apple) {
      try {
        final credential = await user.reauthenticateWithProvider(
          _appleProvider,
        );
        _appleAuthorizationCode =
            credential.additionalUserInfo?.authorizationCode;
        return true;
      } on FirebaseAuthException catch (e) {
        if (_isAppleCancel(e)) return false;
        throw _appleError(
          e,
          'Apple ile doğrulanamadı. Biraz sonra tekrar dene.',
        );
      }
    }

    if (kIsWeb) {
      await _guard(() => user.reauthenticateWithPopup(GoogleAuthProvider()));
      return true;
    }
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? DefaultFirebaseOptions.ios.iosClientId
            : null,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      await _guard(
        () => user.reauthenticateWithCredential(
          GoogleAuthProvider.credential(
            idToken: account.authentication.idToken,
          ),
        ),
      );
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      debugPrint('Google ile doğrulama hatası: $e');
      throw const AuthException(
        'Google ile doğrulanamadı. Biraz sonra tekrar dene.',
      );
    }
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final appleCode = signInMethod == SignInMethod.apple
        ? _appleAuthorizationCode
        : null;
    if (appleCode != null) {
      // Apple, hesap silinince uygulamaya verilen iznin de kaldırılmasını
      // istiyor. Başarısız olsa da silme sürer.
      try {
        await _auth.revokeTokenWithAuthorizationCode(appleCode);
      } catch (e) {
        debugPrint('Apple izni kaldırılamadı: $e');
      }
    }
    await _guard(user.delete);
    _appleAuthorizationCode = null;
    if (!kIsWeb && _googleReady != null) {
      // Uygulamanın Google hesabına erişim izni de kaldırılsın.
      try {
        await GoogleSignIn.instance.disconnect();
      } catch (e) {
        debugPrint('Google bağlantısı kaldırılamadı: $e');
      }
    }
  }

  @override
  Future<void> signOut() async {
    if (!kIsWeb && _googleReady != null) {
      // Bir sonraki Google girişinde hesap seçici yeniden açılsın.
      await GoogleSignIn.instance.signOut();
    }
    _appleAuthorizationCode = null;
    await _auth.signOut();
  }

  static SocialSignInOutcome _outcome(UserCredential credential) =>
      credential.additionalUserInfo?.isNewUser ?? false
      ? SocialSignInOutcome.newAccount
      : SocialSignInOutcome.existingAccount;

  static Future<R> _guard<R>(Future<R> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e.code));
    }
  }

  /// [_message]'ın Apple hatalarında da anlamlı olan kodları.
  static const _knownCodes = {
    'user-disabled',
    'account-exists-with-different-credential',
    'too-many-requests',
    'network-request-failed',
    'user-mismatch',
  };

  static String _message(String code) => switch (code) {
    'invalid-email' => 'E-posta adresi geçersiz.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' ||
    'INVALID_LOGIN_CREDENTIALS' => 'E-posta ya da şifre hatalı.',
    'user-disabled' => 'Bu hesap devre dışı bırakılmış.',
    'email-already-in-use' => 'Bu e-posta ile zaten bir hesap var.',
    'weak-password' => 'Şifre en az 6 karakter olmalı.',
    'account-exists-with-different-credential' =>
      'Bu e-posta başka bir giriş yöntemiyle kayıtlı.',
    'too-many-requests' => 'Çok fazla deneme yapıldı. Biraz sonra tekrar dene.',
    'network-request-failed' => 'İnternet bağlantını kontrol et.',
    'requires-recent-login' =>
      'Güvenliğin için kimliğini yeniden doğrulaman gerekiyor.',
    'user-mismatch' => 'Bu hesabı açtığın Google ya da Apple hesabını seçmelisin.',
    'popup-closed-by-user' ||
    'cancelled-popup-request' => 'Google penceresi kapatıldı.',
    _ => 'Bir şeyler ters gitti. Tekrar dene.',
  };
}

/// Giriş yapmış kullanıcıyı alt ağaca sağlar; ad değişince dinleyenler
/// yeniden çizilir.
class AuthScope extends InheritedNotifier<ValueNotifier<AppUser?>> {
  const AuthScope({
    super.key,
    required ValueNotifier<AppUser?> user,
    required super.child,
  }) : super(notifier: user);

  static AppUser? userOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()?.notifier?.value;
}
