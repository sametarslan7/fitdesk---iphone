# Yayın öncesi geliştirme yapılacakları

Hedef: **14 Aralık 2026** mağaza çıkışı (iOS + Android, ücretsiz).
Son sürüm **en geç ~1 Aralık** iki mağazaya da incelemeye gönderilmeli.
Google kapalı testi için ilk Android sürümü **~10 Kasım**'da hazır olmalı.

Durum notları 2026-11-03 tarihli kod incelemesine dayanıyor.

**2026-12-07 yasal uyum güncellemesi:** Yasal metinler, web sayfaları, hesap silme, lisanslar, iletişim ve sağlık uyarısı tamamlandı (✅ notlu maddeler). Metinler `assets/legal/`, web sayfaları `legal_site/` (Firebase Hosting: https://deskfit-2f20d.web.app). Cihaz testleri: `fitdesk_test/giris_test_senaryolari.xlsx` → "Yasal ve Hesap Silme" sayfası (Y1–Y37).

**Mağaza formlarına girilecek bağlantılar:**
- Gizlilik politikası: https://deskfit-2f20d.web.app/gizlilik
- Hesap silme (Google Play veri güvenliği): https://deskfit-2f20d.web.app/hesap-silme
- Destek URL'si (App Store): https://deskfit-2f20d.web.app
- Destek e-postası: fitdesktr@gmail.com

---

## A. Mağaza retine yol açabilecek zorunlular

- [ ] **Apple ile Giriş ekle (iOS)** — kod hazır, hesap ayarları bekliyor
  - Apple, Google girişi olan uygulamalarda gizlilik odaklı bir alternatif istiyor; pratikte bu "Sign in with Apple".
  - ✅ 2026-12-08 kod: ek paket yok, `firebase_auth`'un `AppleAuthProvider`'ı (`lib/core/auth/auth_service.dart`). Giriş ve kayıtta Google'ın üstünde siyah "Apple ile devam et" düğmesi (yalnızca iOS). Hesap silmede Apple ile yeniden doğrulama + Apple izninin kaldırılması (`revokeTokenWithAuthorizationCode`). `ios/Runner/Runner.entitlements` eklendi. Gizlilik/koşullar/hesap-silme metinlerine Apple eklendi. 96 test geçti.
  - [ ] Apple Developer hesabı (yıllık 99 $; App Store için zaten şart). Ücretsiz Apple ID ile Sideloadly kurulumunda Apple ile giriş çalışmaz.
  - [ ] developer.apple.com > Identifiers > `com.fitdesk.fitdesk` > "Sign In with Apple" işaretle.
  - [x] Firebase Console > Authentication > Sign-in method > Apple açıldı (2026-12-08).
  - [ ] TestFlight'ta dene: Apple ile kayıt (e-postayı gizle seçeneğiyle), çıkış-giriş, hesap silme.
- [x] **Uygulama içinden hesap silme**
  - ✅ 2026-12-07: Profil > Hesap > Hesabımı Sil (`features/profile/account_actions.dart`). Şifre ya da Google ile yeniden doğrulama → Firestore verisi → Auth hesabı silinir. Gerçek cihazda Y21–Y35 ile denenecek. Apple ile yeniden doğrulama da eklendi (2026-12-08).
  - Şu an sadece çıkış yapılabiliyor (`profile_screen.dart`, `signOut`).
  - Profil ekranına "Hesabımı sil" ekle: onay penceresi, ardından kullanıcının Firestore verilerini sil, sonra `FirebaseAuth.currentUser.delete()`.
  - Silme "yakın zamanda giriş yapılmış olmalı" hatası verirse yeniden giriş iste.
  - Firestore kuralları kullanıcının kendi verisini silmesine zaten izin veriyor.
- [x] **Gizlilik politikası**
  - ✅ 2026-12-07: https://deskfit-2f20d.web.app/gizlilik ve uygulamada Profil > Yasal & Destek. Kalan: URL'yi iki mağazanın formuna gir.
  - Bir web sayfası hazırla: hangi veriler toplanıyor (e-posta, ad, egzersiz/mola kayıtları), Firebase'de saklanıyor, nasıl silinir. KVKK'ya da uygun olmalı.
  - Bağlantısını iki mağazaya da gir, uygulama içine de (profil/ayarlar) koy.
- [x] **iOS 27 / UIScene yaşam döngüsü** ✅ 2026-12-14 — Xcode 27 ile derlenen uygulama sahne tanımı olmadan açılışta kapanıyordu; FlutterSceneDelegate'e geçildi, iPhone'da (iOS 27.2.1) Y1–Y37 cihaz testi geçti.
- [x] **iOS gizlilik manifesti** (`ios/Runner/PrivacyInfo.xcprivacy`) ✅ 2026-12-14 — izleme yok; ad, e-posta, kullanıcı kimliği, egzersiz (Fitness) hesaba bağlı/uygulama işlevi; UserDefaults CA92.1. Xcode projesine Resources olarak eklendi. App Store Connect'teki "Uygulama Gizliliği" formu da bununla aynı doldurulmalı.
  - Şu an yok. `shared_preferences` kullanıldığı için UserDefaults gerekçesi (CA92.1) belirtilmeli.
  - Firebase paketleri kendi manifestlerini getiriyor.
- [x] **Android tam zamanlı alarm izni** ✅ 2026-12-14 — `SCHEDULE_EXACT_ALARM` kaldırıldı, bildirimler her zaman `inexactAllowWhileIdle`. Birleşik manifestte izin yok (debug APK ile doğrulandı). `POST_NOTIFICATIONS` paketten geliyor, izin `requestNotificationsPermission()` ile çalışma anında isteniyor.
  - Manifest'te `SCHEDULE_EXACT_ALARM` var. Google Play bu izni yalnızca alarm/takvim uygulamalarına onaylıyor; mola hatırlatıcısı için reddedilebilir.
  - Ya **inexact** (yaklaşık zamanlı) bildirime geç, ya da izni kaldırıp `exactAllowWhileIdle` yerine `inexactAllowWhileIdle` kullan.
  - Android 13+ için bildirim izni (`POST_NOTIFICATIONS`) çalışma anında isteniyor mu, kontrol et.

## B. Derleme ve imzalama

- [ ] **Geliştirici anahtarını kapat**
  - `lib/core/config/dev_flags.dart` içinde `breakIntervalInSeconds = true`. Bu açıkken mola süreleri dakika yerine saniye sayılıyor.
  - Yayından önce **false** yap.
- [ ] **Android yükleme anahtarı (upload keystore)**
  - `android/app/build.gradle.kts` release derlemesi şu an **debug anahtarıyla** imzalanıyor. Play Console bunu kabul etmez.
  - `keytool` ile `.jks` üret, `android/key.properties` + `signingConfigs.release` tanımla.
  - Anahtarı ve şifresini **yedekle**, kaybolursa güncelleme yayınlanamaz. Git'e koyma.
  - Play App Signing'i aç.
- [ ] **Android App Bundle**: Play Store'a `flutter build appbundle --release` ile `.aab` yükleniyor, APK değil.
- [ ] **Hedef SDK**: Play'in güncel `targetSdk` şartını karşıla (2026 için API 35+). `flutter.targetSdkVersion` değerini doğrula.
- [x] **iOS imzalı derleme** ✅ 2026-12-14 workflow yazıldı: `ios-appstore` (imzalı IPA → TestFlight, build no = Codemagic `$BUILD_NUMBER`). Kalan: Apple hesabı açılınca App Store Connect API anahtarı (App Manager) oluştur, Codemagic'e "FitDesk ASC" adıyla ekle, App Store Connect'te `com.fitdesk.fitdesk` uygulama kaydını aç, ilk build'i çalıştır.
  - `codemagic.yaml` şu an sadece imzasız IPA üretiyor (Sideloadly için).
  - App Store Connect API anahtarıyla imzalı derleyip doğrudan TestFlight/App Store Connect'e gönderen yeni bir workflow ekle.
  - Sideload workflow'u kalsın.
- [ ] **Bundle ID / applicationId**: İkisi de `com.fitdesk.fitdesk`. Mağazaya ilk yüklemeden sonra **değiştirilemez**, şimdi karar ver (ör. `com.fitdesk.app`).
  - Değiştirirsen Firebase'e yeni uygulama ekle ve `google-services.json` / `GoogleService-Info.plist` dosyalarını yenile.
- [x] **Şifreleme beyanı** ✅ 2026-12-14: `Info.plist` içine `ITSAppUsesNonExemptEncryption = false` ekle. Her yüklemede sorulan soru böylece ortadan kalkar.
- [ ] **Sürüm numarası**: `pubspec.yaml` → `version: 1.0.0+1`. Her mağaza yüklemesinde build numarasını (`+N`) artır.

## C. Görünüm ve mağaza materyali

- [x] **Uygulama simgesi** ✅ 2026-12-14: yazısız FitDesk logosu beyaz zemin üzerinde (assets/icon/, flutter_launcher_icons.yaml). Not: araç pbxproj'de ASSETCATALOG_..._EXTENSIONS değerini bozuyor, yeniden üretince o değişikliği geri al.
  - `flutter_launcher_icons` ile FitDesk logosundan üret.
  - iOS 1024×1024 simgesi şeffaf olmamalı.
- [x] **Açılış ekranı (splash)** ✅ 2026-12-14: flutter_native_splash (flutter_native_splash.yaml, assets/splash/); AppLogo'dan çizilmiş logo + #F9FAF6 zemin, uygulama içi açılışta yeşil hale yumuşakça belirir. Android 12+: yalnızca logo işareti.
- [ ] **Ekran görüntüleri**
  - iOS: 6.9" (1320×2868) zorunlu. iPad desteği kapatıldı (2026-12-14, TARGETED_DEVICE_FAMILY = 1), iPad görüntüsü gerekmez.
  - Android: telefon ekran görüntüleri + 1024×500 öne çıkan görsel.
- [ ] **Mağaza metinleri**: Ad, kısa açıklama (Play, 80 karakter), uzun açıklama, anahtar kelimeler (App Store, 100 karakter), destek e-postası/URL'si.
- [ ] **Uygulamadaki yer tutucu veriler**: Tasarımdan kalan sahte metin/veri gerçek içerikle değiştirildi mi, kontrol et.

## D. Mağaza formları (kod dışı ama uygulamaya bağlı)

- [ ] **App Store gizlilik etiketleri**: e-posta, ad, kullanıcı kimliği, uygulama içi etkileşim; izleme yok.
- [ ] **Google Play veri güvenliği formu**: Aynı veriler + "veri silme isteği yapılabilir" + silme URL'si.
- [ ] **İçerik derecelendirme anketi** (Play) ve **yaş derecelendirmesi** (App Store).
- [ ] **İnceleme için demo hesap**: Giriş gerektiren her yer için Apple/Google incelemecisine test hesabı bilgisi ver, ya da girişsiz kullanımın mümkün olduğunu belirt.
- [ ] **Sağlık iddiası** (uygulama içi not ✅ 2026-12-07; mağaza açıklaması yazılırken dikkat): Açıklamada tıbbi iddia olmasın ("ağrıyı tedavi eder" değil, "mola ve esneme hatırlatıcısı" de). Gerekirse uygulamaya "tıbbi tavsiye değildir" notu ekle.

## E. Test

- [ ] Gerçek Android cihazda release derlemesiyle bildirimlerin (uygulama kapalıyken, yeniden başlatma sonrası) çalıştığını doğrula.
- [ ] iOS'ta TestFlight sürümüyle tam akışı dene: kayıt, Apple/Google girişi, egzersiz, mola bildirimi, hesap silme.
- [ ] Google kapalı testi: **12+ test kullanıcısı, 14 gün kesintisiz**. Geri bildirimleri topla, gerekirse güncelleme yükle.
- [ ] Dar telefon ve tablet ekranlarında yerleşimi son kez kontrol et.

## F. Hukuki konular (uygulama içinde yer alması gerekenler)

> Bu bölüm genel bilgi, hukuki danışmanlık değil. Özellikle aydınlatma metni ve yurt dışı veri aktarımı için çıkıştan önce bir avukata (KVKK alanında) göz attırman iyi olur.

**Uygulamanın tuttuğu veriler (2026-11-03 kod incelemesi):**
- Hesap bilgileri: e-posta, ad, Google profil fotoğrafı (Firebase Auth).
- Egzersiz kayıtları: egzersiz kimliği + tamamlanma zamanı (Firestore, `activity_cloud.dart`).
- Cihazda tutulanlar: ayarlar ve favoriler (`shared_preferences`).

Ağrı, şikâyet, kilo gibi sağlık verisi **tutulmuyor**. Böyle kalırsa KVKK'daki "özel nitelikli veri" yükü (açık rıza, ek önlemler) büyük ölçüde doğmaz. İleride "nereniz ağrıyor" gibi bir özellik eklenirse bu bölüm yeniden ele alınmalı.

### Uygulama içinde olması gerekenler
- [x] **KVKK aydınlatma metni**
  - ✅ 2026-12-07: Gizlilik politikasıyla tek metin (`assets/legal/gizlilik-politikasi.md`). Giriş/kayıt ekranında bağlantı, profilden her zaman erişim. Onay kutusu yok, yalnızca bilgilendirme. (6698 sayılı Kanun, md. 10)
  - Kayıt ekranında bağlantı olarak gösterilsin, profil/ayarlardan da her zaman ulaşılabilsin.
  - İçeriği:
    - Veri sorumlusunun kimliği: ad soyad / şirket ve iletişim adresi.
    - Hangi verilerin işlendiği ve hangi amaçla (hesap, ilerleme takibi, hatırlatıcılar).
    - Hukuki sebep (sözleşmenin ifası, meşru menfaat).
    - Verilerin kimlere aktarıldığı: Google/Firebase.
    - Toplama yöntemi.
    - Kullanıcının md. 11 kapsamındaki hakları (bilgi isteme, düzeltme, silme vb.) ve başvuru yolu (e-posta).
  - **Not:** Aydınlatma metni "onaylıyorum" kutusuyla rızaya bağlanmaz. Sadece "okudum/bilgilendirildim" niteliğinde gösterilir. Açık rıza metniyle karıştırma.
- [ ] **Yurt dışına veri aktarımı bilgisi**
  - ✅ Metinde yazıyor (Gizlilik md. 6). Kalan: standart sözleşme / Kurum'a bildirim konusunu avukata sor.
  - Firebase sunucuları Türkiye dışında. Bu, aydınlatma metninde açıkça yazmalı.
  - 2024 KVKK değişikliğiyle (md. 9) yurt dışı aktarım için genelde **standart sözleşme** gerekiyor ve imzalandıktan sonra **5 iş günü içinde Kurum'a bildirilmesi** gerekiyor.
  - Google'ın sunduğu veri işleme şartları bunu karşılıyor mu, avukata sor. En belirsiz nokta bu.
- [x] **Gizlilik politikası** (A bölümündeki web sayfası) ✅ 2026-12-07. GDPR ifadeleri eklenmedi; AB'de yayın kararı verilirse eklenmeli.
  - Aydınlatma metniyle aynı sayfa olabilir.
  - AB'de de yayınlanacaksa GDPR'a uygun ifadeler ekle: aynı haklar + şikâyet hakkı.
- [x] **Kullanım koşulları**
  - ✅ 2026-12-07: `assets/legal/kullanim-kosullari.md`, https://deskfit-2f20d.web.app/kosullar. Giriş/kayıtta "Devam ederek … kabul etmiş olursun" notu. Kalan: App Store Connect'te özel EULA olarak eklemek isteğe bağlı.
  - Hizmetin "olduğu gibi" sunulduğu, sorumluluğun sınırları, hesabın kapatılması, uygulanacak hukuk (Türkiye) ve iletişim bilgisi.
  - Kayıt sırasında "Kullanım koşullarını kabul ediyorum" ifadesiyle bağlantı ver.
  - Apple'ın standart EULA'sı varsayılan olarak geçerli. Ayrı koşul yazarsan App Store Connect'e de ekle.
- [x] **Sağlık / tıbbi sorumluluk reddi**
  - ✅ 2026-12-07: İlk egzersizden önce tek seferlik "Başlamadan önce" penceresi (`features/legal/health_notice.dart`) + tam metin profilde ve https://deskfit-2f20d.web.app/saglik.
  - İlk açılışta (onboarding) ve egzersiz ekranlarında kısa bir uyarı göster, örneğin: "FitDesk tıbbi tavsiye vermez. Ağrınız, yaralanmanız veya sağlık sorununuz varsa egzersizlere başlamadan önce bir sağlık uzmanına danışın. Egzersiz sırasında ağrı hissederseniz durun."
  - Egzersiz açıklamalarında zaten "ağrı değil, gerginlik hissetmelisin" gibi ifadeler var, bu iyi.
- [x] **Yaş sınırı**
  - ✅ 2026-12-07: Metinlerde "18 yaşından küçükler veli/vasi izniyle" ve "masa başı çalışan yetişkinler için" yazıyor. Mağaza yaş derecelendirmesinde "çocuklar için" seçme.
  - Koşullarda bir alt yaş sınırı belirt: önerilen **13+**, mağaza yaş derecelendirmesiyle uyumlu.
  - Çocuklara yönelik bir uygulama olmadığını yaz. Mağazalarda "çocuklar için" kategorisini seçme, yoksa çok daha ağır kurallar devreye giriyor.
- [x] **Hesap ve veri silme hakkı** ✅ 2026-12-07 (Gizlilik md. 8, https://deskfit-2f20d.web.app/hesap-silme): A bölümündeki uygulama içi silme bu hakkı karşılıyor. Aydınlatma metninde de nasıl yapılacağını yaz.
- [x] **Bildirim izni**
  - ✅ 2026-12-07: Gizlilik metninde "pazarlama ya da kampanya amaçlı ileti gönderilmez" yazıyor.
  - Mola hatırlatıcıları hizmetin parçası, bunlar için sistem izni yeterli.
  - Ama ileride **tanıtım / kampanya** amaçlı bildirim ya da e-posta gönderilecekse 6563 sayılı Kanun gereği **ayrı ticari ileti onayı** gerekiyor. Ticari e-posta/SMS için ayrıca **İYS** (İleti Yönetim Sistemi) kaydı gerekiyor.
  - Şimdilik böyle bir gönderim yoksa sadece metinde "pazarlama iletisi gönderilmez" yazması yeterli.
- [x] **Açık kaynak lisansları**
  - ✅ 2026-12-07: Profil sayfasının en altındaki sürüm yazısına dokununca açılır (`showLicensePage`). Plus Jakarta Sans artık uygulamaya gömülü (`assets/fonts/`, OFL lisansı kayıtlı); yazı tipi internetten indirilmiyor.
  - Flutter paketleri ve Google Fonts lisans atfı istiyor.
  - Ayarlara "Lisanslar" satırı ekle, Flutter'ın hazır `showLicensePage()` ekranını açsın.
- [x] **İletişim bilgisi** ✅ 2026-12-07 (Profil > Bize Ulaşın, fitdesktr@gmail.com): Ayarlarda destek/iletişim e-postası olsun. Mağazalar da destek adresi istiyor.
- [ ] **Görsel ve içerik hakları**
  - Uygulamadaki illüstrasyonların, ikonların ve egzersiz görsellerinin ticari kullanım lisansı olduğundan emin ol. Kaynaklarını ve lisanslarını bir yere not et.
  - Instagram'daki stok videolar (Mixkit) uygulama dışında, ama onların lisansı da ticari kullanıma uygun.

### Uygulama dışında ama hukuki
- [ ] **VERBİS kaydı**
  - Çalışan sayısı 50'den az ve yıllık bilanço eşiğin altındaysa genelde muafsın.
  - Ancak ana faaliyetin özel nitelikli veri işlemekse muafiyet geçmez. FitDesk şu an bu kapsamda değil.
  - Durumunu kontrol et.
- [ ] **Mağazalardaki "tacir" (trader) beyanı (AB)**
  - Apple ve Google, AB'de dağıtım için tacir olup olmadığını soruyor. Tacirsen adres ve telefon bilgin mağazada herkese açık görünür.
  - Bireysel ve ücretsiz yayınlıyorsan genelde "tacir değilim" seçilebiliyor. İstersen ilk aşamada AB'yi dağıtımdan çıkar.
- [ ] **"FitDesk" marka kontrolü**: TÜRKPATENT'te benzer tescilli bir marka var mı bak. İleride sorun olmaması için başvuruyu düşünebilirsin.

---

## Önerilen sıra

1. **Bu hafta (3–9 Kas):** B'deki anahtar/imzalama, dev flag, simge, exact alarm düzeltmesi. Sonra ilk `.aab` dosyasını kapalı teste yükle.
2. **10–24 Kas (kapalı test sürerken):** Apple ile Giriş, hesap silme, gizlilik politikası, PrivacyInfo, Codemagic imzalı iOS workflow'u, TestFlight. Ayrıca F bölümü: aydınlatma metni, kullanım koşulları, sağlık uyarısı, lisans ekranı. Metinleri avukata bu dönemde göster.
3. **24 Kas–1 Ara:** Ekran görüntüleri, mağaza metinleri, formlar. Son sürümü iki mağazaya gönder, **manuel yayın** seçeneğini işaretle.
4. **1–13 Ara:** Ret gelirse düzelt, yeniden gönder.
5. **14 Ara:** Yayınla.
