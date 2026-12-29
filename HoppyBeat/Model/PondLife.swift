import SwiftUI

/// What a finger found on the pond.
enum PondTarget: Equatable {
    case sun, hoppy, flower, reeds, water, nightAir, nothing
    case cloud(Int)
}

/// Something that can turn up in one of the pond's hiding places.
struct Find: Equatable {
    let name: String
    /// `nil` for the dragonfly, which has no emoji and is drawn instead.
    let emoji: String?
    /// How often it turns up, compared to the others in the same place.
    let weight: Int
    /// How many times it takes to earn its sticker.
    let needed: Int
    /// Stays away until the player has this many stars.
    let stars: Int

    init(_ emoji: String?, _ name: String, weight: Int, needed: Int, stars: Int = 0) {
        self.emoji = emoji
        self.name = name
        self.weight = weight
        self.needed = needed
        self.stars = stars
    }

    static let rainbow = Find("🌈", "Rainbow", weight: 30, needed: 5)

    static let water = [
        Find("🐟", "Blue fish", weight: 150, needed: 10),
        Find("🐠", "Stripy fish", weight: 130, needed: 10),
        Find("🐡", "Puffer fish", weight: 70, needed: 6),
        Find("🦐", "Shrimp", weight: 55, needed: 5),
        Find("🦀", "Crab", weight: 45, needed: 5),
        Find("🦑", "Squid", weight: 30, needed: 4, stars: 250),
        Find("🪼", "Jellyfish", weight: 22, needed: 3, stars: 500),
        Find("🐬", "Dolphin", weight: 16, needed: 3),
        Find("🐙", "Octopus", weight: 14, needed: 3, stars: 1_000),
        Find("🥾", "Old boot", weight: 10, needed: 2),
        Find("🧦", "Lost sock", weight: 8, needed: 2),
        Find("🦈", "Shark", weight: 6, needed: 2, stars: 2_500),
        Find("🔑", "Secret key", weight: 4, needed: 1, stars: 5_000),
        Find("🪙", "Gold coin", weight: 3, needed: 1, stars: 10_000),
        Find("🧜‍♀️", "Mermaid", weight: 2, needed: 1, stars: 20_000),
        Find("🦕", "Pond monster", weight: 1, needed: 1, stars: 50_000),
    ]
    static let flower = [
        Find("🐝", "Bee", weight: 40, needed: 5),
        Find("🐞", "Ladybug", weight: 30, needed: 5),
        Find("🦋", "Butterfly", weight: 20, needed: 4),
        Find("🐛", "Caterpillar", weight: 12, needed: 3),
        Find("🐌", "Tiny snail", weight: 8, needed: 3),
        Find("🪲", "Beetle", weight: 5, needed: 2, stars: 500),
        Find("🦗", "Cricket", weight: 2, needed: 1, stars: 2_500),
    ]
    static let reeds = [
        Find(nil, "Dragonfly", weight: 40, needed: 5),
        Find("🦟", "Mosquito", weight: 9, needed: 3),
        Find("🧚", "Fairy", weight: 1, needed: 1, stars: 5_000),
    ]
    static let clouds = [
        rainbow,
        Find("❄️", "Snow", weight: 8, needed: 3),
        Find("🌸", "Flower rain", weight: 4, needed: 2, stars: 1_000),
        Find("🍬", "Candy rain", weight: 1, needed: 1, stars: 10_000),
    ]
    static let moon = [
        Find("💫", "Shooting star", weight: 30, needed: 5),
        Find("☄️", "Comet", weight: 8, needed: 3),
        Find("🛰️", "Satellite", weight: 4, needed: 2, stars: 1_000),
        Find("🧑‍🚀", "Astronaut", weight: 1, needed: 1, stars: 15_000),
    ]
    static let nightAir = [Find("✨", "Fireflies", weight: 1, needed: 5)]

    static let places = [water, flower, reeds, clouds, moon, nightAir]
}

/// A little surprise for poking around while the beat is stopped.
struct PondSecret: Identifiable {
    enum Kind {
        case fish, bug, dart, rain, shootingStar, fireflies
    }

    let id = UUID()
    let kind: Kind
    /// `nil` when the water only ripples.
    let find: Find?
    /// Which cloud the rain falls from.
    let cloud: Int
    /// Where the finger was, as a fraction of the pond.
    let spot: UnitPoint
    let time: Double
    let seed = Int.random(in: 0...9_999)

    /// `nil` where nothing is hiding, or where the last surprise is still going on: only a pond
    /// that has calmed down has something new to show.
    init?(at target: PondTarget, spot: UnitPoint, isNight: Bool, stars: Int, time: Double, after others: [PondSecret] = []) {
        let place: [Find]
        var cloud = 0
        switch target {
        case .water: (kind, place) = (.fish, Find.water)
        case .flower: (kind, place) = (.bug, Find.flower)
        case .reeds: (kind, place) = (.dart, Find.reeds)
        case .cloud(let i): (kind, place, cloud) = (.rain, Find.clouds, i)
        case .nightAir: (kind, place) = (.fireflies, Find.nightAir)
        case .sun where isNight: (kind, place) = (.shootingStar, Find.moon)
        case .sun, .hoppy, .nothing: return nil
        }
        let kind = kind
        let isBusy = others.contains { $0.kind == kind && $0.find != nil && time - $0.time < $0.calmsDownAfter }
        // The water always ripples and plays its note, fish or no fish.
        if isBusy, kind != .fish { return nil }
        find = isBusy ? nil : weightedPick(place.filter { $0.stars <= stars }) { $0.weight }
        self.cloud = cloud
        self.spot = spot
        self.time = time
    }

    var duration: Double {
        switch kind {
        case .fish: 2.2
        case .bug: 4
        case .dart: 5
        case .rain: 9
        case .shootingStar: 2
        case .fireflies: 4
        }
    }

    private var calmsDownAfter: Double { kind == .fish ? 1.5 : duration }
}

/// Someone who crosses the pond now and then while the player claps on the beat.
struct Visitor: Equatable {
    enum Hours { case day, night, always }

    let emoji: String
    let name: String
    /// How likely to come by, compared to the others.
    let weight: Int
    /// How many visits it takes to earn the sticker.
    let needed: Int
    let flies: Bool
    var hours = Hours.always
    /// Only comes to see a streak at least this long.
    var streak = 0
    /// Stays away until the player has this many stars.
    var stars = 0
    /// The best secret of all: the sticker book gives no hint of them.
    var isFamily = false

    var isGoldenFrog: Bool { self == Self.goldenFrog }

    static let goldenFrog = Visitor(emoji: "🐸", name: "Golden frog", weight: 1, needed: 1, flies: false, stars: 25_000)

    static let all = [
        Visitor(emoji: "🦆", name: "Duck", weight: 24, needed: 4, flies: false),
        Visitor(emoji: "🐢", name: "Turtle", weight: 24, needed: 4, flies: false),
        Visitor(emoji: "🦢", name: "Swan", weight: 14, needed: 3, flies: false),
        Visitor(emoji: "🦫", name: "Beaver", weight: 10, needed: 3, flies: false),
        Visitor(emoji: "⛵️", name: "Sailboat", weight: 8, needed: 2, flies: false),
        Visitor(emoji: "🦦", name: "Otter", weight: 7, needed: 2, flies: false),
        Visitor(emoji: "🐧", name: "Penguin", weight: 6, needed: 2, flies: false, stars: 250),
        Visitor(emoji: "🦩", name: "Flamingo", weight: 5, needed: 2, flies: false, stars: 500),
        Visitor(emoji: "🐊", name: "Crocodile", weight: 4, needed: 2, flies: false, stars: 1_000),
        Visitor(emoji: "🦛", name: "Hippo", weight: 3, needed: 1, flies: false, stars: 2_500),
        Visitor(emoji: "🚤", name: "Speedboat", weight: 3, needed: 1, flies: false, stars: 5_000),
        Visitor(emoji: "🐳", name: "Whale", weight: 2, needed: 1, flies: false, stars: 10_000),
        Visitor(emoji: "🦋", name: "Butterfly", weight: 20, needed: 4, flies: true, hours: .day),
        Visitor(emoji: "🐦", name: "Bird", weight: 16, needed: 3, flies: true, hours: .day),
        Visitor(emoji: "🎈", name: "Balloon", weight: 8, needed: 2, flies: true, hours: .day),
        Visitor(emoji: "🪁", name: "Kite", weight: 6, needed: 2, flies: true, hours: .day),
        Visitor(emoji: "🦜", name: "Parrot", weight: 4, needed: 2, flies: true, hours: .day, stars: 500),
        Visitor(emoji: "🦅", name: "Eagle", weight: 3, needed: 1, flies: true, hours: .day, stars: 2_500),
        Visitor(emoji: "🚁", name: "Helicopter", weight: 2, needed: 1, flies: true, hours: .day, stars: 5_000),
        Visitor(emoji: "🦉", name: "Owl", weight: 20, needed: 3, flies: true, hours: .night),
        Visitor(emoji: "🦇", name: "Bat", weight: 16, needed: 3, flies: true, hours: .night),
        Visitor(emoji: "🛸", name: "Flying saucer", weight: 4, needed: 1, flies: true, hours: .night, stars: 2_500),
        Visitor(emoji: "👻", name: "Friendly ghost", weight: 3, needed: 1, flies: true, hours: .night, stars: 1_000),
        Visitor(emoji: "🦄", name: "Unicorn", weight: 14, needed: 2, flies: true, streak: 15),
        Visitor(emoji: "🐉", name: "Dragon", weight: 14, needed: 2, flies: true, streak: 25),
        Visitor(emoji: "🧞", name: "Genie", weight: 14, needed: 1, flies: true, streak: 40),
        goldenFrog,
        Visitor(emoji: "🚣‍♀️", name: "Mom", weight: 3, needed: 1, flies: false, streak: 50, stars: 50_000, isFamily: true),
        Visitor(emoji: "🚣‍♂️", name: "Dad", weight: 3, needed: 1, flies: false, streak: 50, stars: 50_000, isFamily: true),
    ]

    /// Anyone who is up at this hour and impressed by the stars and the streak, except the one who came last.
    static func random(isNight: Bool, stars: Int, streak: Int, after last: Visitor?) -> Visitor {
        let coming = all.filter {
            $0 != last && $0.hours != (isNight ? .day : .night) && $0.streak <= streak && $0.stars <= stars
        }
        return weightedPick(coming) { $0.weight }
    }
}

/// A visitor on its way across the pond.
struct Visit: Equatable {
    static let duration: Double = 9

    let visitor: Visitor
    let time: Double
    let leftToRight = Bool.random()
}

/// `options` must not be empty.
func weightedPick<T>(_ options: [T], weight: (T) -> Int) -> T {
    var ticket = Int.random(in: 0..<options.reduce(0) { $0 + weight($1) })
    for option in options {
        ticket -= weight(option)
        if ticket < 0 { return option }
    }
    return options[options.count - 1]
}
