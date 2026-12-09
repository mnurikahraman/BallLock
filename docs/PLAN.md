# BALL LOCK — Plan

## 1. Oyun özeti

- Kadranın (metal çember) üzerinde N top var. Ortadaki ibre sabit hızla döner.
- Oyuncu ekrana dokunur. İbreye en yakın canlı top zamanlama aralığı (`win`) içindeyse **isabet** olur: top patlar, ibre **yön değiştirir**, hız biraz artabilir (`ramp`).
- Aralık dışındaysa **ERKEN!** ya da **GEÇ!** sayılır. Top dokunulmadan aralığın dışına çıkarsa **KAÇTI!** sayılır. Her ıska 1 can götürür, kombo sıfırlanır. Bölüm başında 3 can vardır.
- Bütün toplar patlayınca **KİLİT AÇILDI**: bölüm bonusu eklenir, kalan cana göre 1–3 yıldız verilir, sonraki level açılır.

## 2. Prototipten birebir taşınacaklar (davranış sözleşmesi)

| Kural | Prototipteki değer |
|---|---|
| Hız | `min(1.4 + 0.1·(L−1), 3.0)` rad/s |
| Bölüm içi hızlanma | L ≥ 4: `min(0.01 + 0.004·(L−4), 0.035)` / isabet; üst sınır `min(hız·1.2, 3.4)` |
| Zamanlama yarı-aralığı | `max(0.08, 0.13 − 0.00325·(L−1))` s → açıya çevrilir, `[1.05·topAçısı, 2.8·topAçısı]` aralığına sıkıştırılır (2026-12-09'da yaklaşık %30 genişletildi) |
| Mükemmel | `max(win·0.32, 0.022)` rad |
| Top sayısı | L ≤ 3: L+3; sonra `min(9, 6 + ⌊(L−3)/2⌋)`; aralık kısıtıyla sınırlanır |
| Level 1 | 4 top, eşit aralıklı (0°, 90°, 180°, 270°) |
| Başlangıç yönü | L ≥ 6 ise %50 ters |
| İbrenin başladığı yer | Toplar arasındaki en büyük boşluğun ortası |
| Puan | 100 + mükemmelse 100 + `min(kombo−1, 20)·20` |
| Bölüm bonusu | `250·L + can·150` |
| Dokunma | Dokunmanın gerçek zaman damgasıyla değerlendirilir (en fazla 34 ms geriye) |

Bu tablo `BallLockCore` testlerinde sabitlenir.

## 3. Ekranlar

1. **Açılış (splash):** logo + dönen kadran. İlk açılışta **Hoş geldin** kartı: Game Center takma adı gösterilir (yoksa "Game Center ile giriş"); giriş yapmadan da oynanır.
2. **Menü:** kendi kendine oynayan demo kadran, 3 adımlık "nasıl oynanır" kartları, günlük kilit, **Bölümler** ve **Lider tablosu** düğmeleri, BAŞLA (kalınan level), ses, rekorlar, ayarlar.
3. **Oyun:** üstte HUD (kalan top, level, en yüksek skor), canlar, duraklat; ortada kadran; altta skor ve kombo.
4. **Pencereler:** Duraklatıldı · Bölüm tamamlandı (yıldız, istatistik) · Oyun bitti (yeni rekor rozeti) · Ayarlar (ses, titreşim, ilerlemeyi sıfırla) · Rekorlar · **Bölümler** (10'arlı bölümler; ulaşılan her level en iyi yıldızıyla seçilip yeniden oynanır, sonraki bölüm kilitli görünür) · **Lider tablosu** (Game Center'dan ilk 25 + oyuncunun kendi sırası; Skor / Level / Günlük sekmeleri, oyunun kendi tasarımıyla).
5. Uygulama arka plana geçince oyun otomatik duraklar.

## 4. Özgünlük (Aşama 4, kullanıcı hepsini seçti)

**Kilit görünümü** (2026-12-08'de kullanıcının neon görseline göre yenilendi). Kadran:
- Çentikli krom bir çember; dış kenarında solda kırmızı, sağda mavi neon çizgi.
- Göbekte krom bir kapak; ibre mavi ve parlıyor.
- Arka planda köşelerden çapraz ışık huzmeleri ve kıvılcımlar.

Bölüm başında "klak" sesi gelir. Bölüm bitince çember altın rengi parlar ve kıvılcımlar çıkar (eski asma kilit kolu ve anahtar deliği kaldırıldı).

Menü:
- Üst topa dokunan bir el ve "İbre topa geldiğinde DOKUN!" balonu.
- 3 adımlı nasıl oynanır kartları.
- Ses ve rekor için yuvarlak mavi düğmeler, aralarında altın BAŞLA.

HUD panelleri köşeleri kesik ve mavi kenarlı.

**Özel toplar** (`BallKind`). Her tür ilk kez çıktığı levelde mutlaka bulunur ve hazır ekranında "YENİ: …" diye tanıtılır.

| Tür | İlk level | Kural |
|---|---|---|
| Altın | 3 | Puan ×2 |
| Buz | 4 | İbre 2,5 sn boyunca %55 hızla döner, kadran buzlanır |
| Çift | 7 | İki vuruş ister. İlk vuruşta çatlar ve ibre döner; ibre topun aralığından çıkana kadar o top ne vurulur ne "kaçtı" sayılır |
| Bomba | 8 | Dokunursan can gider ve bomba patlar, ibre dönmez. Geçmesine izin vermek serbesttir. Bölümü bitirmek için patlatılması gerekmez; bölüm bitince etkisiz hâle gelir |

Özel top sayısı: L ≥ 3 için `min((topSayısı−1)/2, 1 + (L−3)/4)`. Bir bölümde en fazla 2 bomba olur ve en az 3 hedef top kalır.

**Boss kilitleri** (`BossLock`). Her 5. level bir boss'tur. Toplar elle tasarlanmış desende dizilir ve **çember döner**: toplar ve ibre birlikte dönerken ibre kendi hızını korur. Desenler sırayla değişir: Çark (5), Altın Taç (10), İkizler (15), Mayın Tarlası (20), sonra baştan. Dönme hızı `min(0,25 + 0,03·k, hız·0,3)` rad/sn'dir ve yönü her boss'ta değişir. Boss bonusu ×2'dir.

**Kasa temaları** (`VaultTheme`). Her 10 level bir bölümdür (`LevelConfig.chapter`) ve kendi renk paleti vardır: Gece Mavisi, Zümrüt, Ametist, Kor, Altın Kasa. Yeni bölüme geçerken "YENİ KASA: …" rozeti çıkar ve arka plan yumuşak geçişle değişir.

**Günlük kilit** (`DailyLock`). Herkese aynı tohumla üretilen günlük bölümdür: level 6–12 arası, dönen çember. Yerel takvim gününe göre değişir. Tekrar oynanabilir; günün en iyi skoru ve yıldızı saklanır. Kilit açılan ardışık günler **seri** olur. Skoru Game Center'ın günlük tablosuna gider.

**Sürükleyicilik.** Kombo 6'dan sonra "ateş" modu başlar: halonun etrafında altın bir nabız atar, ibre altına döner. Yeni türler için sesler eklendi (kilit kapanma ve açılma, altın, buz, çatlama, bomba). Bomba patlaması büyük ve kırmızıdır.

## 5. Aşamalar

| Aşama | İçerik | Nerede doğrulanır | Durum |
|---|---|---|---|
| **0. Kurulum** | Klasör, CLAUDE.md, plan, prototip referansı | — | ✅ |
| **1. Çekirdek** | `BallLockCore`: açı matematiği, LevelConfig, LevelGenerator, GameSession (durum makinesi, isabet/ıska, kombo, puan, can, bonus, yıldız), DemoPlayer, PlayerProgress; 36 test | Windows `swift test` | ✅ 2026-12-05 |
| **2. iOS iskeleti** | `project.yml`, App, GameModel, Canvas ile kadran/top/ibre çizimi, dokunma, HUD, duraklat / bölüm bitti / oyun bitti pencereleri, kayıt, temel titreşim; GitHub Actions | macOS derlemesi | ✅ 2026-12-05 (Actions'ta derlendi; 5 uygulama + 36 çekirdek testi geçti; cihazda/simülatörde elle oynanmadı) |
| **3. Cila** | Parçacık efektleri, sarsıntı, sesler (AVAudioEngine), titreşim, HUD, menü, pencereler, kayıt, açılış ekranı, Oswald fontu gömülü | Simülatör / cihaz | 🟡 Bitti (Oswald 2026-12-07 gömüldü); Actions'ta derlendi (13 uygulama + 43 çekirdek testi geçti); elle oynanmadı |
| **4. Özgünlük** | Kilit görünümü + açılma animasyonu, özel toplar, boss kilitleri, kasa temaları, günlük kilit + seri, kombo ateşi | Simülatör / cihaz | 🟡 Actions'ta derlendi: 16 uygulama ve 63 çekirdek testi geçti, ekran görüntüleri ve video çekildi (2026-12-06). Elle oynanmadı |
| **5. Mağaza** | Reklam (AdMob + onay + ATT) ve "Reklamsız" satın alma, oyun bitince devam hakkı, Game Center liderlik tabloları, uygulama ikonu, gizlilik manifesti ve etiketi, mağaza metinleri, gizlilik politikası taslağı; TestFlight | TestFlight | 🟡 Kod ve belgeler yazıldı (2026-12-06). TestFlight, gerçek AdMob kimlikleri ve App Store Connect kurulumu Apple Developer hesabını bekliyor: `docs/APP-STORE.md` |

## Web sürümü (test için)

`web/index.html`: oyunun tek dosyalık tarayıcı sürümü (2026-12-07). Amaç, Mac ya da hesap gerektirmeden oyunun hissini denemek. Kurallar `BallLockCore`'dan elle aktarıldı (LevelConfig, bölüm üretimi, özel toplar, boss desenleri, çember dönüşü, isabet/ıska/geçiş, puan, kombo, yıldız). Kilit görünümü, açılma animasyonu, kasa temaları, günlük kilit, seri, rekorlar ve devam hakkı da var.

Bölüm listesi web sürümünde de var (en iyi yıldızlar o tarayıcıda saklanır). Farklar: reklam ve satın alma yok (devam hakkı ücretsiz), Game Center yok; lider tablosu (SKOR / LEVEL / GÜNLÜK) artifact veritabanında ortak tutulur ve oyuncu bir takma ad yazar, ilerleme yalnızca o tarayıcıda saklanır. Günlük kilidin dizilişi iOS sürümüyle aynı değil (rastgele sayı üreteci farklı). Sesler basit WebAudio tonlarıdır.

Test: adresin sonuna `#auto` (ya da `#auto-15`, `#auto-daily`) eklenirse oyun kendi kendine oynar. Kuralların asıl kaynağı Swift çekirdeğidir; web sürümü testli değildir.

