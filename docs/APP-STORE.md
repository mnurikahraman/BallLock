# App Store hazırlığı — BALL LOCK

Aşama 5'in mağaza tarafı. Kod tarafı: `App/Services/` (reklam, satın alma, Game Center) ve `BallLockCore/AdPolicy`.

## Yayın engelleri (hesap gerekiyor)

| # | Engel | Ne yapılacak |
|---|---|---|
| 1 | **Apple Developer Program** üyeliği yok (yıllık 99 $) | Üyelik açılınca Team ID `project.yml` → `DEVELOPMENT_TEAM`. Bundle id `com.balllock.app` App Store Connect'te oluşturulur |
| 2 | ~~AdMob hesabı~~ ✅ | 2026-12-10: AdMob'da iOS uygulaması "BALL LOCK" (`ca-app-pub-1662369870489784~1833280128`, Info.plist) ve iki birim açıldı: geçiş "Oyun bitti gecis" `…/6949875436`, ödüllü "Devam hakki" (ödül: 1 Can) `…/4790615954`. Release bu kimlikleri, Debug Google'ın test kimliklerini kullanır (`AdUnits`). Mağaza bağlantısı uygulama yayımlanınca AdMob'da eklenir; o zamana kadar AdMob uygulamayı "İnceleme gerekli / sınırlı reklam" gösterir |
| 3 | **AdMob gizlilik mesajları** | AdMob → Gizlilik ve mesajlaşma: GDPR (AB/BK) onay mesajı ve isteğe bağlı IDFA açıklama mesajı yayımlanır. Uygulama UMP ile bunları otomatik gösterir |
| 4 | **app-ads.txt** | AdMob'un verdiği satır, geliştirici web sitesinin kök dizinine konur (destek URL'si ile aynı alan adı) |
| 5 | **Uygulama içi satın alma** | App Store Connect'te `com.balllock.app.removeads` (Non-Consumable, "Reklamsız") oluşturulur; fiyat önerisi: Tier ≈ 79,99 TL / 1,99 $ |
| 6 | **Game Center** | App Store Connect'te Game Center açılır, üç liderlik tablosu aynı kimliklerle oluşturulur (aşağıda) |
| 7 | ~~Gizlilik politikası URL'si~~ ✅ | Yayında (2026-12-10): gizlilik https://mnurikahraman.github.io/BallLock/privacy/ · destek https://mnurikahraman.github.io/BallLock/support/ · `docs/PRIVACY-POLICY.md` değişince `pages.yml` siteyi yeniden kurar (`tools/build_site.py`) |
| 8 | **Ekran görüntüleri** | 6,9" (1320 × 2868) iPhone görüntüleri. CI `screenshots` işi artık önce iPhone Pro Max simülatörünü seçer |
| 9 | **TestFlight** | CI işi hazır (`ios.yml` → `testflight`, elle çalıştırılır). Eksik: aşağıdaki dört GitHub Secret |

## Gelir modeli (karar: 2026-12-06)

- **Reklam** (Google AdMob) + **"Reklamsız"** tek seferlik satın alma.
- **Geçiş reklamı** yalnızca oyun bitti kartından çıkarken (TEKRAR DENE / ANA MENÜ): en fazla her 3 oyun bitişinde bir, en az 150 sn arayla, oyuncu en az level 4'e ulaşmışsa. Bölüm ortasında, bölüm bitince ya da günlük kilitte araya reklam girmez.
- **Ödüllü reklam** yalnızca oyuncu isterse: oyun bitince "DEVAM ET · Kısa bir reklam izle · +1 can". Aynı level, skor korunur. Kampanya koşusunda bir kez; günlük kilitte yok (skorlar adil kalsın).
- **Reklamsız** satın alınca: geçiş reklamı yok, devam hakkı reklamsız; onay formu ve izleme izni hiç sorulmaz.
- Banner yok: oyun alanını küçültür ve dokunmaları bozar.
- Kurallar `BallLockCore/AdPolicy.swift` içinde, testli.

## Game Center liderlik tabloları

| Kimlik | Ad (tr) | Tür | Gönderilen değer |
|---|---|---|---|
| `com.balllock.app.highscore` | En Yüksek Skor | Klasik, yüksek olan iyi | Kampanya rekoru (bölüm bitince ve oyun bitince) |
| `com.balllock.app.bestlevel` | En Uzak Level | Klasik, yüksek olan iyi | Ulaşılan en yüksek level |
| `com.balllock.app.daily` | Günlük Kilit | **Yinelenen**, her gün sıfırlanır | O günkü günlük kilit skoru |

Game Center'a giriş isteğe bağlıdır; giriş yapılmazsa skorlar yalnızca cihazda kalır. Rekorlar kartında "LİDER TABLOSU" düğmesi var.

## Mağaza metinleri (tr)

Diğer diller (en, de, es, ar, zh-Hans): `docs/STORE-LISTINGS.md`.

- **Ad:** BALL LOCK (App Store'da ad çakışması hesap açılınca App Store Connect'te kontrol edilir; doluysa "BALL LOCK: Kasa Kilidi")
- **Alt başlık (30):** Tek dokunuşla kasayı aç
- **Kategori:** Oyunlar → Arcade (ikincil: Bulmaca)
- **Yaş sınırı:** 4+ (reklamlar AdMob'da "G" içerik düzeyine ayarlanmalı)
- **Anahtar kelimeler (100):** refleks,zamanlama,tek dokunuş,kilit,kasa,top,ibre,çember,arcade,günlük,boss,hızlı,beceri
- **Tanıtım metni (170):** İbre topun üzerine geldiği an dokun! Kilitleri tek tek aç, boss kasalarını yen, her gün yeni günlük kilitle serini büyüt.

**Açıklama:**

> Ortada metal bir kasa kilidi, çemberin üzerinde toplar ve durmadan dönen bir ibre var. İbre topun üzerindeyken dokun: top patlar, ibre yön değiştirir. Bütün topları patlat, kilit açılsın!
>
> • Tek parmakla oynanır, saniyeler içinde öğrenilir.
> • Altın, buz, çift ve bomba toplar: her biri oyunu değiştirir.
> • Her 5 levelde dönen çemberli boss kilitleri.
> • Her 10 levelde yeni bir kasa teması.
> • Günlük kilit: herkes aynı kilidi açmaya çalışır, serini koru.
> • Game Center liderlik tabloları.
> • Mükemmel vuruşlar, kombolar ve ateş modu.
>
> Oyun ücretsizdir ve reklam içerir. "Reklamsız" tek seferlik satın alımıyla ara reklamlar kalkar.

## App Privacy etiketi (App Store Connect)

AdMob nedeniyle aşağıdakiler beyan edilir (Google'ın güncel rehberiyle son kez karşılaştırılmalı):

| Veri türü | Amaç | Kimliğe bağlı mı | İzleme için mi |
|---|---|---|---|
| Tanımlayıcılar → Cihaz kimliği (IDFA, izin verilirse) | Üçüncü taraf reklam, Analiz | Hayır | **Evet** |
| Kullanım verisi → Ürün etkileşimi | Üçüncü taraf reklam, Analiz | Hayır | Evet |
| Kullanım verisi → Reklam verisi | Üçüncü taraf reklam | Hayır | Evet |
| Konum → Yaklaşık konum (IP'den) | Üçüncü taraf reklam | Hayır | Evet |
| Tanılama → Çökme / performans verisi | Analiz | Hayır | Hayır |

- Uygulamanın kendi kodu veri toplamaz: ilerleme yalnızca cihazda (`UserDefaults`) tutulur, sunucu yoktur.
- Game Center ve satın almalar Apple tarafından işlenir.
- `App/Resources/PrivacyInfo.xcprivacy`: uygulamanın kendi manifesti (UserDefaults, CA92.1). Google SDK kendi manifestini getirir.
- `NSUserTrackingUsageDescription` metni `Support/Info.plist` içinde.

## İnceleme notları (App Review)

- Hesap / giriş yok. Satın alma: Ayarlar → "REKLAMLARI KALDIR"; "SATIN ALIMLARI GERİ YÜKLE" aynı kartta.
- Ödüllü reklam isteğe bağlıdır (oyun bitti kartında DEVAM ET).
- İzleme izni ATT ile sorulur; reddedilirse oyun aynen çalışır.
- Şifreleme: yalnızca sistem şifrelemesi (`ITSAppUsesNonExemptEncryption = false`).

## İkon

`tools/make_icon.py` (Pillow) ikonu kodla çizer → `App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024 × 1024, saydamlık yok). Değiştirmek için betiği düzenleyip yeniden çalıştır.

## TestFlight (CI)

`ios.yml` içindeki `testflight` işi Release sürümünü imzalayıp App Store Connect'e yükler. Yalnızca elle çalışır: Actions → "iOS build & test" → Run workflow → `testflight` işaretli. Yapı numarası CI çalışma numarasıdır; sürüm `project.yml` → `MARKETING_VERSION`.

İmza otomatik yönetilir (sertifika ve profil Apple'ın bulutunda); bunun için API anahtarının **Admin** rolünde olması gerekir.

GitHub → depo → Settings → Secrets and variables → Actions → New repository secret:

| Secret | Nereden |
|---|---|
| `APPLE_TEAM_ID` | developer.apple.com → Membership details → Team ID |
| `ASC_KEY_ID` | App Store Connect → Kullanıcılar ve Erişim → Entegrasyonlar → App Store Connect API → anahtarın Key ID'si |
| `ASC_ISSUER_ID` | Aynı sayfanın üstündeki Issuer ID |
| `ASC_KEY_P8` | İndirilen `AuthKey_XXXX.p8` dosyasının **bütün metni** (BEGIN/END satırları dahil) |

`.p8` dosyası repoya, sohbete ya da log'a girmez; yalnızca Secrets'ta durur. İş bittiğinde runner'daki kopyayı siler.
