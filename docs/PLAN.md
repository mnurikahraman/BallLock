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
| Zamanlama yarı-aralığı | `max(0.06, 0.1 − 0.0025·(L−1))` s → açıya çevrilir, `[1.05·topAçısı, 2.1·topAçısı]` aralığına sıkıştırılır |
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

1. **Açılış (splash):** logo + dönen kadran.
2. **Menü:** kendi kendine oynayan demo kadran, 3 adımlık "nasıl oynanır" kartları, BAŞLA (kalınan level), ses, rekorlar, ayarlar.
3. **Oyun:** üstte HUD (kalan top, level, en yüksek skor), canlar, duraklat; ortada kadran; altta skor ve kombo.
4. **Pencereler:** Duraklatıldı · Bölüm tamamlandı (yıldız, istatistik) · Oyun bitti (yeni rekor rozeti) · Ayarlar (ses, titreşim, ilerlemeyi sıfırla) · Rekorlar.
5. Uygulama arka plana geçince oyun otomatik duraklar.

## 4. Özgünlük (mağaza için gerekli)

Temel mekanik bilinen bir türden geliyor. App Store'da "kopya" sayılmamak için kendi farklarımız olmalı. Adaylar (kullanıcı seçecek):

- **Özel toplar:** altın top (çift puan), buz top (ibreyi kısa süre yavaşlatır), çift top (iki dokunuş ister), bomba top (dokunma, kaçır).
- **Kasa temaları / dünyalar:** her 10 levelde yeni kasa görünümü ve renk paleti.
- **Elle tasarlanmış bölümler:** rastgele üretimin yanında, desenli "boss kilitleri".
- **Günlük kilit:** herkese aynı tohumla üretilen günlük bölüm + Game Center liderlik tablosu.

## 5. Aşamalar

| Aşama | İçerik | Nerede doğrulanır | Durum |
|---|---|---|---|
| **0. Kurulum** | Klasör, CLAUDE.md, plan, prototip referansı | — | ✅ |
| **1. Çekirdek** | `BallLockCore`: açı matematiği, LevelConfig, LevelGenerator, GameSession (durum makinesi, isabet/ıska, kombo, puan, can, bonus, yıldız), DemoPlayer, PlayerProgress; 36 test | Windows `swift test` | ✅ 2026-12-05 |
| **2. iOS iskeleti** | `project.yml`, App, GameModel, Canvas ile kadran/top/ibre çizimi, dokunma, HUD, duraklat / bölüm bitti / oyun bitti pencereleri, kayıt, temel titreşim; GitHub Actions | macOS derlemesi | ✅ 2026-12-05 (Actions'ta derlendi; 5 uygulama + 36 çekirdek testi geçti; cihazda/simülatörde elle oynanmadı) |
| **3. Cila** | Parçacık efektleri, sarsıntı, sesler (AVAudioEngine), titreşim, HUD, menü, pencereler, kayıt, açılış ekranı, Oswald fontu gömülü | Simülatör / cihaz | 🟡 Oswald fontu dışında bitti; Actions'ta derlendi (13 uygulama + 43 çekirdek testi geçti); elle oynanmadı |
| **4. Özgünlük** | Bölüm 4'ten seçilen özellikler | Simülatör / cihaz | ⏳ |
| **5. Mağaza** | Gelir modeli, Game Center, uygulama ikonu, gizlilik etiketi, ekran görüntüleri, TestFlight | TestFlight | ⏳ |
