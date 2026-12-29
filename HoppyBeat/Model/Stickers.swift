/// A keepsake for something found around the pond, someone who came by, or a song played to the end.
struct Sticker: Identifiable, Equatable {
    enum Page: String, CaseIterable {
        case pond, visitors, songs

        var title: String {
            switch self {
            case .pond: "🪷 In the pond"
            case .visitors: "👋 Visitors"
            case .songs: "🎵 Songs"
            }
        }
    }

    let page: Page
    let name: String
    /// `nil` for the dragonfly, which has no emoji and is drawn instead.
    let emoji: String?

    /// Found stickers are saved by this, so renaming one loses it.
    var id: String { "\(page.rawValue).\(name)" }

    /// On each page, the easiest to find come first.
    static let all = pond
        + Visitor.all.sorted { $0.weight > $1.weight }.map { Sticker(page: .visitors, name: $0.name, emoji: $0.emoji) }
        + SecretSong.all.map { Sticker(page: .songs, name: $0.title, emoji: $0.emoji) }

    private static let pond = [
        ("Blue fish", "🐟"), ("Stripy fish", "🐠"), ("Bee", "🐝"), ("Rainbow", "🌈"), ("Dragonfly", nil),
        ("Ladybug", "🐞"), ("Butterfly", "🦋"), ("Puffer fish", "🐡"), ("Fireflies", "✨"), ("Shooting star", "🌠"),
        ("Shrimp", "🦐"), ("Dolphin", "🐬"), ("Octopus", "🐙"), ("Old boot", "🥾"),
    ].map { Sticker(page: .pond, name: $0.0, emoji: $0.1) }

    static func named(_ name: String, on page: Page) -> Sticker? {
        all.first { $0.page == page && $0.name == name }
    }

    /// The song to play again, for a song's sticker.
    var song: SecretSong? {
        page == .songs ? SecretSong.all.first { $0.title == name } : nil
    }
}

extension PondSecret {
    var sticker: Sticker? {
        switch kind {
        case .fish(let emoji), .bug(let emoji): Sticker.all.first { $0.page == .pond && $0.emoji == emoji }
        case .dragonfly: .named("Dragonfly", on: .pond)
        case .rain: .named("Rainbow", on: .pond)
        case .shootingStar: .named("Shooting star", on: .pond)
        case .fireflies: .named("Fireflies", on: .pond)
        }
    }
}
