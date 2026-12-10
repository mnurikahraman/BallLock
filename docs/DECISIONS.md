# Karar günlüğü

## 2026-12-05 — Platform: iOS, SwiftUI
Kullanıcı iOS + SwiftUI'yi seçti. Oyun ekranı SpriteKit yerine `TimelineView(.animation)` + `Canvas` ile çizilir. Gerekçe: sahne basit (bir çember, en fazla 9 top, bir ibre, parçacıklar). Prototip de tek bir 2D canvas kullanıyor. Böylece tek UI teknolojisi kalır ve ek bağımlılık gerekmez.

## 2026-12-05 — Oyun kuralları saf Swift paketinde
Kurallar `Packages/BallLockCore` içinde tutulur. Saat ve rastgelelik dışarıdan verilir. Gerekçe: geliştirme Windows'ta yapılıyor, bu paket burada `swift test` ile doğrulanabiliyor. Ayrıca kare hızından bağımsız, deterministik testler yazılabiliyor.

## 2026-12-05 — Çekirdek API: olay listesi döndüren değer tipi
`GameSession` bir `struct`'tır. `tap(at:)` ve `advance(to:)` bir `[GameEvent]` listesi döndürür: `started`, `hit`, `miss(early/late/passed)`, `levelCleared`, `gameOver`. Uygulama efekt, ses ve titreşimi bu olaylardan üretir; kurallar görselden habersizdir. Bölüm düzeni `LevelLayout` (açılar + yön) olarak dışarıdan da verilebilir. Bu, testleri ve ileride elle tasarlanacak bölümleri ya da günlük kilidi (tohumlu `SeededGenerator`) mümkün kılar.

Prototipten bilerek korunan davranışlar:
- `advance` bir çağrıda en fazla 0,05 sn ilerler. Takılan karelerde kalan süre atlanır, ibre ışınlanmaz.
- Dokunma en fazla 34 ms geriye alınarak değerlendirilir. Dokunmanın kendisi ibreyi ilerletirken "KAÇTI" kontrolü yapmaz.
- İbreden 1,2 radyandan daha geride kalan top "kaçtı" sayılmaz.

Prototipten farkı: menüdeki demo, topun büyüme animasyonunu kendi `elapsed` sayacından hesaplar (`spawnProgress`). Sonuç prototiple aynıdır.

## 2026-12-05 — iOS 17 ve GitHub Actions
Kullanıcı en düşük sürüm olarak **iOS 17**'yi ve derleme için **GitHub Actions**'ı seçti. Uygulama `macos-26` üzerinde Xcode 26 ile derlenir. Çekirdek paket Linux'ta (`swift:6.2`) test edilir. Elle tetiklenen `simulator_app` seçeneği, Mac olmadan tarayıcıda denemek için imzasız bir simülatör `.app` zip'i üretir.

## 2026-12-05 — Çekirdekteki `Angle` → `DialMath`
SwiftUI'nin `Angle` tipiyle ad çakışmasını önlemek için yeniden adlandırıldı.

## 2026-12-05 — Kare çizimi ve dokunma (Aşama 2)
- Kadran `TimelineView(.animation)` + `Canvas` ile çizilir. Kural simülasyonu `onChange(of: zaman)` içinde `GameModel.tick` ile ilerler.
- Çizim bir değer anlık görüntüsünden (`DialFrame`) yapılır. İbre, son simülasyon anından o karenin zamanına kadar ileri hesaplanır (en fazla `maxStep`). Böylece ekran, dokunmayı değerlendiren saatin bir kare gerisinde kalmaz ve `Canvas` modele dokunmaz.
- Kare başına değişen durum `@ObservationIgnored` tutulur. SwiftUI görünümleri yalnızca HUD ya da pencere değişince yeniden çizilir.
- Dokunma, parmak ekrana **değdiği an** sayılır (`DragGesture(minimumDistance: 0)`'ın ilk `onChanged` çağrısı). Zaman damgası olarak `value.time` kullanılır. Hem kareler hem dokunmalar `Date.timeIntervalSinceReferenceDate` ölçeğindedir. Gelecek zamanlı dokunma şimdiki zamana kısılır.
- Bilinen sınırlama: bir parmak ekrandayken ikinci parmak yeni dokunma sayılmaz. Gerekirse Aşama 3'te UIKit dokunma köprüsüyle çözülür.
- "Yeni rekor" rozeti, rekor o oyun (run) içinde kırıldıysa gösterilir. Prototipte yalnızca son bölümde kırılan rekor sayılıyordu.

## 2026-12-05 — Aşama 3: sesler, efektler, ekranlar
- **Sesler** prototipteki WebAudio tariflerinin birebir karşılığıdır. Osilatör, zarf, perde kayması ve band geçiren gürültü `BallLockCore/Synth` içinde saf Swift ile üretilir ve Windows'ta test edilir. Uygulama ilk kullanımda 21 sesi (15 kombo perdesi ve 6 efekt) PCM tampona çevirir ve 8 sesli bir `AVAudioPlayerNode` havuzunda çalar. Gerçek zamanlı ses iş parçacığında kod çalışmaz. Oturum `.ambient` kipindedir: sessiz düğmesine uyar ve oyuncunun müziğinin üstüne karışır.
- **Efektler** (`DialEffects`) kadran birimleriyle (yarıçap 1) tutulur, böylece ekran boyutundan bağımsızdır. Parçacık sayısı en fazla 500'dür (prototipte 700). Sarsıntı, zamandan türetilen belirlenimci bir titremedir; bu sayede kare saf bir fonksiyon olarak kalır.
- **Reduce Motion** açıkken sarsıntı kapanır, kırmızı flaş ve bölüm sonu halka parlaması yarıya iner, açılış ekranındaki dönme ve düğme nabzı durur.
- **Titreşim** ayarı `sensoryFeedback(trigger:_:)` ile uygulanır: isabette hafif darbe, ıskada hata, bölüm sonunda başarı titreşimi.
- **Reklam şeridi** prototipteki yer tutucuya rağmen eklenmedi; gelir modeli kararı bekleniyor.
- **Oswald fontu** henüz yok, yerine sistemin dar kalın fontu (`.width(.condensed)`) kullanılıyor. Font dosyasını (SIL OFL lisanslı) indirip uygulamaya gömmek için kullanıcı onayı gerekiyor.
- Ayarlardaki anahtarlar `Toggle` değil, prototipteki hap biçiminde özel düğmelerdir; erişilebilirlikte "anahtar" olarak duyurulur.
- "Kayıtlardan devam" düğmesi "DEVAM ET · LEVEL n" biçimindedir. Böylece Türkçe ek uyumu sorunu ("2'DEN", "3'TEN") ortadan kalkar.

## 2026-12-06 — Aşama 4: özgünlük
Kullanıcı bütün adayları seçti ve iki şey daha istedi: "oyunu sürükleyici yap" ve "çemberi kilit gibi yap, bölüm geçince kilit açılma animasyonu olsun". Kurallar `docs/PLAN.md` bölüm 4'te.

Alınan kararlar:
- **Dönen çember:** Çekirdek, açıları çemberin kendi çerçevesinde tutar (`needleAngle`, `Ball.angle`). Çemberin dönüşü yalnızca `ringAngle`'a eklenir. İbre bu çerçevede `yön·hız − dönme` ile ilerler. Böylece isabet aralığı ve "kaçtı" kontrolü değişmedi; ekran açısı `worldAngle` ile hesaplanır.
- **Çift top:** İlk vuruştan sonra ibre yön değiştirir ve hemen topun aralığından uzaklaşır. Kural değişmeseydi bu anında "KAÇTI!" sayılırdı. Bu yüzden top, ibre aralığından çıkana kadar korunur (`isGuarded`). Hızlı bir ikinci dokunuş da bu topu vurmaz, ıska sayılır.
- **Bomba:** Bomba hedef değildir: `aliveCount` ve HUD'daki "TOP" sayısı bombaları saymaz. Bombaya dokunmak `.miss(.bomb)` olur.
- **Yeni türlerin ilk leveli** boss levelleriyle (5, 10) çakışmasın diye 3, 4, 7, 8 seçildi.
- **Günlük kilit:** Gün numarası 2000-01-01'den bu yana geçen günlerdir; oyuncunun yerel tarihine göre hesaplanır (Gregoryen takvim). Günlük skor kampanya rekoruna yazılmaz ve kampanya levelini değiştirmez.
- **Kilit kolu** çizim için kadranın yukarısında yer ister. Kadran yarıçapı `min(genişlik·0,41, yükseklik·0,33)` oldu ve merkez biraz aşağı kaydı. Menüdeki "DOKUN!" balonu sola alındı.
- **Kasa teması** her 10 levelde bir değişir. Günlük kilit, gün numarasına göre bir tema seçer.

## 2026-12-06 — GitHub Actions durdu
Aşama 4 gönderiminde Actions işleri başlamadı. Gerekçe: "recent account payments have failed or your spending limit needs to be increased". Özel depoda macOS dakikaları ücretlidir. Aşama 4'ün iOS kodu bu yüzden henüz derlenmedi.

## 2026-12-06 — Depo herkese açık
Kullanıcının isteğiyle `mnurikahraman/BallLock` herkese açık yapıldı. Böylece Actions ücretsiz çalışıyor. Commit geçmişi, yazar e-postası da dahil, artık herkes tarafından görülebilir. Depoda gizli anahtar ya da sertifika yok, olmamalı da (`.gitignore`).

## Aşama 5 kararları (2026-12-06)

- **Gelir modeli: reklam + "Reklamsız".** Kullanıcı seçti. Google Mobile Ads (AdMob) SPM paketi eklendi; projedeki ilk üçüncü taraf bağımlılık. Google'ın onay aracı (UMP) paketle birlikte gelir. Kullanıcı reklamı açıkça istedi (CLAUDE.md "üçüncü taraf SDK eklemeden önce sor" kuralı karşılandı).
- **Reklam yerleşimi:** banner yok; geçiş reklamı yalnızca oyun bitti kartından çıkarken (her 3 oyun bitişinde bir, 150 sn arayla, level 4'ten sonra); ödüllü reklam yalnızca isteğe bağlı "DEVAM ET" için (kampanya koşusunda bir kez, +1 can, skor korunur). Günlük kilitte devam yok. Kurallar `AdPolicy` içinde, testli.
- **"Reklamsız" (com.balllock.app.removeads, Non-Consumable):** geçiş reklamlarını kaldırır ve devam hakkını reklamsız yapar. Sahipleri için reklam SDK'sı hiç başlatılmaz (onay formu ve ATT sorusu da çıkmaz).
- **Sıra:** UMP onayı → ATT izni → SDK başlatma → reklam yükleme. Onay alınamazsa reklam istenmez.
- **Test ve ekran görüntüsü modları** reklamsız, satın almasız ve Game Center'sız çalışır (`NoAds`, `NoPurchases`, `NoLeaderboards`).
- **Game Center:** üç liderlik tablosu (rekor, en uzak level, günlük yinelenen). Giriş isteğe bağlı.
- **İkon** kodla çizilir (`tools/make_icon.py`, Pillow).
- **Şu an Google'ın test reklam kimlikleri** kullanılıyor; gerçek kimlikler AdMob hesabı açılınca girilecek.

## 2026-12-07

- **Oswald gömüldü.** Kullanıcı "mağaza dışındakileri yap" dedi; Oswald Medium, SemiBold ve Bold (SIL OFL 1.1, `googlefonts/OswaldFont`) `App/Resources/Fonts/` altına kondu, lisans `OFL.txt` yanında. `Font.display` artık Oswald kullanır ve Dynamic Type ile ölçeklenir.
- **Oynanabilir link için web sürümü.** Appetize kullanıcının hesabını gerektirdiği için oyunun tarayıcı sürümü yazıldı (`web/index.html`) ve claude.ai artifact'i olarak yayımlandı (yalnızca sahibine açık; paylaşmak kullanıcıya kalmış). iOS uygulamasının yerini tutmaz; farklar `docs/PLAN.md` → "Web sürümü".

## 2026-12-08 — Neon görsel

- Kullanıcının verdiği görsele göre web ve iOS görünümü yenilendi:
  - krom çentikli çember, kırmızı/mavi neon kenar, krom göbek;
  - köşeleri kesik HUD panelleri, parlak mavi yuvarlak düğmeler;
  - ışık huzmeleri, menüde dokunan el.
- Asma kilit kolu ve anahtar deliği kaldırıldı; bölüm bitişi çemberin altın rengi parlamasıyla gösteriliyor.
- Görseldeki alt **banner reklam alanı eklenmedi**: Aşama 5'te "banner yok" kararı verilmişti (oyun alanını küçültür, yanlış dokunmaya yol açar). Kullanıcı 2026-12-08'de onayladı: banner olmayacak.
- Kapsam yalnızca görünüm: oyun kuralları, zorluk ve skor değişmedi.

## 2026-12-09 — Vuruş aralığı, bölüm listesi, lider tablosu

- **Vuruş aralığı yaklaşık %30 genişletildi** (kullanıcı onayladı): yarı-aralık `max(0.08, 0.13 − 0.00325·(L−1))` sn, üst sınır 2,8 top açısı. 1. levelde ±100 ms yerine ±130 ms. En hızlı levellerde ±55 ms yerine yaklaşık ±65–73 ms. Appetize'daki "zor patlıyor" şikâyetinin asıl kaynağı yayının görüntü/dokunma gecikmesi; kod dokunmayı parmağın değdiği anla ölçüyor. Web sürümü de aynı formülü kullanıyor.
- **Bölüm listesi**: her levelin en iyi yıldızı `PlayerProgress.levelStars` içinde saklanıyor. Yalnızca ulaşılan leveller (`bestLevel`'e kadar) seçilebiliyor; ileri atlanamıyor.
- **Lider tablosu = Game Center** (kullanıcı seçti): ayrı kullanıcı adı/şifre, sunucu ya da kişisel veri tutulmuyor. Kullanıcı adı Game Center takma adıdır. Kendi sunucumuz seçeneği (gizlilik metni, isim filtresi, hile önlemi, hesap gerektirir) reddedildi. Tablo oyunun içinde kendi tasarımımızla gösteriliyor (`GKLeaderboard.loadEntries`, ilk 25). İlk açılışta bir kez "Hoş geldin" kartı çıkar.
- Lider tabloları App Store Connect'te kurulana kadar (Apple Developer hesabı) gerçek veri gelmez. Simülatörde/Appetize'da kart "giriş yap" ya da "yüklenemedi" gösterir.

## 2026-12-10 — Web sürümüne ortak lider tablosu

- Web sürümünde Game Center yok. Lider tablosu, artifact'ın kendi veritabanında (`db`, koleksiyon `board`) tutuluyor. Her oyuncunun tek bir belgesi var: takma ad, rekor, en iyi level, günün skoru. Kimlik, Claude'un verdiği opak kullanıcı kimliği; e-posta ya da gerçek ad saklanmıyor.
- Kurallar: herkes okuyabilir, herkes yalnızca kendi belgesini yazabilir (`board/{self}`), sahip hepsini düzenleyebilir/silebilir. Yalnızca görüntüleme izni olanlar tabloyu görür ama skor gönderemez.
- Takma ad oyuncu tarafından yazılır (en çok 16 karakter, kontrol karakterleri ve `<>` atılır). İsim filtresi yok; uygunsuz kayıtları sahip silebilir.
- Hile önlemi yok: skorlar tarayıcıdan geliyor. Arkadaşlar arası test için kabul edildi; iOS sürümünde Game Center kalıyor.
- Sayfa claude.ai dışında açılırsa (yerel dosya) ortak tablo yerine "yalnızca Claude'da çalışır" notu ve kendi rekorların gösterilir.

## 2026-12-10 — Gizlilik sitesi ve TestFlight hazırlığı

- **Geliştirici / veri sorumlusu:** Nuri Kahraman; iletişim nuriikahramann@gmail.com (kullanıcı verdi, herkese açık yayımlanmasını onayladı).
- **Site GitHub Pages'te** (`mnurikahraman.github.io/BallLock`): ana sayfa, gizlilik, destek. Gizlilik sayfası `docs/PRIVACY-POLICY.md`'den üretilir, ikisi ayrışmaz.
- `app-ads.txt` alan adı kökünde olmalı; `github.io/BallLock` alt yol olduğu için yetmez. AdMob açılınca `mnurikahraman.github.io` deposu ya da kendi alan adı gerekecek.
- **TestFlight CI işi** önceden yazıldı; Apple hesabı ve telefon hazır olunca yalnızca Secrets eklenecek. Otomatik imza + API anahtarı (Admin rolü), elle tetiklenir.

## 2026-12-10 — Çok dilli, dünya geneli yayın

- **Kullanıcı kararı:** oyun dünya genelinde yayımlanacak. Diller: Türkçe (kaynak), İngilizce, Almanca, İspanyolca, Arapça, Basitleştirilmiş Çince.
- Metinler `App/Resources/Localizable.xcstrings` içinde (kaynak dil `tr`, 148 anahtar + gün/yıldız sayıları için çoğul biçimler). Katalog `tools/strings_table.py` tablosundan `tools/build_strings.py` ile üretilir; betik her anahtarın `App/` içinde gerçek bir metne karşılık geldiğini denetler. Windows'ta Xcode olmadığı için anahtarlar elle tutuluyor; Xcode'da açılınca katalog yeniden senkronlanabilir.
- İzleme izni metni `InfoPlist.xcstrings` ile çevrildi. Mağaza metinleri ve Game Center/satın alma adları: `docs/STORE-LISTINGS.md`. İngilizce gizlilik politikası: `docs/PRIVACY-POLICY.en.md` → sitede `/privacy/en/`.
- Arapça sağdan sola: SwiftUI düzeni kendisi aynalar; kadran (Canvas) aynalanmaz, ibre her dilde aynı yöne döner. Öğretici oklar RTL'de ters çevrilir.
- Oswald fontunda Arapça ve Çince harf yok; iOS bu harfleri sistem fontuyla gösterir.
- Çeviriler ana dili olan biri tarafından gözden geçirilmedi; yayından önce özellikle Arapça ve Çince kontrol ettirilmeli.
- Web sürümü yalnızca Türkçe kaldı.

## Açık sorular (kullanıcı karar verecek)

1. ~~En düşük iOS sürümü~~ → iOS 17 (karar verildi).
2. ~~Gelir modeli~~ → reklam + "Reklamsız" satın alma (2026-12-06).
3. ~~Oyun adı~~ → "BALL LOCK" kalıyor; çakışma App Store Connect'te kontrol edilecek (2026-12-06).
7. **Apple Developer hesabı ve AdMob hesabı:** henüz yok. Açılınca `docs/APP-STORE.md` → "Yayın engelleri".
4. ~~Özgünlük özellikleri~~ → hepsi (Aşama 4).
6. ~~Actions ödemesi~~ → depo herkese açık yapıldı.
5. ~~Derleme~~ → GitHub Actions; depo herkese açık (2026-12-06).
