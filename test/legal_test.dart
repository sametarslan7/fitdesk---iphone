import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitdesk/core/auth/auth_service.dart';
import 'package:fitdesk/core/data/activity_cloud.dart';
import 'package:fitdesk/features/auth/login_screen.dart';
import 'package:fitdesk/features/auth/widgets/auth_widgets.dart';
import 'package:fitdesk/features/home/widgets/break_timer_card.dart';
import 'package:fitdesk/features/legal/legal_document_screen.dart';
import 'package:fitdesk/features/splash/splash_screen.dart';
import 'package:fitdesk/main.dart';

import 'test_fakes.dart';

Future<void> openProfile(
  WidgetTester tester, {
  Size size = const Size(412, 915),
}) async {
  SharedPreferences.setMockInitialValues({'onboarding_completed': true});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const FitDeskApp());
  await tester.pump(SplashScreen.minDuration);
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.account_circle_outlined));
  await tester.pumpAndSettle();
}

/// Profil listesini [text] görünene kadar kaydırıp dokunur.
Future<void> tapInProfile(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    BreakTimerCard.clock = () => DateTime(2026, 10, 21, 10);
    // Önbellekteki yükleme önceki testin sahte saatine bağlı kalıp bitmiyor.
    rootBundle.clear();
  });
  tearDown(() => BreakTimerCard.clock = DateTime.now);

  for (final size in const [Size(320, 640), Size(1180, 820)]) {
    testWidgets('Yasal metinler profilden açılır (${size.width.toInt()}x'
        '${size.height.toInt()}, taşma yok)', (tester) async {
      useFakeBackend();
      await openProfile(tester, size: size);

      for (final (tile, heading) in const [
        ('Gizlilik Politikası ve KVKK', '1. Veri sorumlusu'),
        ('Kullanım Koşulları', '3. Sağlıkla ilgili önemli not'),
        ('Sağlık Uyarısı', 'Tıbbi tavsiye değildir'),
      ]) {
        await tapInProfile(tester, tile);
        expect(find.byType(LegalDocumentScreen), findsOneWidget);
        expect(find.text(heading), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.drag(
          find.byType(Scrollable).last,
          const Offset(0, -20000),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Geri').first);
        await tester.pumpAndSettle();
        expect(find.byType(LegalDocumentScreen), findsNothing);
      }
    });
  }

  testWidgets('Açık kaynak lisansları sayfası açılır', (tester) async {
    useFakeBackend();
    await openProfile(tester);
    await tapInProfile(tester, 'FitDesk v1.0.0 • Masa Başı Sağlık Asistanı');
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('Hesap silme: vazgeçince hesap kalır', (tester) async {
    final auth = useFakeBackend();
    await openProfile(tester);
    await tapInProfile(tester, 'Hesabımı Sil');
    expect(find.text('Hesabını silmek istediğine emin misin?'), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNotNull);
    expect(auth.deletedUids, isEmpty);
  });

  testWidgets('Hesap silme: şifre doğrulanır, veri ve hesap silinir', (
    tester,
  ) async {
    final auth = useFakeBackend();
    await ActivityCloud.forUser(FakeAuthService.testUser.uid).addAll([
      (exerciseId: 'neck-side-stretch', at: DateTime(2026, 10, 20, 10)),
    ]);
    await openProfile(tester);
    await tapInProfile(tester, 'Hesabımı Sil');

    // Şifresiz onaylanamaz.
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    expect(find.text('Onaylamak için şifreni yaz.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'yanlis');
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    expect(find.text('Şifre hatalı.'), findsOneWidget);
    expect(auth.deletedUids, isEmpty);

    await tester.enterText(find.byType(TextField), 'gizli123');
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();

    // Şifre doğrulandı; son onayda vazgeçilirse hiçbir şey silinmez.
    expect(find.text('Son onay'), findsOneWidget);
    expect(auth.deletedUids, isEmpty);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('Son onay'), findsNothing);
    expect(auth.deletedUids, isEmpty);
    expect(FakeActivityCloud.store[FakeAuthService.testUser.uid], isNotEmpty);

    // Baştan: şifre + son onay.
    await tapInProfile(tester, 'Hesabımı Sil');
    await tester.enterText(find.byType(TextField), 'gizli123');
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet, hesabımı sil'));
    await tester.pumpAndSettle();

    expect(auth.deletedUids, [FakeAuthService.testUser.uid]);
    expect(auth.currentUser, isNull);
    expect(FakeActivityCloud.store[FakeAuthService.testUser.uid], isEmpty);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Hesabın ve verilerin silindi.'), findsOneWidget);
  });

  testWidgets('Hesap silme: Google hesabında Google ile doğrulanır', (
    tester,
  ) async {
    final auth = useFakeBackend(
      user: const AppUser(uid: 'google-uid', email: 'ada@gmail.com'),
    );
    await openProfile(tester);
    await tapInProfile(tester, 'Hesabımı Sil');
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('Google hesabını seçmen'), findsOneWidget);

    // Google penceresi kapatılırsa hiçbir şey silinmez.
    auth.googleCancels = true;
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    expect(auth.deletedUids, isEmpty);
    expect(find.text('Hesabını silmek istediğine emin misin?'), findsOneWidget);

    auth.googleCancels = false;
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    expect(find.text('Son onay'), findsOneWidget);
    expect(auth.deletedUids, isEmpty);
    await tester.tap(find.text('Evet, hesabımı sil'));
    await tester.pumpAndSettle();
    expect(auth.deletedUids, ['google-uid']);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Hesap silme: Apple hesabında Apple ile doğrulanır', (
    tester,
  ) async {
    final auth = useFakeBackend(user: FakeAuthService.appleUser);
    await openProfile(tester);
    await tapInProfile(tester, 'Hesabımı Sil');
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('Apple ile doğrulaman'), findsOneWidget);

    // Apple penceresi kapatılırsa hiçbir şey silinmez.
    auth.appleCancels = true;
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    expect(auth.deletedUids, isEmpty);
    expect(find.text('Hesabını silmek istediğine emin misin?'), findsOneWidget);

    auth.appleCancels = false;
    await tester.tap(find.widgetWithText(TextButton, 'Devam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet, hesabımı sil'));
    await tester.pumpAndSettle();
    expect(auth.deletedUids, [FakeAuthService.appleUser.uid]);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  for (final size in const [Size(320, 640), Size(1180, 820)]) {
    testWidgets('Giriş ve kayıtta koşullar notu bağlantıları açar '
        '(${size.width.toInt()}x${size.height.toInt()})', (tester) async {
      useFakeBackend(user: null);
      SharedPreferences.setMockInitialValues({'onboarding_completed': true});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const FitDeskApp());
      await tester.pump(SplashScreen.minDuration);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      Future<void> openLink(String text, String heading) async {
        final note = find.byType(LegalConsentNote);
        await tester.scrollUntilVisible(
          note,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tapTextSpan(note, text), isTrue);
        await tester.pumpAndSettle();
        expect(find.text(heading), findsOneWidget);
        await tester.tap(find.byTooltip('Geri').first);
        await tester.pumpAndSettle();
      }

      await openLink('Kullanım Koşulları', '1. Taraflar');
      await openLink('Gizlilik ve KVKK Aydınlatma Metni', '1. Veri sorumlusu');

      await tester.tap(find.text('Kayıt ol'));
      await tester.pumpAndSettle();
      expect(find.byType(LegalConsentNote), findsOneWidget);
      await openLink('Kullanım Koşulları', '1. Taraflar');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Hesap bölümü profilin en altında, yasal bölümden sonra', (
    tester,
  ) async {
    useFakeBackend();
    await openProfile(tester);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -20000));
    await tester.pumpAndSettle();
    final legal = tester.getTopLeft(find.text('YASAL & DESTEK')).dy;
    final account = tester.getTopLeft(find.text('HESAP')).dy;
    final signOut = tester.getTopLeft(find.text('Çıkış Yap')).dy;
    final footer = tester.getTopLeft(find.textContaining('FitDesk v')).dy;
    expect(legal < account, isTrue);
    expect(account < signOut, isTrue);
    expect(signOut < footer, isTrue);
  });
}

/// [note] içindeki [text] bağlantısının dokunma tanıyıcısını tetikler.
bool tapTextSpan(Finder note, String text) {
  final rich =
      find
              .descendant(of: note, matching: find.byType(RichText))
              .evaluate()
              .single
              .widget
          as RichText;
  var tapped = false;
  rich.text.visitChildren((span) {
    if (span is TextSpan && span.text == text) {
      (span.recognizer! as TapGestureRecognizer).onTap!();
      tapped = true;
      return false;
    }
    return true;
  });
  return tapped;
}
