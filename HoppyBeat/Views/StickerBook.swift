import SwiftUI

/// Everything found so far. It never says how many there are in all: each page only teases the
/// next few as mystery shapes, with a ring that fills up on the way to earning them.
struct StickerBook: View {
    @Environment(BeatModel.self) private var model
    @Environment(\.palette) private var pal
    @Environment(\.uiScale) private var s
    @Environment(\.dismiss) private var dismiss

    private static let mysteries = 3

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 22 * s) {
                    ForEach(Sticker.Page.allCases, id: \.self, content: page)
                }
                .padding(16 * s)
            }
        }
        .background(pal.background.ignoresSafeArea())
        .onDisappear(perform: model.closeStickerBook)
    }

    private var header: some View {
        HStack {
            Text("📖 My stickers")
                .font(.kid(24 * s))
            Text("\(model.stickers.count)")
                .font(.kid(18 * s))
                .padding(.horizontal, 12 * s)
                .padding(.vertical, 4 * s)
                .background(Capsule().fill(pal.selection))
                .foregroundStyle(Palette.day.ink)
                .accessibilityLabel("\(model.stickers.count) found")
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18 * s, weight: .heavy))
                    .frame(width: 44 * s, height: 44 * s)
                    .background(Circle().fill(pal.buttonFill))
            }
            .buttonStyle(BouncyButtonStyle())
            .accessibilityLabel("Close")
        }
        .foregroundStyle(pal.ink)
        .padding(.horizontal, 16 * s)
        .padding(.top, 16 * s)
        .padding(.bottom, 8 * s)
    }

    private func page(_ page: Sticker.Page) -> some View {
        let all = Sticker.all.filter { $0.page == page }
        let found = all.filter { model.stickers.contains($0.id) }
        let mysteries = mysteries(among: all.filter { !$0.isHidden && !model.stickers.contains($0.id) })
        return VStack(alignment: .leading, spacing: 10 * s) {
            Text(page.title)
                .font(.kid(18 * s))
                .foregroundStyle(pal.ink)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80 * s), spacing: 10 * s, alignment: .top)], spacing: 14 * s) {
                ForEach(found) { sticker in
                    Button {
                        model.stickerTapped(sticker)
                        if sticker.song != nil { dismiss() }
                    } label: {
                        foundSticker(sticker)
                    }
                    .buttonStyle(BouncyButtonStyle())
                    .accessibilityLabel(sticker.name)
                }
                ForEach(mysteries, content: mystery)
            }
        }
    }

    /// The ones already begun come first, then those that can be found at this time of day.
    /// The last one is always something to collect stars for, as long as there is any.
    private func mysteries(among missing: [Sticker]) -> [Sticker] {
        let goal = missing.filter { $0.stars > model.stars }.prefix(1)
        let open = missing.filter { $0.stars <= model.stars }
        let begun = open.filter { model.progress(to: $0) > 0 }
        let others = open.filter { model.progress(to: $0) == 0 }
        let ranked = begun + others.filter { !$0.isNocturnal || pal.isNight } + others.filter { $0.isNocturnal && !pal.isNight }
        return Array(ranked.prefix(Self.mysteries - goal.count) + goal)
    }

    private func foundSticker(_ sticker: Sticker) -> some View {
        VStack(spacing: 5 * s) {
            StickerArt(sticker: sticker, size: 42 * s)
                .frame(width: 70 * s, height: 70 * s)
                .background(Circle().fill(.white).shadow(color: .black.opacity(0.18), radius: 3 * s, y: 2 * s))
                .overlay(alignment: .bottomTrailing) {
                    if sticker.song != nil {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 22 * s))
                            .foregroundStyle(.white, Kit.piano.tint)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if model.freshStickers.contains(sticker.id) { NewDot(size: 16 * s) }
                }
                // Stuck on by hand.
                .rotationEffect(.degrees((hash01(sticker.name.count, 51) - 0.5) * 16))
            Text(sticker.name)
                .font(.kid(12 * s, .bold))
                .foregroundStyle(pal.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func hint(for sticker: Sticker) -> String {
        if sticker.stars > model.stars { return "\(sticker.stars.asGoal)⭐️" }
        if sticker.streak > 0 { return "🔥 \(sticker.streak)" }
        return sticker.isNocturnal ? "🌙" : "?"
    }

    private func mystery(_ sticker: Sticker) -> some View {
        VStack(spacing: 5 * s) {
            StickerArt(sticker: sticker, size: 42 * s)
                .brightness(pal.isNight ? 1 : -1)
                .opacity(0.16)
                .frame(width: 70 * s, height: 70 * s)
                .overlay(Circle().stroke(pal.softInk.opacity(0.5), style: StrokeStyle(lineWidth: 2 * s, dash: [6 * s, 5 * s])))
                .overlay {
                    Circle()
                        .trim(from: 0, to: model.progress(to: sticker))
                        .stroke(Color(hex: 0x5CC94A), style: StrokeStyle(lineWidth: 5 * s, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            Text(hint(for: sticker))
                .font(.kid(14 * s))
                .foregroundStyle(pal.softInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Mystery sticker")
        .accessibilityValue("\(model.progress(to: sticker).formatted(.percent.precision(.fractionLength(0)))) \(hint(for: sticker))")
    }
}

struct StickerArt: View {
    let sticker: Sticker
    let size: CGFloat

    var body: some View {
        if sticker.name == Visitor.goldenFrog.name {
            GoldenFrogView(size: size)
        } else if let emoji = sticker.emoji {
            Text(emoji).font(.system(size: size))
        } else {
            DragonflyView(size: size * 1.2, t: 0)
        }
    }
}

struct NewDot: View {
    let size: CGFloat

    var body: some View {
        Circle().fill(Color(hex: 0xFF4D4D))
            .overlay(Circle().stroke(.white, lineWidth: size * 0.14))
            .frame(width: size, height: size)
    }
}
