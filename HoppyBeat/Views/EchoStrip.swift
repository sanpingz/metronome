import SwiftUI

/// The rhythm of the echo game as a row of dots, spaced the way the notes sound.
struct EchoStrip: View {
    @Environment(BeatModel.self) private var model
    @Environment(\.uiScale) private var s
    let game: EchoGame

    private static let width: CGFloat = 250

    var body: some View {
        HStack(spacing: 10 * s) {
            VStack(spacing: 8 * s) {
                HStack(spacing: 8 * s) {
                    Text("\(game.level)")
                        .font(.kid(14 * s))
                        .foregroundStyle(Palette.day.ink)
                        .padding(.horizontal, 9 * s)
                        .padding(.vertical, 2 * s)
                        .background(Capsule().fill(Palette.day.selection))
                    Text(title)
                        .font(.kid(18 * s))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                dots
            }
            .frame(width: Self.width * s)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityValue("Level \(game.level), \(game.played) of \(game.rhythm.onsets.count)")

            Button(action: model.stopEcho) {
                Image(systemName: "xmark")
                    .font(.system(size: 15 * s, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 38 * s, height: 38 * s)
                    .background(Circle().fill(.white.opacity(0.25)))
            }
            .buttonStyle(BouncyButtonStyle())
            .accessibilityLabel("Stop echo game")
        }
        .padding(.leading, 14 * s)
        .padding(.trailing, 8 * s)
        .padding(.vertical, 9 * s)
        .background(RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            .fill(Kit.piano.tint)
            .shadow(color: .black.opacity(0.2), radius: 4 * s, y: 3 * s)
            .allowsHitTesting(false))
    }

    private var title: String {
        switch game.phase {
        case .listening: game.misses > 0 ? "Listen again 👂" : "Listen… 👂"
        case .yourTurn: "Your turn! 👏"
        case .right: "You got it! 🎉"
        case .wrong: "Almost! 💛"
        }
    }

    private var dots: some View {
        let onsets = game.rhythm.onsets
        let step = Self.width * s / game.rhythm.beats
        // Two dots half a beat apart must not touch.
        let size = min(20 * s, step * 0.42)
        return ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.18)).frame(height: 3 * s)
            ForEach(onsets.indices, id: \.self) { i in
                Circle()
                    .fill(color(of: i))
                    .overlay(Circle().stroke(.white, lineWidth: 2 * s))
                    .frame(width: size, height: size)
                    .scaleEffect(i == game.played - 1 && game.phase != .right && game.phase != .wrong ? 1.3 : 1)
                    .offset(x: step * (onsets[i] + 0.5) - size / 2)
            }
        }
        .frame(width: Self.width * s, height: 24 * s, alignment: .leading)
        .animation(.spring(response: 0.18, dampingFraction: 0.5), value: game.played)
    }

    private func color(of i: Int) -> Color {
        if game.marks.indices.contains(i) {
            return game.marks[i] ? Color(hex: 0x5CC94A) : Color(hex: 0xFF9F1C)
        }
        guard i < game.played else { return Kit.piano.tint }
        return game.phase == .listening ? Palette.day.glow : .white
    }
}
