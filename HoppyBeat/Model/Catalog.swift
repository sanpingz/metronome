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
    case headphones, graduate, butterfly, rainbow, unicorn, dragon, diamond, trophy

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
        case .diamond: 7_500
        case .trophy: 10_000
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

    /// Notes are written as on the piano: `C D E F G A Bb B`, with `c` for the C an octave up and
    /// `G,` for the G below. One line per line of the lyrics; `verses` plays it all again.
    private init(_ emoji: String, _ title: String, verses: Int = 1, _ notes: String) {
        self.emoji = emoji
        self.title = title
        let verse = notes.split(whereSeparator: \.isWhitespace).compactMap { Self.semitones[String($0)] }
        self.notes = Array(repeating: verse, count: verses).flatMap { $0 }
    }

    private static let semitones = ["G,": -5, "C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "Bb": 10, "B": 11, "c": 12]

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
    ]
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
