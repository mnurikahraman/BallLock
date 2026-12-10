import SwiftUI

/// Dimmed backdrop + neon-edged card shared by every overlay.
struct OverlayCard<Content: View>: View {
    @ViewBuilder let content: Content

    private var stack: some View {
        VStack(spacing: Spacing.m) {
            content
        }
        .padding(Spacing.xl)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            // Scroll only when the card does not fit (large Dynamic Type, small phones).
            ViewThatFits(in: .vertical) {
                stack
                ScrollView { stack }
            }
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: Radius.overlay)
                    .fill(LinearGradient(colors: [Color(hex: 0x101C40), Color(hex: 0x070C20)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.overlay)
                    .stroke(
                        LinearGradient(colors: [Palette.red, Color(hex: 0x7A5CFF), Palette.blue], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 2
                    )
            )
            .shadow(color: Color(hex: 0x5078FF).opacity(0.4), radius: 22)
            .padding(Spacing.xl)
        }
    }
}

/// Pause, level-cleared and game-over cards.
struct GameOverlayView: View {
    let overlay: GameOverlay
    let model: GameModel

    var body: some View {
        OverlayCard {
            switch overlay {
            case .paused:
                Text("DURAKLATILDI")
                    .font(.display(.largeTitle))
                    .foregroundStyle(Palette.ink)
                Text("Level \(model.hud.level) · Skor \(model.hud.score.formatted())")
                    .font(.display(.headline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                Button("DEVAM ET") { model.continueFromOverlay() }
                    .buttonStyle(PrimaryButtonStyle())
                Button("BÖLÜMÜ YENİDEN BAŞLAT") { model.restartLevel() }
                    .buttonStyle(SecondaryButtonStyle())
                Button("AYARLAR") { model.openSheet(.settings) }
                    .buttonStyle(SecondaryButtonStyle())
                Button("ANA MENÜ") {
                    model.buttonClick()
                    model.goToMenu()
                }
                .buttonStyle(SecondaryButtonStyle())

            case let .cleared(summary):
                Group {
                    if summary.isDaily {
                        Text("GÜNLÜK KİLİT AÇILDI!")
                    } else if summary.isBoss {
                        Text("BOSS KİLİDİ AÇILDI!")
                    } else {
                        Text("BÖLÜM TAMAMLANDI!")
                    }
                }
                .font(.display(.title))
                .foregroundStyle(Palette.gold)
                .shadow(color: Palette.gold.opacity(0.6), radius: 10)
                .multilineTextAlignment(.center)
                if summary.isDaily {
                    Label {
                        Text("Seri: \(summary.dailyStreak) gün")
                    } icon: {
                        Image(systemName: "flame.fill").foregroundStyle(Color(hex: 0xFF8A1A))
                    }
                    .font(.display(.headline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                } else {
                    Text("Level \(summary.clearedLevel + 1) kilidi açıldı")
                        .font(.display(.headline, weight: .medium))
                        .foregroundStyle(Palette.mute)
                }
                StarsView(stars: summary.stars)
                StatGrid(items: [
                    ("Skor", summary.score.formatted()),
                    (summary.isBoss ? "Boss bonusu" : "Bölüm bonusu", "+" + summary.bonus.formatted()),
                    ("Mükemmel", "\(summary.perfects)/\(summary.balls)"),
                    ("En iyi kombo", "x\(summary.bestCombo)"),
                ])
                if let theme = summary.newTheme {
                    NoteBadge(icon: "sparkles", text: Text("YENİ KASA: \(theme)"), color: Palette.gold)
                } else if summary.nextIsBoss {
                    NoteBadge(icon: "exclamationmark.shield.fill", text: Text("SIRADA: BOSS KİLİDİ"), color: Palette.miss)
                }
                if summary.isDaily {
                    Button("TEKRAR OYNA") { model.continueFromOverlay() }
                        .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("SONRAKİ BÖLÜM ▶") { model.continueFromOverlay() }
                        .buttonStyle(PrimaryButtonStyle())
                }
                Button("ANA MENÜ") {
                    model.buttonClick()
                    model.goToMenu()
                }
                .buttonStyle(SecondaryButtonStyle())

            case let .over(summary):
                Text("OYUN BİTTİ")
                    .font(.display(.largeTitle))
                    .foregroundStyle(Palette.miss)
                    .shadow(color: Palette.miss.opacity(0.6), radius: 10)
                (summary.isDaily ? Text("Günlük kilit açılmadı") : Text("Canların tükendi"))
                    .font(.display(.headline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                if summary.isNewRecord {
                    NewRecordBadge()
                }
                StatGrid(items: [
                    ("Skor", summary.score.formatted()),
                    (summary.isDaily ? "Bugün en iyi" : "Rekor", summary.highScore.formatted()),
                    (summary.isDaily ? "Kilit leveli" : "Ulaşılan level", "\(summary.level)"),
                    ("En iyi kombo", "x\(summary.bestCombo)"),
                ])
                if model.canRevive {
                    ReviveButton(model: model)
                }
                Group {
                    if model.canRevive {
                        Button("TEKRAR DENE") { model.continueFromOverlay() }
                            .buttonStyle(SecondaryButtonStyle())
                    } else {
                        Button("TEKRAR DENE") { model.continueFromOverlay() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Button("ANA MENÜ") { model.leaveToMenu() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .disabled(model.showingAd)
            }
        }
    }
}

/// Settings and records cards.
struct SheetView: View {
    let sheet: MenuSheet
    let model: GameModel

    var body: some View {
        OverlayCard {
            switch sheet {
            case .settings:
                Text("AYARLAR")
                    .font(.display(.largeTitle))
                    .foregroundStyle(Palette.ink)
                VStack(spacing: 0) {
                    SettingRow(title: "Ses efektleri") {
                        SwitchButton(isOn: model.progress.soundOn, label: Text("Ses efektleri")) { model.toggleSound() }
                    }
                    SettingRow(title: "Titreşim") {
                        SwitchButton(isOn: model.progress.vibrationOn, label: Text("Titreşim")) { model.toggleVibration() }
                    }
                    SettingRow(title: "İlerleme") {
                        Text("Level \(model.progress.level)")
                            .foregroundStyle(Palette.mute)
                    }
                }
                StoreSection(model: model)
                Button {
                    model.resetProgress()
                } label: {
                    if model.resetDone {
                        Text("SIFIRLANDI ✓")
                    } else if model.resetArmed {
                        Text("EMİN MİSİN? TEKRAR DOKUN")
                    } else {
                        Text("İLERLEMEYİ SIFIRLA")
                    }
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(model.resetDone)
                Button("TAMAM") { model.closeSheet() }
                    .buttonStyle(PrimaryButtonStyle())

            case .records:
                Text("REKORLAR")
                    .font(.display(.largeTitle))
                    .foregroundStyle(Palette.gold)
                    .shadow(color: Palette.gold.opacity(0.6), radius: 10)
                StatGrid(items: [
                    ("Rekor", model.progress.highScore.formatted()),
                    ("En iyi level", "\(model.progress.bestLevel)"),
                    ("Patlatılan top", model.progress.totalPops.formatted()),
                    ("En iyi kombo", "x\(model.progress.bestCombo)"),
                    ("Günlük seri", String(localized: "\(model.progress.dailyStreak(on: model.today())) gün")),
                    ("En uzun seri", String(localized: "\(model.progress.bestDailyStreak) gün")),
                ])
                HStack(spacing: Spacing.s) {
                    Button {
                        model.openLeaderboard()
                    } label: {
                        Label("SIRALAMA", systemImage: "list.number")
                    }
                    Button {
                        model.openSheet(.levels)
                    } label: {
                        Label("BÖLÜMLER", systemImage: "square.grid.3x3.fill")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("DEVAM ET · LEVEL \(model.progress.level)") { model.play() }
                    .buttonStyle(PrimaryButtonStyle())
                if model.progress.level > 1 {
                    Button("LEVEL 1'DEN BAŞLA") { model.playFromLevelOne() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                Button("KAPAT") { model.closeSheet() }
                    .buttonStyle(SecondaryButtonStyle())

            case .levels:
                LevelListContent(model: model)
            case .leaderboard:
                LeaderboardContent(model: model)
            case .welcome:
                WelcomeContent(model: model)
            }
        }
    }
}

/// DEVAM ET on the game-over card: one more life on the same level, after a rewarded ad
/// (or free with "Reklamsız"). Watching is the player's choice (App Review 3.1.1 / AdMob policy).
private struct ReviveButton: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: Spacing.xs) {
            Button {
                Task { await model.revive() }
            } label: {
                HStack(spacing: Spacing.s) {
                    Image(systemName: model.reviveNeedsAd ? "play.rectangle.fill" : "heart.fill")
                    VStack(spacing: 0) {
                        Text("DEVAM ET")
                        Group {
                            if model.reviveNeedsAd {
                                Text("Kısa bir reklam izle · +1 can")
                            } else {
                                Text("Reklamsız · +1 can")
                            }
                        }
                        .font(.display(.caption, weight: .semibold))
                        .opacity(0.8)
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.showingAd)
            if model.reviveUnavailable {
                Text("Reklam şu an hazır değil. Biraz sonra yeniden dene.")
                    .font(.display(.footnote, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

/// "Reklamsız" purchase, restore, and the consent tool's privacy options (settings card).
/// Price and restore are always visible (App Review 3.1.1).
private struct StoreSection: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: Spacing.s) {
            if model.adsRemoved {
                Label("Reklamsız sürüm etkin", systemImage: "checkmark.seal.fill")
                    .font(.display(.headline))
                    .foregroundStyle(Palette.gold)
            } else {
                Button {
                    Task { await model.buyRemoveAds() }
                } label: {
                    if let price = model.removeAdsPrice {
                        Text("REKLAMLARI KALDIR · \(price)")
                    } else {
                        Text("REKLAMLARI KALDIR")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.purchaseState == .busy)
                Text("Tek seferlik satın alma. Ara reklamlar kalkar, oyun bitince devam hakkı reklamsız olur.")
                    .font(.display(.caption, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .multilineTextAlignment(.center)
            }
            Button("SATIN ALIMLARI GERİ YÜKLE") {
                Task { await model.restorePurchases() }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.purchaseState == .busy)
            if let message = purchaseMessage {
                message
                    .font(.display(.footnote, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .multilineTextAlignment(.center)
            }
            if model.privacyOptionsRequired {
                Button("GİZLİLİK SEÇENEKLERİ") {
                    Task { await model.showPrivacyOptions() }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var purchaseMessage: Text? {
        switch model.purchaseState {
        case .idle: nil
        case .busy: Text("App Store'a bağlanılıyor…")
        case .purchased: Text("Teşekkürler! Reklamlar kaldırıldı.")
        case .pending: Text("Satın alma onay bekliyor.")
        case .failed: Text("Satın alma tamamlanamadı. Daha sonra yeniden dene.")
        case .restored: Text("Satın alımın geri yüklendi.")
        case .nothingToRestore: Text("Geri yüklenecek satın alma bulunamadı.")
        }
    }
}

/// The prototype's pill switch, drawn as a button so it can call the model directly.
private struct SwitchButton: View {
    let isOn: Bool
    let label: Text
    let action: @MainActor () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Capsule()
                .fill(isOn ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x1FB6FF), Palette.cyan], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color(hex: 0x2A3456)))
                .frame(width: 58, height: 32)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white).frame(width: 24, height: 24).padding(4)
                }
                .frame(minWidth: 58, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.2), value: isOn)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? Text("Açık") : Text("Kapalı"))
        .accessibilityAddTraits(.isToggle)
    }
}

private struct SettingRow<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: Spacing.m) {
            Text(title)
                .foregroundStyle(Palette.ink)
            Spacer()
            trailing
        }
        .font(.display(.title3, weight: .medium))
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(hex: 0x1D2A50)).frame(height: 1)
        }
    }
}

/// One-line highlight on the cleared card (new vault theme, boss ahead).
private struct NoteBadge: View {
    let icon: String
    let text: Text
    let color: Color

    var body: some View {
        Label {
            text
        } icon: {
            Image(systemName: icon)
        }
        .font(.display(.headline))
        .foregroundStyle(color)
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.xs)
        .overlay(Capsule().stroke(color.opacity(0.7), lineWidth: 1.5))
    }
}

private struct NewRecordBadge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grow = false

    var body: some View {
        Text("YENİ REKOR!")
            .font(.display(.headline))
            .foregroundStyle(Palette.goldInk)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.xs)
            .background(Capsule().fill(LinearGradient(colors: [Palette.gold, Color(hex: 0xFF8A00)], startPoint: .leading, endPoint: .trailing)))
            .scaleEffect(grow ? 1.08 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { grow = true }
            }
    }
}

private struct StarsView: View {
    let stars: Int

    var body: some View {
        HStack(spacing: Spacing.s) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(index < stars ? Palette.gold : Palette.heartOff)
                    .shadow(color: index < stars ? Palette.gold.opacity(0.8) : .clear, radius: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(stars) yıldız"))
    }
}

private struct StatGrid: View {
    let items: [(LocalizedStringKey, String)]

    var body: some View {
        Grid(horizontalSpacing: Spacing.s, verticalSpacing: Spacing.s) {
            ForEach(0..<(items.count + 1) / 2, id: \.self) { row in
                GridRow {
                    ForEach(row * 2..<min(row * 2 + 2, items.count), id: \.self) { index in
                        VStack(spacing: 2) {
                            Text(items[index].0)
                                .font(.display(.subheadline, weight: .medium))
                                .foregroundStyle(Palette.mute)
                            Text(verbatim: items[index].1)
                                .font(.display(.title2))
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.s)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x24345E), lineWidth: 1))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
