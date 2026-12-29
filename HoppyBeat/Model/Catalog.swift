import SwiftUI

/// The sound Hoppy plays on each beat.
enum Kit: String, CaseIterable, Identifiable {
    case wood, drum, bell, piano, frog, voice

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .wood: "🪵"
        case .drum: "🥁"
        case .bell: "🔔"
        case .piano: "🎹"
        case .frog: "🐸"
        case .voice: "🗣️"
        }
    }

    var name: String {
        switch self {
        case .wood: "Tock"
        case .drum: "Drum"
        case .bell: "Bell"
        case .piano: "Song"
        case .frog: "Ribbit"
        case .voice: "Count"
        }
    }

    var tint: Color {
        switch self {
        case .wood: Color(hex: 0xC98B4F)
        case .drum: Color(hex: 0xFF6B6B)
        case .bell: Color(hex: 0xFFC93C)
        case .piano: Color(hex: 0x8E7CFF)
        case .frog: Color(hex: 0x5CC94A)
        case .voice: Color(hex: 0x3BB8F0)
        }
    }

    /// Called on the audio thread: must not allocate.
    func sound(forBeat beat: Int, of beats: Int) -> (slot: Int, gain: Float) {
        let accent = beat == 0
        switch self {
        case .wood: return accent ? (Slot.woodAccent, 1) : (Slot.woodBeat, 0.9)
        case .drum: return accent ? (Slot.drumAccent, 1) : (Slot.drumBeat, 0.85)
        case .bell: return accent ? (Slot.bellAccent, 1) : (Slot.bellBeat, 0.85)
        case .frog: return accent ? (Slot.frogAccent, 1) : (Slot.frogBeat, 0.9)
        case .voice: return (Slot.voiceBase + min(beat, 7), accent ? 1 : 0.85)
        case .piano:
            // Short bars play an arpeggio (do-mi-sol-do), long bars climb the scale.
            let semitone: Int
            if beats == 2 {
                semitone = beat == 0 ? 0 : 7
            } else if beats <= 4 {
                switch beat {
                case 0: semitone = 0
                case 1: semitone = 4
                case 2: semitone = 7
                default: semitone = 12
                }
            } else {
                switch beat {
                case 0: semitone = 0
                case 1: semitone = 2
                case 2: semitone = 4
                case 3: semitone = 5
                case 4: semitone = 7
                case 5: semitone = 9
                case 6: semitone = 11
                default: semitone = 12
                }
            }
            return (Slot.pianoBase + semitone, accent ? 1 : 0.8)
        }
    }
}

/// Tempo presets a six-year-old can understand without reading numbers.
struct SpeedAnimal: Identifiable, Equatable {
    let emoji: String
    let name: String
    let bpm: Int
    var id: String { name }

    static let all = [
        SpeedAnimal(emoji: "🐌", name: "Snail", bpm: 60),
        SpeedAnimal(emoji: "🐢", name: "Turtle", bpm: 76),
        SpeedAnimal(emoji: "🐰", name: "Bunny", bpm: 96),
        SpeedAnimal(emoji: "🐎", name: "Pony", bpm: 120),
        SpeedAnimal(emoji: "🐆", name: "Cheetah", bpm: 144),
        SpeedAnimal(emoji: "🚀", name: "Rocket", bpm: 176),
    ]

    static func nearest(to bpm: Int) -> SpeedAnimal {
        all.min { abs($0.bpm - bpm) < abs($1.bpm - bpm) } ?? all[2]
    }
}

/// Rewards for clapping on the beat.
enum Hat: Int, CaseIterable {
    // The chosen hat is saved by position, so only add new ones at the end.
    case none, bow, daisy, cap, topHat, crown
    case headphones, graduate, butterfly, rainbow, unicorn, dragon
    case dinosaur, lion, peacock, octopus, whale
    case snowman, volcano, circus, ferrisWheel, castle
    case robot, ufo, alien, earth, planet, shootingStar
    case diamond, trophy

    var emoji: String? {
        switch self {
        case .none: nil
        case .bow: "🎀"
        case .daisy: "🌼"
        case .cap: "🧢"
        case .topHat: "🎩"
        case .crown: "👑"
        case .headphones: "🎧"
        case .graduate: "🎓"
        case .butterfly: "🦋"
        case .rainbow: "🌈"
        case .unicorn: "🦄"
        case .dragon: "🐲"
        case .dinosaur: "🦖"
        case .lion: "🦁"
        case .peacock: "🦚"
        case .octopus: "🐙"
        case .whale: "🐳"
        case .snowman: "⛄️"
        case .volcano: "🌋"
        case .circus: "🎪"
        case .ferrisWheel: "🎡"
        case .castle: "🏰"
        case .robot: "🤖"
        case .ufo: "🛸"
        case .alien: "👽"
        case .earth: "🌍"
        case .planet: "🪐"
        case .shootingStar: "💫"
        case .diamond: "💎"
        case .trophy: "🏆"
        }
    }

    var starsNeeded: Int {
        switch self {
        case .none: 0
        case .bow: 5
        case .daisy: 12
        case .cap: 20
        case .topHat: 35
        case .crown: 60
        case .headphones: 100
        case .graduate: 250
        case .butterfly: 500
        case .rainbow: 1_000
        case .unicorn: 2_500
        case .dragon: 5_000
        case .dinosaur: 7_500
        case .lion: 10_000
        case .peacock: 15_000
        case .octopus: 20_000
        case .whale: 30_000
        case .snowman: 40_000
        case .volcano: 50_000
        case .circus: 75_000
        case .ferrisWheel: 100_000
        case .castle: 150_000
        case .robot: 200_000
        case .ufo: 250_000
        case .alien: 300_000
        case .earth: 400_000
        case .planet: 500_000
        case .shootingStar: 600_000
        case .diamond: 750_000
        case .trophy: 1_000_000
        }
    }

    static func unlocked(stars: Int) -> [Hat] {
        allCases.filter { stars >= $0.starsNeeded }
    }

    static func next(after stars: Int) -> Hat? {
        allCases.first { $0.starsNeeded > stars }
    }
}

/// Tunes hidden behind the sun. Each tap plays one note; the player brings the rhythm.
struct SecretSong {
    let emoji: String
    let title: String
    /// Semitones above C (negative below it), within `Slot.pianoRange`.
    let notes: [Int]

    /// Notes are written as on the piano: `C D Eb E F F# G Ab A Bb B`, with `c` for the C an octave
    /// up and `G, Ab, A, Bb, B,` for the notes just below. One line per line of the lyrics; `verses` plays it all again.
    private init(_ emoji: String, _ title: String, verses: Int = 1, _ notes: String) {
        self.emoji = emoji
        self.title = title
        let verse = notes.split(whereSeparator: \.isWhitespace).compactMap { Self.semitones[String($0)] }
        self.notes = Array(repeating: verse, count: verses).flatMap { $0 }
    }

    private static let semitones = ["G,": -5, "Ab,": -4, "A,": -3, "Bb,": -2, "B,": -1,
                                    "C": 0, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7,
                                    "Ab": 8, "A": 9, "Bb": 10, "B": 11, "c": 12]

    static let all = [
        SecretSong("🎄", "Jingle Bells", """
            E E E E E E E G C D E
            F F F F F E E E E E D D E D G
            E E E E E E E G C D E
            F F F F F E E E E G G F D C
            """),
        SecretSong("🌟", "Twinkle, Twinkle", """
            C C G G A A G F F E E D D C
            G G F F E E D G G F F E E D
            C C G G A A G F F E E D D C
            """),
        SecretSong("🐑", "Mary's Lamb", verses: 2, """
            E D C D E E E D D D E G G
            E D C D E E E E D D E D C
            """),
        SecretSong("🐯", "Two Tigers", """
            C D E C C D E C
            E F G E F G
            G A G F E C G A G F E C
            C G, C C G, C
            """),
        SecretSong("🥐", "Hot Cross Buns", verses: 2, """
            E D C E D C
            C C C C D D D D E D C
            """),
        SecretSong("🎻", "Ode to Joy", """
            E E F G G F E D C C D E E D D
            E E F G G F E D C C D E D C C
            D D E C D E F E C D E F E D C D G,
            E E F G G F E D C C D E D C C
            """),
        SecretSong("🌉", "London Bridge", verses: 2, """
            G A G F E F G D E F E F G
            G A G F E F G D G E C
            """),
        SecretSong("🚣", "Row Your Boat", verses: 2, """
            C C C D E E D E F G
            c c c G G G E E E C C C G F E D C
            """),
        SecretSong("🚜", "Old MacDonald", """
            F F F C D D C A A G G F
            C F F F C D D C A A G G F
            C C F F F C C F F F
            F F F F F F F F F F F F
            F F F C D D C A A G G F
            """),
        SecretSong("🎂", "Happy Birthday", verses: 2, """
            C C D C F E C C D C G F
            C C c A F E D Bb Bb A F G F
            """),
        SecretSong("🕷️", "Itsy Bitsy Spider", """
            C F F F G A A A G F G A F
            A A Bb c c Bb A Bb c A
            F F G A A G F G A F
            C C F F F G A A A G F G A F
            """),
        SecretSong("🚌", "Wheels on the Bus", verses: 2, """
            C F F F F A c A F
            G E C c A F
            C F F F F A c A F
            G C C F
            """),
        SecretSong("🥁", "This Old Man", verses: 2, """
            G E G G E G
            A G F E D E F
            E F G C C C C C D E F G
            G D D F E D C
            """),
        SecretSong("💃", "Skip to My Lou", verses: 2, """
            E C E E E G
            D B, D D D F
            E C E E E G
            D E F E D C C
            """),
        SecretSong("🎺", "When the Saints", verses: 2, """
            C E F G C E F G
            C E F G E C E D
            E E D C C E G G G F
            E F G E C D C
            """),
        SecretSong("🪶", "Yankee Doodle", verses: 2, """
            C C D E C E D
            C C D E C B,
            C C D E F E D C
            B, G, A, B, C C
            """),
        SecretSong("🌙", "Lullaby", """
            E E G E E G
            E G c B A A G
            D E F D D E F
            D F B A G B c
            C C c A F G E C F G A G
            C C c A F G E C F E D C
            """),
        SecretSong("🌽", "Farmer in the Dell", verses: 2, """
            G, C C C C C
            D E E E E E
            G G A G E C
            D E E D D C
            """),
        SecretSong("🎈", "Pop Goes the Weasel", verses: 2, """
            C C D D E G E C
            G, C C D D E C
            G, C C D D E G E C
            A D F E C
            """),
        SecretSong("🐭", "Three Blind Mice", """
            E D C E D C
            G F F E G F F E
            G c c B A B c G G
            G c c c B A B c G G
            G c c c B A B c G G G
            F E D C
            """),
        SecretSong("🎅", "Merry Christmas", """
            C F F G F E D D
            D G G A G F E C
            C A A Bb A G F D
            C C D G E F
            C F F F E E F E D C
            G A G F c C
            C C D G E F
            """),
        SecretSong("🕯️", "Au Clair de la Lune", """
            C C C D E D C E D D C
            C C C D E D C E D D C
            D D D D A, A, D C B, A, G,
            C C C D E D C E D D C
            """),
        SecretSong("🛶", "Lightly Row", """
            G E E F D D C D E F G G G
            G E E F D D C E G G C
            D D D D D E F E E E E E F G
            G E E F D D C E G G C
            """),
        SecretSong("🎉", "Can-Can", """
            C D F E D G G
            G A E F D D
            D F E D C c B A G F E D
            C D F E D G G
            G A E F D D
            D F E D C G D E C
            """),
        SecretSong("🩰", "Minuet", """
            G C D E F G C C
            A F G A B c C C
            F G F E D E F E D C B, C D E C D
            G C D E F G C C
            A F G A B c C C
            F G F E D E F E D C D E D C B, C
            """),
        SecretSong("🎁", "Deck the Halls", """
            G F E D C D E C D E F D E D C B, C
            G F E D C D E C D E F D E D C B, C
            D E F D E F G D E F# G A B c B A G
            G F E D C D E C A A A A G F E D C
            """),
        SecretSong("👼", "Silent Night", """
            D E D B, D E D B,
            A A F# G G D
            E E G F# E D E D B,
            E E G F# E D E D B,
            A A c A F# G B
            G D B, D C A, G,
            """),
        SecretSong("🔔", "Joy to the World", """
            c B A G F E D C
            G A A B B c
            c c B A G G F E
            c c B A G G F E
            E E E E E F G
            F E D D D D E F
            E D C c A G F E F E D C
            """),
        SecretSong("🤗", "More We Get Together", """
            C G A G F E C C D G, G, E C
            C G A G F E C C D G, G, C
            C D G, G, E C C D G, G, E C
            C G A G F E C C D G, G, C
            """),
        SecretSong("🌊", "My Bonnie", """
            C A G F G F D C A,
            C A G F F E F G
            C A G F G F D C A,
            C D G F E D E F
            """),
        SecretSong("🥳", "Auld Lang Syne", verses: 2, """
            G, C C C E D C D E C C E G A
            A G E E C D C D E C A, A, G, C
            """),
        SecretSong("🐤", "Alouette", verses: 2, """
            C D E E D C D E C G,
            C D E E D C D E C
            """),
        SecretSong("🧌", "The Mountain King", verses: 2, """
            A, B, C D E C E Eb B, Eb D Bb, D
            A, B, C D E C E A G E C E G
            """),
        SecretSong("🎼", "Little Night Music", verses: 2, """
            C G, C G, C G, C E G
            F D F D F D B, D G,
            """),
        SecretSong("😲", "Surprise Symphony", verses: 2, """
            C C E E G G E F F D D B, B, G,
            C C E E G G E c c F# F# G
            """),
        SecretSong("🐶", "B-I-N-G-O", """
            C F F C C D D C
            C F F G G A F
            A A Bb Bb Bb G G A A A F F G G G
            F E C D E F F
            """),
        SecretSong("👏", "If You're Happy", """
            G, G, C C C C C C B, C D
            G, G, D D D D D D C D E
            E E F F F F A A F F E E E D C C
            E E D D D C B, B, A, B, C
            """),
        SecretSong("🌅", "New World", verses: 2, """
            E G G E D C D E G E D
            E G G E D C D E D C C
            """),
        SecretSong("⛄️", "Good King Wenceslas", """
            C C C D C C G, A, G, A, B, C C
            C C C D C C G, A, G, A, B, C C
            G F E D E D C A, G, A, B, C C
            G, G, A, B, C C D G F E D C F C
            """),
        SecretSong("🌹", "Für Elise", """
            c B c B c G Bb Ab F
            Ab, C F G C E G Ab
            C c B c B c G Bb Ab F
            Ab, C F G C Ab G F
            """),
    ]

    /// The first songs are there from the start. After them, each of these brings one more.
    private static let starsForMore = [
        100, 250, 400, 600, 800, 1_000, 1_250, 1_500, 2_000, 2_500, 3_000, 4_000,
        5_000, 6_000, 7_500, 10_000, 12_500, 15_000, 17_500, 20_000, 25_000, 30_000, 40_000, 50_000,
    ]

    /// Every song, with the stars it takes for the sun to know it.
    static let allWithStars: [(song: SecretSong, stars: Int)] = zip(all, Array(repeating: 0, count: all.count - starsForMore.count) + starsForMore)
        .map { (song: $0, stars: $1) }

    /// Every song the sun knows by now, in a random order that doesn't begin with the one just played.
    static func shuffled(stars: Int, after last: SecretSong? = nil) -> [SecretSong] {
        var songs = allWithStars.filter { $0.stars <= stars }.map(\.song).shuffled()
        if songs[0].title == last?.title { songs.swapAt(0, songs.count - 1) }
        return songs
    }
}

extension Int {
    /// Big goals are shortened (250K, 1M) to leave room for everything around them.
    var asGoal: String {
        self < 100_000 ? formatted() : formatted(.number.notation(.compactName))
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
