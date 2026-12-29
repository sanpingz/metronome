import SwiftUI
import UIKit
import QuartzCore

/// Where we are in the beat right now, as heard from the speaker.
struct BeatClock {
    let index: Int
    let beatInBar: Int
    let nextBeatInBar: Int
    let beatsPerBar: Int
    /// Seconds since the current beat was heard.
    let since: Double
    /// Seconds between this beat and the next one.
    let interval: Double
}

struct TapFeedback: Equatable {
    enum Kind { case perfect, great, early, late }
    let kind: Kind
    let time: Double
}

struct Celebration: Equatable {
    let emoji: String
    let title: String
    let time: Double
    let seed: Int
}

@Observable @MainActor
final class BeatModel {
    static let tempoRange = 30...200
    static let beatRange = 1...8
    static let sleepAfter: Double = 30

    private(set) var bpm: Int
    private(set) var beatsPerBar: Int
    private(set) var kit: Kit
    private(set) var hat: Hat
    private(set) var stars: Int
    private(set) var streak = 0
    private(set) var isPlaying = false
    private(set) var feedback: TapFeedback?
    private(set) var celebration: Celebration?
    private(set) var lastInteraction = CACurrentMediaTime()
    private(set) var hopTime: Double = -100
    private(set) var tapTempoTime: Double = -100
    private(set) var clapTime: Double = -100
    private(set) var clapsThisRun = 0
    /// The next note of the secret song, or `nil` when none is being played.
    private(set) var songNote: Int?
    private(set) var song = SecretSong.all[0]
    /// The echo game, or `nil` when it isn't being played.
    private(set) var echo: EchoGame?
    /// Surprises around the pond that are still going on, or only just over.
    private(set) var secrets: [PondSecret] = []
    /// The latest visitor to cross the pond.
    private(set) var visit: Visit?
    /// The ids of every sticker found so far.
    private(set) var stickers: Set<String>
    /// Found since the sticker book was last open.
    private(set) var freshStickers: Set<String>
    var showsStickerBook = false
    /// Shown on the pond for a moment.
    private(set) var newSticker: Sticker?
    /// Some visitors only come by day, and some secrets only by night.
    @ObservationIgnored var isNight = false

    @ObservationIgnored let engine = MetronomeEngine()
    @ObservationIgnored private let voice = VoiceCounter()
    @ObservationIgnored private let liveActivity = LiveActivityController()
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var tapTimes: [Double] = []
    @ObservationIgnored private var sunTapTimes: [Double] = []
    /// The songs still to come this round, saved by title. Never empty.
    @ObservationIgnored private var songQueue: [SecretSong]
    @ObservationIgnored private var clapsSinceVisit = 0
    @ObservationIgnored private var echoTaps: [Double] = []
    /// Hoppy playing the rhythm, or waiting for the player.
    @ObservationIgnored private var echoTask: Task<Void, Never>?
    @ObservationIgnored private var lastScoredBeat = -1
    @ObservationIgnored private var lastHapticBeat = -1
    @ObservationIgnored private var watcher: Timer?
    @ObservationIgnored private let softHaptic = UIImpactFeedbackGenerator(style: .light)
    @ObservationIgnored private let strongHaptic = UIImpactFeedbackGenerator(style: .heavy)
    @ObservationIgnored private let successHaptic = UINotificationFeedbackGenerator()

    init() {
        let d = UserDefaults.standard
        let savedBPM = d.integer(forKey: "bpm")
        let savedBeats = d.integer(forKey: "beats")
        bpm = savedBPM == 0 ? 96 : savedBPM.clamped(to: Self.tempoRange)
        beatsPerBar = savedBeats == 0 ? 4 : savedBeats.clamped(to: Self.beatRange)
        kit = Kit(rawValue: d.string(forKey: "kit") ?? "") ?? .wood
        let savedStars = max(0, d.integer(forKey: "stars"))
        let savedHat = Hat(rawValue: d.integer(forKey: "hat")) ?? .none
        stars = savedStars
        let savedSongs = (d.stringArray(forKey: "songQueue") ?? []).compactMap { title in
            SecretSong.all.first { $0.title == title }
        }
        stickers = Set(d.stringArray(forKey: "stickers") ?? [])
        freshStickers = Set(d.stringArray(forKey: "freshStickers") ?? [])
        songQueue = savedSongs.isEmpty ? SecretSong.shuffled() : savedSongs
        hat = Hat.unlocked(stars: savedStars).contains(savedHat) ? savedHat : .none

        let (b, n, k) = (Double(bpm), beatsPerBar, kit)
        engine.update {
            $0.bpm = b
            $0.beatsPerBar = n
            $0.kit = k
        }
        // A background launch (e.g. the Live Activity's Stop button after a crash) must not
        // start audio: a running engine would keep the app awake indefinitely.
        if UIApplication.shared.applicationState != .background {
            engine.start()
        }
        engine.onPlaybackInterrupted = { [weak self] in
            guard let self, self.isPlaying else { return }
            self.stop()
        }
        BeatRemote.onStop = { [weak self] in
            guard let self, self.isPlaying else { return false }
            self.stop()
            return true
        }

        voice.renderCounts(upTo: 8) { [weak self] clips in
            guard let self else { return }
            for (i, clip) in clips.enumerated() {
                self.engine.install(clip, at: Slot.voiceBase + i)
            }
        }
    }

    // MARK: - Settings

    func setBPM(_ value: Int) {
        touch()
        let v = value.clamped(to: Self.tempoRange)
        guard v != bpm else { return }
        bpm = v
        defaults.set(v, forKey: "bpm")
        engine.update { $0.bpm = Double(v) }
        refreshActivity()
    }

    func nudgeBPM(_ delta: Int) {
        setBPM(bpm + delta)
    }

    func setBeats(_ value: Int) {
        touch()
        let v = value.clamped(to: Self.beatRange)
        guard v != beatsPerBar else { return }
        beatsPerBar = v
        defaults.set(v, forKey: "beats")
        engine.update { $0.beatsPerBar = v }
        refreshActivity()
        if !isPlaying { hop() }
    }

    func selectKit(_ newKit: Kit) {
        touch()
        kit = newKit
        defaults.set(newKit.rawValue, forKey: "kit")
        engine.update { $0.kit = newKit }
        refreshActivity()
        if !isPlaying {
            let pick = newKit.sound(forBeat: 0, of: beatsPerBar)
            engine.trigger(slot: pick.slot, gain: pick.gain)
        }
    }

    func cycleHat() {
        touch()
        let options = Hat.unlocked(stars: stars)
        guard options.count > 1 else { return }
        let i = options.firstIndex(of: hat) ?? 0
        hat = options[(i + 1) % options.count]
        defaults.set(hat.rawValue, forKey: "hat")
        hopTime = CACurrentMediaTime()
        refreshActivity()
    }

    // MARK: - Transport

    func togglePlay() {
        isPlaying ? stop() : start()
    }

    func start() {
        touch()
        engine.start()
        lastScoredBeat = -1
        lastHapticBeat = -1
        streak = 0
        clapsThisRun = 0
        songNote = nil
        stopEcho()
        secrets = []
        feedback = nil
        engine.play()
        isPlaying = true
        UIApplication.shared.isIdleTimerDisabled = true
        startWatcher()
        liveActivity.start(activityState)
    }

    func stop() {
        touch()
        engine.stop()
        isPlaying = false
        UIApplication.shared.isIdleTimerDisabled = false
        watcher?.invalidate()
        watcher = nil
        liveActivity.end()
        // Stopped from the Lock Screen (or by a call / unplugged headphones) while in the
        // background: release the engine so iOS can suspend the app.
        if UIApplication.shared.applicationState == .background {
            engine.pause()
        }
    }

    /// A playing metronome keeps going with the screen locked or the app in the background
    /// (the `audio` background mode keeps the engine alive). Only visuals and haptics pause.
    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            engine.start()
            if isPlaying, watcher == nil { startWatcher() }
        case .background:
            // Haptics don't fire in the background, so don't wake the CPU 120 times a second.
            watcher?.invalidate()
            watcher = nil
            stopEcho()
            // With nothing playing, let iOS suspend the app instead of running a silent engine.
            if !isPlaying { engine.pause() }
        default:
            break
        }
    }

    // MARK: - Play along

    /// Taps on the pond: clap along while playing, make Hoppy jump and find secrets while stopped.
    func stageTapped(on target: PondTarget, at spot: UnitPoint) {
        if isPlaying || echo != nil {
            clap()
            return
        }
        touch()
        // A song waits however long the player takes, even while Hoppy naps. Play puts it away.
        if let note = songNote {
            singNote(note)
            return
        }
        let secret = PondSecret(at: target, spot: spot, isNight: isNight, time: CACurrentMediaTime())
        if let secret { reveal(secret) }
        if target == .sun {
            hop()
            sunTapped()
        } else {
            sunTapTimes.removeAll()
            if secret == nil { hop() }
        }
    }

    // MARK: - Shh! 🤫

    /// Tickle the sun (or the sleeping moon) three times and the pond becomes a piano:
    /// every tap plays the next note, in whatever rhythm the player likes. Each visit to the
    /// sun brings a surprise song, and none comes back until all the others have had a turn.
    private func sunTapped() {
        let now = CACurrentMediaTime()
        if let last = sunTapTimes.last, now - last > 3 { sunTapTimes.removeAll() }
        sunTapTimes.append(now)
        guard sunTapTimes.count >= 3 else { return }
        sunTapTimes.removeAll()
        let next = songQueue.removeFirst()
        if songQueue.isEmpty { songQueue = SecretSong.shuffled(after: next) }
        defaults.set(songQueue.map(\.title), forKey: "songQueue")
        begin(next)
    }

    private func begin(_ newSong: SecretSong) {
        song = newSong
        songNote = 0
        // Just a chime: the confetti waits for the end of the song.
        engine.trigger(slot: Slot.bellAccent, gain: 0.5)
    }

    /// Hoppy jumps for joy, and lets the secret make the sound.
    private func reveal(_ secret: PondSecret) {
        secrets.removeAll { secret.time - $0.time > $0.duration }
        // Plenty for eager fingers, without filling the pond.
        if secrets.count >= 8 { secrets.removeFirst() }
        secrets.append(secret)
        hopTime = secret.time
        switch secret.kind {
        case .fish:
            // The water is a xylophone: low notes on the left, high ones on the right.
            let scale = [0, 2, 4, 7, 9, 12]
            let i = Int(secret.spot.x * Double(scale.count)).clamped(to: 0...scale.count - 1)
            engine.trigger(slot: Slot.pianoBase + scale[i], gain: 0.8)
        case .bug: engine.trigger(slot: Slot.pianoBase + 7, gain: 0.6)
        case .dragonfly: engine.trigger(slot: Slot.pianoBase + 12, gain: 0.6)
        case .fireflies: engine.trigger(slot: Slot.pianoBase + 4, gain: 0.6)
        case .rain: engine.trigger(slot: Slot.bellBeat, gain: 0.5)
        case .shootingStar: break // The moon already makes Hoppy croak.
        }
        collect(secret.sticker)
    }

    // MARK: - Echo game

    func startEcho() {
        guard !isPlaying else { return }
        touch()
        songNote = nil
        secrets = []
        streak = 0
        echo = EchoGame()
        playRhythm(after: 0.8)
    }

    func stopEcho() {
        echoTask?.cancel()
        echoTask = nil
        echo = nil
    }

    /// Seconds per beat: the metronome's own speed, unless that is too slow to remember or too fast to clap.
    private var echoBeat: Double { 60 / Double(bpm.clamped(to: 60...100)) }

    private func playRhythm(after pause: Double, reminders: Int = 2) {
        guard let rhythm = echo?.rhythm else { return }
        let beat = echoBeat
        runEcho { model in
            try await Task.sleep(for: .seconds(pause))
            model.touch()
            let start = CACurrentMediaTime()
            for (i, onset) in rhythm.onsets.enumerated() {
                // Always from the start, so that small delays don't add up.
                try await Task.sleep(for: .seconds(max(0, start + onset * beat - CACurrentMediaTime())))
                model.engine.trigger(slot: Slot.frogBeat)
                model.hopTime = CACurrentMediaTime()
                model.echo?.played = i + 1
            }
            try await Task.sleep(for: .seconds(beat * 0.75))
            model.echoTaps = []
            model.echo?.played = 0
            model.echo?.phase = .yourTurn
            // Play it again for someone who hesitates, but not forever.
            guard reminders > 0 else { return }
            try await Task.sleep(for: .seconds(8))
            model.echo?.listenAgain()
            model.playRhythm(after: 0.3, reminders: reminders - 1)
        }
    }

    private func echoTap() {
        guard let game = echo, game.phase == .yourTurn else { return }
        let now = CACurrentMediaTime()
        echoTaps.append(now)
        echo?.played = echoTaps.count
        clapTime = now
        hopTime = now
        engine.trigger(slot: Slot.clap, gain: 0.8)
        if echoTaps.count == game.rhythm.onsets.count {
            finishEcho()
        } else {
            // Stopped halfway: that's all there is.
            runEcho { model in
                try await Task.sleep(for: .seconds(3.5))
                model.finishEcho()
            }
        }
    }

    private func finishEcho() {
        echo?.finish(taps: echoTaps, beat: echoBeat)
        guard let game = echo else { return }
        if game.phase == .right {
            engine.trigger(slot: Slot.bellAccent, gain: 0.5)
            for _ in game.rhythm.onsets { award() }
        }
        runEcho { model in
            try await Task.sleep(for: .seconds(1.6))
            model.echo?.moveOn()
            model.playRhythm(after: 0.5)
        }
    }

    /// One thing at a time: starting the next step calls off the one before.
    private func runEcho(_ step: @escaping @MainActor (BeatModel) async throws -> Void) {
        echoTask?.cancel()
        echoTask = Task { [weak self] in
            guard let self else { return }
            // Only ever interrupted by being called off.
            try? await step(self)
        }
    }

    // MARK: - Stickers

    private func collect(_ sticker: Sticker?) {
        guard let sticker, stickers.insert(sticker.id).inserted else { return }
        freshStickers.insert(sticker.id)
        saveStickers()
        newSticker = sticker
        // Visitors keep quiet while the beat plays, and so do their stickers.
        if !isPlaying { engine.trigger(slot: Slot.bellBeat, gain: 0.4) }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.newSticker == sticker { self?.newSticker = nil }
        }
        if Sticker.all.allSatisfy({ $0.page != sticker.page || stickers.contains($0.id) }) {
            celebrate("🏅", "Page full!")
        }
    }

    /// A song's sticker plays the song again; the others just say hello.
    func stickerTapped(_ sticker: Sticker) {
        touch()
        if let song = sticker.song, !isPlaying {
            begin(song)
        } else {
            engine.trigger(slot: Slot.pianoBase + ([0, 4, 7, 12].randomElement() ?? 0), gain: 0.6)
        }
    }

    func closeStickerBook() {
        touch()
        freshStickers = []
        saveStickers()
    }

    private func saveStickers() {
        defaults.set(stickers.sorted(), forKey: "stickers")
        defaults.set(freshStickers.sorted(), forKey: "freshStickers")
    }

    private func singNote(_ note: Int) {
        hopTime = CACurrentMediaTime()
        engine.trigger(slot: Slot.pianoBase + song.notes[note], gain: 1)
        if note + 1 < song.notes.count {
            songNote = note + 1
        } else {
            songNote = nil
            celebrate("🌟", "Bravo!")
            collect(.named(song.title, on: .songs))
        }
    }

    func clap() {
        touch()
        if echo != nil {
            echoTap()
            return
        }
        clapTime = CACurrentMediaTime()
        engine.trigger(slot: Slot.clap, gain: 0.8)
        guard isPlaying else {
            hopTime = CACurrentMediaTime()
            return
        }
        clapsThisRun += 1
        score(at: CACurrentMediaTime() - 0.015)
    }

    /// Tap the drum a few times and the metronome follows your speed.
    func tapTempo() {
        touch()
        let now = CACurrentMediaTime()
        tapTempoTime = now
        engine.trigger(slot: Slot.drumBeat, gain: 0.9)
        if let last = tapTimes.last, now - last > 2 { tapTimes.removeAll() }
        tapTimes.append(now)
        if tapTimes.count > 6 { tapTimes.removeFirst() }
        guard tapTimes.count >= 2 else { return }
        let gaps = zip(tapTimes.dropFirst(), tapTimes).map { $0 - $1 }
        let average = gaps.reduce(0, +) / Double(gaps.count)
        setBPM(Int((60 / average).rounded()))
    }

    func isSleeping(at t: Double) -> Bool {
        !isPlaying && t - lastInteraction > Self.sleepAfter
    }

    func clock(at t: Double) -> BeatClock? {
        guard isPlaying else { return nil }
        let events = engine.recentEvents()
        guard let last = events.filter({ $0.time <= t }).max(by: { $0.index < $1.index }) else { return nil }
        let next = events.first { $0.index == last.index + 1 }
        let interval = next.map { $0.time - last.time } ?? 60 / Double(bpm)
        let nextBeat = next?.beatInBar ?? (last.beatInBar + 1) % max(1, beatsPerBar)
        return BeatClock(index: last.index,
                         beatInBar: last.beatInBar,
                         nextBeatInBar: nextBeat,
                         beatsPerBar: last.beatsPerBar,
                         since: t - last.time,
                         interval: max(0.1, interval))
    }

    // MARK: - Private

    private func touch() {
        lastInteraction = CACurrentMediaTime()
    }

    private var activityState: BeatActivityAttributes.ContentState {
        let speed = SpeedAnimal.nearest(to: bpm)
        return .init(bpm: bpm, beatsPerBar: beatsPerBar,
                     speedEmoji: speed.emoji, speedName: speed.name,
                     kitEmoji: kit.emoji, kitName: kit.name,
                     hat: hat.emoji)
    }

    /// Keeps the Lock Screen / Dynamic Island in step with the settings while playing.
    private func refreshActivity() {
        guard isPlaying else { return }
        liveActivity.update(activityState)
    }

    private func hop() {
        hopTime = CACurrentMediaTime()
        engine.trigger(slot: Slot.frogAccent, gain: 0.9)
    }

    private func score(at t: Double) {
        let events = engine.recentEvents()
        let interval = 60 / Double(bpm)
        var candidates = events.map { (index: $0.index, time: $0.time) }
        if let newest = events.max(by: { $0.index < $1.index }) {
            candidates.append((newest.index + 1, newest.time + interval))
        }
        guard let target = candidates.min(by: { abs($0.time - t) < abs($1.time - t) }),
              target.index != lastScoredBeat else { return }
        lastScoredBeat = target.index

        let delta = t - target.time
        let perfectWindow = min(0.07, interval * 0.18)
        let greatWindow = min(0.14, interval * 0.32)
        let kind: TapFeedback.Kind
        if abs(delta) <= perfectWindow {
            kind = .perfect
        } else if abs(delta) <= greatWindow {
            kind = .great
        } else {
            kind = delta < 0 ? .early : .late
        }
        feedback = TapFeedback(kind: kind, time: CACurrentMediaTime())

        switch kind {
        case .perfect, .great:
            streak += 1
            award()
            maybeInviteVisitor()
        case .early, .late:
            streak = 0
        }
    }

    private func award() {
        stars += 1
        defaults.set(stars, forKey: "stars")
        if let newHat = Hat.allCases.first(where: { $0.starsNeeded == stars && $0 != .none }) {
            hat = newHat
            defaults.set(newHat.rawValue, forKey: "hat")
            refreshActivity()
            celebrate(newHat.emoji ?? "🎉", "New hat!")
        } else if stars % 1_000 == 0 {
            celebrate("🎆", "\(stars.formatted()) stars!")
        } else if stars % 10 == 0 {
            celebrate("⭐️", "\(stars.formatted()) stars!")
        } else if streak > 0, streak % 8 == 0 {
            celebrate("🔥", "Super hopper!")
        }
    }

    /// Every now and then, clapping on the beat brings someone to the pond: about every 25 claps,
    /// but never on a schedule. They keep quiet, so as not to disturb the beat.
    private func maybeInviteVisitor() {
        clapsSinceVisit += 1
        let now = CACurrentMediaTime()
        if let visit, now - visit.time < Visit.duration { return }
        guard clapsSinceVisit >= 16, Int.random(in: 0..<10) == 0 else { return }
        welcome(Visitor.random(isNight: isNight, after: visit?.visitor))
    }

    func welcome(_ visitor: Visitor) {
        clapsSinceVisit = 0
        visit = Visit(visitor: visitor, time: CACurrentMediaTime())
        collect(.named(visitor.name, on: .visitors))
    }

    private func celebrate(_ emoji: String, _ title: String) {
        let party = Celebration(emoji: emoji, title: title, time: CACurrentMediaTime(), seed: Int.random(in: 0...99_999))
        celebration = party
        successHaptic.notificationOccurred(.success)
        engine.trigger(slot: Slot.bellAccent, gain: 0.7)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            if self?.celebration == party { self?.celebration = nil }
        }
    }

    private func startWatcher() {
        watcher?.invalidate()
        softHaptic.prepare()
        strongHaptic.prepare()
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.watchBeat() }
        }
        RunLoop.main.add(timer, forMode: .common)
        watcher = timer
    }

    /// Haptics land on the beat the child hears, not when it was scheduled.
    private func watchBeat() {
        guard let c = clock(at: CACurrentMediaTime()), c.index != lastHapticBeat else { return }
        lastHapticBeat = c.index
        if c.beatInBar == 0 {
            strongHaptic.impactOccurred(intensity: 0.9)
        } else {
            softHaptic.impactOccurred(intensity: 0.55)
        }
    }
}
