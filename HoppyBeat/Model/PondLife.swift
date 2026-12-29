import SwiftUI

/// What a finger found on the pond.
enum PondTarget: Equatable {
    case sun, hoppy, flower, reeds, water, nightAir, nothing
    case cloud(Int)
}

/// A little surprise for poking around while the beat is stopped.
struct PondSecret: Identifiable {
    enum Kind: Equatable {
        case fish(String), bug(String), dragonfly, rain(cloud: Int), shootingStar, fireflies
    }

    let id = UUID()
    let kind: Kind
    /// Where the finger was, as a fraction of the pond.
    let spot: UnitPoint
    let time: Double
    let seed = Int.random(in: 0...9_999)

    /// `nil` where nothing is hiding.
    init?(at target: PondTarget, spot: UnitPoint, isNight: Bool, time: Double) {
        switch target {
        case .water: kind = .fish(Self.pick(Self.catches))
        case .flower: kind = .bug(Self.pick(Self.bugs))
        case .reeds: kind = .dragonfly
        case .cloud(let i): kind = .rain(cloud: i)
        case .nightAir: kind = .fireflies
        case .sun where isNight: kind = .shootingStar
        case .sun, .hoppy, .nothing: return nil
        }
        self.spot = spot
        self.time = time
    }

    var duration: Double {
        switch kind {
        case .fish: 2.2
        case .bug: 4
        case .dragonfly: 5
        case .rain: 9
        case .shootingStar: 2
        case .fireflies: 4
        }
    }

    // What jumps out, and how often. Repeats are fine: the rare ones are worth waiting for.
    static let catches = [("🐟", 12), ("🐠", 12), ("🐡", 6), ("🦐", 4), ("🐬", 2), ("🐙", 2), ("🥾", 1)]
    static let bugs = [("🐝", 6), ("🐞", 4), ("🦋", 3)]

    private static func pick(_ options: [(String, Int)]) -> String {
        weightedPick(options) { $0.1 }.0
    }
}

/// Someone who crosses the pond now and then while the player claps on the beat.
struct Visitor: Equatable {
    enum Hours { case day, night, always }

    let emoji: String
    let name: String
    /// How likely to come by, compared to the others.
    let weight: Int
    let flies: Bool
    var hours = Hours.always

    var isGoldenFrog: Bool { self == Self.goldenFrog }

    static let goldenFrog = Visitor(emoji: "🐸", name: "Golden frog", weight: 1, flies: false)

    static let all = [
        Visitor(emoji: "🦆", name: "Duck", weight: 12, flies: false),
        Visitor(emoji: "🐢", name: "Turtle", weight: 12, flies: false),
        Visitor(emoji: "🦢", name: "Swan", weight: 7, flies: false),
        Visitor(emoji: "🦫", name: "Beaver", weight: 5, flies: false),
        Visitor(emoji: "⛵️", name: "Sailboat", weight: 4, flies: false),
        Visitor(emoji: "🐊", name: "Crocodile", weight: 2, flies: false),
        Visitor(emoji: "🐳", name: "Whale", weight: 1, flies: false),
        Visitor(emoji: "🦋", name: "Butterfly", weight: 10, flies: true, hours: .day),
        Visitor(emoji: "🐦", name: "Bird", weight: 8, flies: true, hours: .day),
        Visitor(emoji: "🎈", name: "Balloon", weight: 4, flies: true, hours: .day),
        Visitor(emoji: "🪁", name: "Kite", weight: 3, flies: true, hours: .day),
        Visitor(emoji: "🦜", name: "Parrot", weight: 2, flies: true, hours: .day),
        Visitor(emoji: "🦉", name: "Owl", weight: 10, flies: true, hours: .night),
        Visitor(emoji: "🦇", name: "Bat", weight: 8, flies: true, hours: .night),
        Visitor(emoji: "🛸", name: "Flying saucer", weight: 2, flies: true, hours: .night),
        goldenFrog,
    ]

    /// Anyone who is up at this hour, except the one who came last.
    static func random(isNight: Bool, after last: Visitor?) -> Visitor {
        let awake = all.filter { $0 != last && $0.hours != (isNight ? .day : .night) }
        return weightedPick(awake) { $0.weight }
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
