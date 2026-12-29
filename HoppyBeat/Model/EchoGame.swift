/// A short rhythm, built from the same pieces children first learn to clap.
struct Rhythm: Equatable {
    enum Cell: Equatable {
        case ta, titi, rest, taaTi

        /// When its notes start, in beats.
        var onsets: [Double] {
            switch self {
            case .ta: [0]
            case .titi: [0, 0.5]
            case .rest: []
            case .taaTi: [0, 1.5]
            }
        }

        var beats: Double { self == .taaTi ? 2 : 1 }
    }

    static let longest: Double = 8

    /// Always ends with a plain "ta", so it sounds finished.
    private(set) var cells: [Cell]

    var beats: Double { cells.reduce(0) { $0 + $1.beats } }

    var onsets: [Double] {
        var start = 0.0
        return cells.flatMap { cell in
            defer { start += cell.beats }
            return cell.onsets.map { start + $0 }
        }
    }

    /// The same rhythm with one more piece just before the end.
    func adding(_ cell: Cell) -> Rhythm {
        Rhythm(cells: cells.dropLast() + [cell, .ta])
    }

    /// Whether each note came at the right moment after the one before. Only the shape of the
    /// rhythm counts: playing all of it slower or faster than Hoppy is fine.
    func marks(for taps: [Double], beat: Double) -> [Bool] {
        let onsets = onsets
        guard taps.count == onsets.count, let first = taps.first, let last = taps.last, onsets.count > 1 else {
            return onsets.indices.map { _ in false }
        }
        let ownBeat = ((last - first) / (onsets[onsets.count - 1] - onsets[0])).clamped(to: beat * 0.6...beat * 1.7)
        return onsets.indices.map { i in
            guard i > 0 else { return true }
            let expected = onsets[i] - onsets[i - 1]
            let played = (taps[i] - taps[i - 1]) / ownBeat
            // Less than halfway to an even "ta ta ta", which must not pass for "ta ti-ti ta".
            return abs(played - expected) <= 0.24 * max(1, expected)
        }
    }
}

/// Hoppy plays a rhythm, the player claps it back, and it grows. There is no losing and no end.
struct EchoGame: Equatable {
    enum Phase { case listening, yourTurn, right, wrong }

    private(set) var level = 1
    private(set) var rhythm = Rhythm(cells: [.ta, .ta, .ta])
    private(set) var misses = 0
    /// Which notes were on time, once the player is done.
    private(set) var marks: [Bool] = []
    var phase = Phase.listening
    /// How many notes have been played so far, by Hoppy or by the player.
    var played = 0

    /// Every few levels there is a new rhythm with a new kind of piece in it.
    private static let levelsPerStage = 5

    mutating func finish(taps: [Double], beat: Double) {
        marks = rhythm.marks(for: taps, beat: beat)
        phase = marks.allSatisfy { $0 } ? .right : .wrong
        misses = phase == .right ? 0 : misses + 1
    }

    /// After a hit the rhythm grows. After a miss it comes again, and after two an easier one does.
    mutating func moveOn() {
        if phase == .right {
            level += 1
            let grown = rhythm.adding(Self.piece(for: level, after: rhythm.cells.dropLast().last))
            let isNewStage = (level - 1) % Self.levelsPerStage == 0
            rhythm = isNewStage || grown.beats > Rhythm.longest ? Self.freshRhythm(for: level) : grown
        } else if misses >= 2 {
            level = max(1, level - 1)
            misses = 0
            rhythm = Self.freshRhythm(for: level)
        }
        listenAgain()
    }

    mutating func listenAgain() {
        phase = .listening
        played = 0
        marks = []
    }

    private static func freshRhythm(for level: Int) -> Rhythm {
        let stage = (level - 1) / levelsPerStage
        let length = 3 + min(stage, 2) + (level - 1) % levelsPerStage / 2
        var rhythm = Rhythm(cells: [.ta, .ta])
        while rhythm.cells.count < length || rhythm.onsets.count < 3 {
            rhythm = rhythm.adding(piece(for: level, after: rhythm.cells.dropLast().last))
        }
        return rhythm.beats > Rhythm.longest ? freshRhythm(for: level) : rhythm
    }

    private static func piece(for level: Int, after last: Rhythm.Cell?) -> Rhythm.Cell {
        var pieces: [(Rhythm.Cell, Int)] = [(.ta, 3), (.titi, 4)]
        // The first surprise, right after "ta ta ta".
        if level == 2 { pieces = [(.titi, 1)] }
        if level > levelsPerStage, last != .rest { pieces.append((.rest, 3)) }
        if level > levelsPerStage * 2 { pieces.append((.taaTi, 3)) }
        return weightedPick(pieces) { $0.1 }.0
    }
}
