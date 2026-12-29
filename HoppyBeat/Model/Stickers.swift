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

    /// Once to discover a song, and once more to earn its sticker.
    static let timesToPlaySong = 2

    let page: Page
    let name: String
    /// `nil` for the dragonfly, which has no emoji and is drawn instead.
    let emoji: String?
    /// How many times it has to be found before the sticker is earned.
    let needed: Int
    /// The streak it takes, for the visitors who only come to see one.
    var streak = 0
    /// The stars it takes before it can be found at all.
    var stars = 0
    /// Only to be found in the dark.
    var isNocturnal = false
    /// Never hinted at, not even as a mystery.
    var isHidden = false

    /// Stickers and finds are saved by this, so renaming one loses it.
    var id: String { "\(page.rawValue).\(name)" }

    /// On each page, the easiest to earn come first.
    static let all = pond + visitors + SecretSong.allWithStars.map {
        Sticker(page: .songs, name: $0.song.title, emoji: $0.song.emoji, needed: timesToPlaySong, stars: $0.stars)
    }

    private static let pond = Find.places
        .flatMap { place in
            let total = place.reduce(0) { $0 + $1.weight }
            return place.map { (find: $0, tries: Double($0.needed * total) / Double($0.weight)) }
        }
        .sorted { (Double($0.find.stars), $0.tries) < (Double($1.find.stars), $1.tries) }
        .map { Sticker(page: .pond, name: $0.find.name, emoji: $0.find.emoji, needed: $0.find.needed,
                       stars: $0.find.stars, isNocturnal: (Find.moon + Find.nightAir).contains($0.find)) }

    private static let visitors = Visitor.all
        .sorted { ($0.streak, $0.stars, $0.needed * $1.weight) < ($1.streak, $1.stars, $1.needed * $0.weight) }
        .map { Sticker(page: .visitors, name: $0.name, emoji: $0.emoji, needed: $0.needed,
                       streak: $0.streak, stars: $0.stars, isNocturnal: $0.hours == .night, isHidden: $0.isFamily) }

    static func named(_ name: String, on page: Page) -> Sticker? {
        all.first { $0.page == page && $0.name == name }
    }

    /// The song to play again, for a song's sticker.
    var song: SecretSong? {
        page == .songs ? SecretSong.all.first { $0.title == name } : nil
    }
}

/// What the pond has to say about a sticker.
struct StickerNews: Equatable {
    enum Kind { case earned, onceMore, nowHiding }

    let kind: Kind
    let sticker: Sticker

    var title: String {
        switch (kind, sticker.page) {
        case (.earned, _): "New sticker!"
        case (.onceMore, _): "Once more! 🎵"
        case (.nowHiding, .pond): "Something new! 👀"
        case (.nowHiding, .visitors): "Someone new! 👀"
        case (.nowHiding, .songs): "A new song! ☀️"
        }
    }
}
