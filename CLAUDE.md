# CLAUDE.md — BALL LOCK

Claude Code bu dosyayı her oturumda okur. Kısa tutulur; ayrıntılar `docs/` altında.

## Proje özeti

**BALL LOCK**, tek parmakla oynanan bir refleks / zamanlama oyunudur. Ortada metal bir kasa kadranı var, çemberin üzerinde toplar duruyor ve dönen bir ibre var. İbre bir topun üzerindeyken dokunursun: top patlar, ibre yön değiştirir. Bütün toplar patlayınca kilit açılır ve bölüm biter. Erken ya da geç dokunmak veya topu kaçırmak bir can götürür.

Çıkış noktası, çalışan HTML5 prototipi: [reference/ball-lock-prototype.html](reference/ball-lock-prototype.html). iOS sürümü bu prototipin **davranışını** temel alır ama kendi kimliğini ve farklarını geliştirir (bkz. `docs/PLAN.md` → "Özgünlük").

**Durum (2026-12-05):** Aşama 1 bitti: `BallLockCore` (oyun kuralları), 36 test Windows'ta geçiyor (Swift 6.4.3). Aşama 2 bitti: oynanabilir tek ekran iOS uygulaması GitHub Actions'ta derlendi, 5 uygulama testi geçti. Aşama 3 (efektler, sesler, açılış, menü, ayarlar, rekorlar) yazıldı; Oswald fontu gömüldü (2026-12-07). Aşama 4 (kilit görünümü ve açılma animasyonu, özel toplar, boss kilitleri, kasa temaları, günlük kilit) yazıldı: çekirdekte 63 test geçiyor. Actions'ta derlendi: 16 uygulama ve 63 çekirdek testi geçti. Oyun henüz bir insan tarafından simülatörde/cihazda oynanmadı. Aşama 5 (reklam + "Reklamsız" satın alma, devam hakkı, Game Center, ikon, mağaza belgeleri) yazıldı; TestFlight Apple Developer hesabını bekliyor (`docs/APP-STORE.md`). Depo: `github.com/mnurikahraman/BallLock` (**herkese açık**, Actions ücretsiz).

## Çalışma sözleşmesi

- Kullanıcı Türkçe yazar → **Türkçe yanıt ver**. Kod, tanımlayıcılar ve kod yorumları **İngilizce**; `docs/` ve oyuncuya görünen metinler **Türkçe**.
- Kullanıcının onayı olmadan yeni bir geliştirme aşaması başlatma; belirsizlikte sor.
- Sonuçları dürüst raporla: derlenmeyen ya da test edilmeyen kodu "çalışıyor" diye sunma.
- Kararları `docs/DECISIONS.md`'ye, aşama durumunu `docs/PLAN.md`'ye aynı değişiklikte yaz.
- Ortam: geliştirme bilgisayarı **Windows**. `swift build` / `swift test` yalnızca `Packages/BallLockCore` için burada çalışır (Swift 6.4.3 kurulu). iOS uygulaması `main`'e her gönderimde GitHub Actions'ta (`.github/workflows/ios.yml`, `macos-26`) derlenip test edilir; elle çalıştırmada `simulator_app` seçeneği tarayıcı simülatörleri için `.app` zip'i üretir.

## Teknoloji

| | |
|---|---|
| Dil / araç | Swift 6 (strict concurrency), Xcode 26+, XcodeGen (`project.yml`) |
| Platform | iPhone, dikey; en düşük iOS sürümü `docs/DECISIONS.md`'de |
| Oyun ekranı | SwiftUI `TimelineView(.animation)` + `Canvas` (SpriteKit yok) |
| Menü / pencereler | SwiftUI |
| Ses | Sesler `BallLockCore/Synth` ile kodla üretilir (prototipteki WebAudio tarifleri), uygulama `AVAudioEngine` ile çalar; ses dosyası yok |
| Titreşim | SwiftUI `sensoryFeedback` / `UIImpactFeedbackGenerator` |
| Kalıcılık | `UserDefaults` (Codable kayıt) |
| Test | Swift Testing (`import Testing`) |
| Bağımlılık | Apple framework'leri, yerel paket ve **Google Mobile Ads** (AdMob + UMP, SPM; Aşama 5, kullanıcı onayıyla). Başka SDK eklemeden önce sor |
| Mağaza | StoreKit 2 ("Reklamsız"), GameKit (liderlik tabloları); servisler `App/Services/` içinde protokol arkasında |

## Mimari (özet)

```
App/ (SwiftUI, iOS)                              Packages/BallLockCore (saf Swift, Foundation yok/az)
  GameScreen (TimelineView+Canvas) ─▶ GameModel ─▶ LevelConfig · LevelGenerator · Judge · Scoring
  Menu / Overlays                     (@Observable)  GameSession (durum makinesi, saat dışarıdan)
                                        ├─ SoundEngine (AVAudioEngine)
                                        ├─ Haptics
                                        └─ ProgressStore (UserDefaults)
```

- **BallLockCore** UI, SwiftUI ya da UIKit import etmez. Bütün oyun kuralları (açı matematiği, zamanlama aralığı, isabet/ıska kararı, puan, kombo, can, bölüm üretimi) buradadır ve Windows'ta test edilir.
- Zaman **dışarıdan verilir** (`advance(dt:)`, `tap(at:)`), çekirdek `Date()` ya da sistem saati okumaz. Rastgelelik enjekte edilen bir `RandomNumberGenerator` ile yapılır; testlerde tohumlu üreteç kullanılır.
- Dokunma, dokunmanın **gerçek anına** göre değerlendirilir (prototipteki `onTap(timeStamp)` davranışı korunur).

## Pazarlıksız kurallar

- Oyun 120 Hz ProMotion'da ve 60 Hz'de aynı hissettirmeli: fizik `dt` ile ilerler, kare hızına bağlı sabit yok.
- Prototipteki dengeleme (`levelCfg`) çekirdeğe birebir taşınır ve testle sabitlenir; değişiklik `docs/DECISIONS.md`'ye yazılır.
- `@Observable` kullanılır; `ObservableObject`/`@Published` yok. Force unwrap, `try!`, `as!` test dışında yok. `print` yok, `os.Logger` var.
- Reduce Motion açıkken sarsıntı ve flaş efektleri yumuşatılır. Yalnızca ikon olan düğmelerde erişilebilirlik etiketi, en az 44 pt dokunma alanı.
- Oyuncuya görünen metinler Türkçe ve doğrudan `Text("…")` içinde.
- Başka bir oyunun adı, logosu, görseli ya da sesi kullanılmaz.
- Reklam / analitik / üçüncü taraf SDK eklemeden önce kullanıcıya sorulur.
- Çekirdekteki her kural için test yazılır; `swift test` her değişiklikte çalıştırılır ve sonuç gerçek çıktıyla raporlanır.

## Derleme ve test

```bash
# Çekirdek paket (Windows / macOS)
cd Packages/BallLockCore && swift test

# iOS uygulaması (yalnızca macOS)
brew install xcodegen && xcodegen generate
xcodebuild -project BallLock.xcodeproj -scheme BallLock \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

## Belge dizini

| Dosya | İçerik |
|---|---|
| `docs/PLAN.md` | Oyun tasarımı, prototipten taşınanlar, özgünlük, aşamalar |
| `docs/DECISIONS.md` | Karar günlüğü ve açık sorular |
| `docs/APP-STORE.md` | Gelir modeli, liderlik tabloları, mağaza metinleri, gizlilik etiketi, yayın engelleri |
| `web/index.html` | Oyunun tarayıcı sürümü (test için; kurallar çekirdekten elle aktarıldı) |
| `docs/PRIVACY-POLICY.md` | Gizlilik politikası taslağı (yayımlanacak metin) |
| `reference/ball-lock-prototype.html` | Davranış referansı olan HTML5 prototip |
