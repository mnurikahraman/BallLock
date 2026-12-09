import BallLockCore
import SwiftUI

/// BÖLÜMLER card: reached levels in chapters of ten, with their best stars.
struct LevelListContent: View {
    let model: GameModel

    var body: some View {
        let best = model.progress.bestLevel
        // Every chapter reached so far plus the next one, shown locked.
        let chapters = 0...(LevelConfig(level: best).chapter + 1)

        Text("BÖLÜMLER")
            .font(.display(.largeTitle))
            .foregroundStyle(Palette.ink)
        Text("Ulaştığın her leveli yeniden oynayabilirsin.")
            .font(.display(.footnote, weight: .medium))
            .foregroundStyle(Palette.mute)
            .multilineTextAlignment(.center)

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    ForEach(chapters, id: \.self) { chapter in
                        ChapterSection(chapter: chapter, model: model)
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
            .frame(maxHeight: 380)
            .onAppear { proxy.scrollTo(model.progress.level, anchor: .center) }
        }

        Button("KAPAT") { model.closeSheet() }
            .buttonStyle(SecondaryButtonStyle())
    }
}

private struct ChapterSection: View {
    let chapter: Int
    let model: GameModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 5)

    var body: some View {
        let theme = VaultTheme.forChapter(chapter)
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(theme.name.uppercased())
                .font(.display(.headline))
                .foregroundStyle(Color(hex: theme.neonRight))
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: Spacing.s) {
                ForEach(chapter * 10 + 1...chapter * 10 + 10, id: \.self) { level in
                    LevelTile(level: level, model: model)
                        .id(level)
                }
            }
        }
    }
}

private struct LevelTile: View {
    let level: Int
    let model: GameModel

    var body: some View {
        let unlocked = model.progress.isUnlocked(level)
        let stars = model.progress.stars(for: level)
        let current = level == model.progress.level
        let boss = BossLock.isBoss(level: level)

        Button {
            model.playLevel(level)
        } label: {
            VStack(spacing: 2) {
                if unlocked {
                    Text("\(level)")
                        .font(.display(.title3))
                        .foregroundStyle(boss ? Palette.gold : Palette.ink)
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: "star.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(index < stars ? Palette.gold : Palette.heartOff)
                        }
                    }
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Palette.mute.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                ChamferedRectangle(cut: 7).fill(
                    LinearGradient(
                        colors: unlocked ? [Color(hex: 0x142456), Color(hex: 0x081030)] : [Color(hex: 0x0A1024), Color(hex: 0x060A18)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(
                ChamferedRectangle(cut: 7).strokeBorder(border(current: current, boss: boss && unlocked), lineWidth: current ? 2.5 : 1.5)
            )
            .shadow(color: current ? Palette.gold.opacity(0.5) : .clear, radius: 6)
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!unlocked)
        .accessibilityLabel(unlocked ? Text("Level \(level), \(stars) yıldız") : Text("Level \(level), kilitli"))
    }

    private func border(current: Bool, boss: Bool) -> AnyShapeStyle {
        if current { return AnyShapeStyle(Palette.gold) }
        if boss { return AnyShapeStyle(Palette.red.opacity(0.8)) }
        return AnyShapeStyle(Palette.panelBorder)
    }
}

/// LİDER TABLOSU card: the top of a Game Center board in the game's own style.
struct LeaderboardContent: View {
    let model: GameModel

    var body: some View {
        Text("LİDER TABLOSU")
            .font(.display(.largeTitle))
            .foregroundStyle(Palette.gold)
            .shadow(color: Palette.gold.opacity(0.6), radius: 10)
            .minimumScaleFactor(0.7)
            .lineLimit(1)

        BoardPicker(selected: model.leaderboardBoard) { model.selectLeaderboard($0) }

        Group {
            switch model.leaderboardState {
            case .loading:
                ProgressView()
                    .tint(Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 160)
            case .signedOut:
                VStack(spacing: Spacing.m) {
                    Image(systemName: "person.crop.circle.badge.questionmark")
                        .font(.system(size: 40))
                        .foregroundStyle(Palette.cyan)
                    Text("Sıralamada görünmek için Game Center'a giriş yap. Adın, Game Center takma adın olur.")
                        .font(.display(.subheadline, weight: .medium))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                    Button {
                        model.showLeaderboards()
                    } label: {
                        Label("GİRİŞ YAP", systemImage: "gamecontroller.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Text("Giriş ekranı açılmazsa: Ayarlar › Game Center.")
                        .font(.display(.caption, weight: .medium))
                        .foregroundStyle(Palette.mute)
                }
            case let .loaded(page) where page.rows.isEmpty:
                Text("Henüz skor yok. İlk sıradaki sen ol!")
                    .font(.display(.subheadline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .frame(maxWidth: .infinity, minHeight: 160)
            case let .loaded(page):
                RowsList(page: page, board: model.leaderboardBoard)
            case .unavailable:
                Text("Sıralama şu an yüklenemedi. Biraz sonra yeniden dene.")
                    .font(.display(.subheadline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 160)
            }
        }

        Button("KAPAT") { model.closeSheet() }
            .buttonStyle(SecondaryButtonStyle())
    }
}

private struct BoardPicker: View {
    let selected: Leaderboard
    let select: (Leaderboard) -> Void

    private let boards: [(Leaderboard, Text)] = [
        (.highScore, Text("SKOR")),
        (.bestLevel, Text("LEVEL")),
        (.daily, Text("GÜNLÜK")),
    ]

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(boards, id: \.0) { board, title in
                let on = board == selected
                Button {
                    select(board)
                } label: {
                    title
                        .font(.display(.subheadline))
                        .foregroundStyle(on ? Palette.goldInk : Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(on ? AnyShapeStyle(Palette.goldButton) : AnyShapeStyle(Color(hex: 0x0A1230))))
                        .overlay(Capsule().stroke(on ? Color.clear : Palette.panelEdge.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

private struct RowsList: View {
    let page: LeaderboardPage
    let board: Leaderboard

    var body: some View {
        let localShown = page.rows.contains(where: \.isLocalPlayer)
        ScrollView {
            VStack(spacing: Spacing.xs) {
                ForEach(page.rows) { row in
                    RowView(row: row, board: board)
                }
            }
        }
        .frame(maxHeight: 340)
        if let local = page.localPlayer, !localShown {
            Text(verbatim: "···")
                .foregroundStyle(Palette.mute)
                .accessibilityHidden(true)
            RowView(row: local, board: board)
        }
    }
}

private struct RowView: View {
    let row: LeaderboardRow
    let board: Leaderboard

    var body: some View {
        let medal: Color? = switch row.rank {
        case 1: Palette.gold
        case 2: Color(hex: 0xC9D3E6)
        case 3: Color(hex: 0xE08A4A)
        default: nil
        }
        HStack(spacing: Spacing.m) {
            Text("\(row.rank)")
                .font(.display(.headline))
                .foregroundStyle(medal == nil ? Palette.mute : Palette.goldInk)
                .frame(width: 34, height: 34)
                .background(Circle().fill(medal ?? Color(hex: 0x0A1230)))
            Text(verbatim: row.name)
                .font(.display(.headline, weight: .semibold))
                .foregroundStyle(row.isLocalPlayer ? Palette.gold : Palette.ink)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Spacing.s)
            Group {
                if board == .bestLevel {
                    Text("Lv \(row.score)")
                } else {
                    Text(row.score.formatted())
                }
            }
            .font(.display(.headline))
            .foregroundStyle(Palette.ink)
            .monospacedDigit()
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(row.isLocalPlayer ? Palette.gold.opacity(0.14) : Color(hex: 0x0A1230, opacity: 0.8))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(row.isLocalPlayer ? Palette.gold.opacity(0.8) : .clear, lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
    }
}

/// First launch: who the player is on the leaderboard.
struct WelcomeContent: View {
    let model: GameModel

    var body: some View {
        Text("HOŞ GELDİN")
            .font(.display(.largeTitle))
            .foregroundStyle(Palette.gold)
            .shadow(color: Palette.gold.opacity(0.6), radius: 10)

        Image(systemName: model.playerName == nil ? "person.crop.circle.badge.plus" : "person.crop.circle.badge.checkmark")
            .font(.system(size: 54))
            .foregroundStyle(Palette.cyan)
            .shadow(color: Palette.cyan.opacity(0.5), radius: 8)
            .accessibilityHidden(true)

        if let name = model.playerName {
            VStack(spacing: Spacing.xs) {
                Text("Lider tablosunda bu adla görüneceksin:")
                    .font(.display(.subheadline, weight: .medium))
                    .foregroundStyle(Palette.mute)
                Text(verbatim: name)
                    .font(.display(.title))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text("Adını değiştirmek için: Ayarlar › Game Center.")
                .font(.display(.caption, weight: .medium))
                .foregroundStyle(Palette.mute)
                .multilineTextAlignment(.center)
        } else {
            Text("Skorların lider tablosuna Game Center takma adınla gider. Ayrı bir hesap ya da şifre gerekmez.")
                .font(.display(.subheadline, weight: .medium))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Button {
                model.showLeaderboards()
            } label: {
                Label("GAME CENTER İLE GİRİŞ", systemImage: "gamecontroller.fill")
            }
            .buttonStyle(SecondaryButtonStyle())
        }

        Button("OYNA") { model.closeWelcome() }
            .buttonStyle(PrimaryButtonStyle())
        if model.playerName == nil {
            Text("Giriş yapmadan da oynayabilirsin; skorların bu telefonda kalır.")
                .font(.display(.caption, weight: .medium))
                .foregroundStyle(Palette.mute)
                .multilineTextAlignment(.center)
        }
    }
}
