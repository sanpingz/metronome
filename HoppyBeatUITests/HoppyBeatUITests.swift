import XCTest

final class HoppyBeatUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        // iPhone Duo keeps its pose between tests, and starts up closed.
        if #available(iOS 27.1, *) {
            MainActor.assumeIsolated { XCUIDevice.shared.hinge?.angle = .pi }
        }
    }

    func testPlayClapTapSpeedAndRotate() {
        let app = XCUIApplication()
        app.launchArguments = ["-bpm", "96", "-beats", "4", "-kit", "wood", "-stars", "0", "-hat", "0"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()

        // Tap speed: several quick taps should move the tempo away from 96.
        let tapSpeed = app.buttons["Tap to set the speed"]
        XCTAssertTrue(tapSpeed.waitForExistence(timeout: 10))
        for _ in 0..<4 { tapSpeed.tap() }
        XCTAssertFalse(app.staticTexts["96"].exists, "Tap speed did not change the tempo")
        app.buttons["Bunny speed"].tap()
        XCTAssertTrue(app.staticTexts["96"].waitForExistence(timeout: 2))

        // Start, then clap on the pond: the "tap the pond" hint must go away once a clap lands.
        app.buttons["Play"].tap()
        let hint = app.staticTexts["Tap the pond on the beat! 👏"]
        XCTAssertTrue(hint.waitForExistence(timeout: 3))
        attach("portrait-playing")
        app.otherElements["Pond. Tap on the beat to clap along."]
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        XCTAssertTrue(hint.waitForNonExistence(timeout: 3), "Pond tap was not registered as a clap")
        app.buttons["Clap along"].tap()

        // Landscape: everything still reachable and on screen.
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        attach("landscape-playing")
        for label in ["Stop", "Clap along", "Tap to set the speed", "Rocket speed", "More hops"] {
            XCTAssertTrue(app.buttons[label].isHittable, "\(label) not hittable in landscape")
        }
        let window = app.windows.firstMatch.frame
        let pond = app.otherElements["Pond. Tap on the beat to clap along."].frame
        if UIDevice.current.userInterfaceIdiom == .phone, window.width / window.height > 2 {
            XCTAssertGreaterThan(pond.minX, 40, "Pond runs under the notch in landscape")
        }
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 2))

        XCUIDevice.shared.orientation = .portrait
    }

    /// Three taps on the sun, then the pond plays a song one tap at a time.
    func testSecretSong() {
        let (app, spot) = launchForSongs()
        for _ in 0..<3 { spot(0.74, 0.25).tap() }
        XCTAssertTrue(app.staticTexts["Jingle Bells"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Tap the pond to play! 🎹"].exists)
        attach("secret-start")

        for i in 0..<51 {
            XCTAssertFalse(app.staticTexts["Bravo!"].exists, "Song ended early, at note \(i)")
            spot(0.5, 0.6).tap()
            if i == 6 {
                XCTAssertTrue(app.staticTexts["Jingle Bells"].exists, "The name should stay up while playing")
                attach("secret-song")
            }
        }
        XCTAssertTrue(app.staticTexts["Bravo!"].waitForExistence(timeout: 2))
        attach("secret-bravo")
        XCTAssertFalse(app.staticTexts["Jingle Bells"].exists)
    }

    /// Hoppy dozes off after 30 seconds, but the song picks up where it was.
    func testSecretSongSurvivesANap() {
        let (app, spot) = launchForSongs()
        for _ in 0..<3 { spot(0.74, 0.25).tap() }
        let progress = app.descendants(matching: .any)["Song progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 2))
        XCTAssertEqual(progress.value as? String, "0 of 51")
        for _ in 0..<20 { spot(0.5, 0.6).tap() }
        XCTAssertEqual(progress.value as? String, "20 of 51")
        sleep(32)
        attach("secret-nap")
        spot(0.5, 0.6).tap()
        XCTAssertEqual(progress.value as? String, "21 of 51", "The nap lost the song")
        attach("secret-after-nap")
    }

    /// Every visit to the sun brings the next song in the queue, and then a new round begins.
    func testSecretSongsTakeTurns() {
        let titles = ["Pop Goes the Weasel", "Au Clair de la Lune", "Happy Birthday"]
        let (app, spot) = launchForSongs(titles)
        let progress = app.descendants(matching: .any)["Song progress"]
        for title in titles + [nil] {
            for _ in 0..<3 { spot(0.74, 0.25).tap() }
            XCTAssertTrue(progress.waitForExistence(timeout: 2), "No song after \(titles)")
            if let title {
                XCTAssertTrue(app.staticTexts[title].exists, "Expected \(title)")
            } else {
                XCTAssertFalse(app.staticTexts["Happy Birthday"].exists, "The same song twice in a row")
            }
            attach("title-\(title ?? "surprise")")
            // Playing the metronome puts the song away.
            app.buttons["Play"].tap()
            app.buttons["Stop"].tap()
        }
    }

    /// On the closed iPhone Duo the sun sits between the badges, and still starts a song.
    @MainActor
    func testSecretSongOnClosedDuo() throws {
        guard #available(iOS 27.1, *), let hinge = XCUIDevice.shared.hinge else {
            throw XCTSkip("Needs iPhone Duo")
        }
        hinge.angle = 0
        defer { hinge.angle = .pi }
        let (app, _) = launchForSongs(stars: 4037)
        let pond = app.otherElements["Pond. Tap on the beat to clap along."]
        func isClosed() -> Bool {
            waitUntil(10) { pond.exists && pond.frame.width > pond.frame.height * 1.5 }
        }
        if !isClosed() {
            // A simulator that has just started can miss it the first time.
            hinge.angle = 0
            XCTAssertTrue(isClosed(), "The phone did not close: the pond is \(pond.frame)")
        }
        sleep(1)
        let spot = pondSpots(app)
        for extra in ["Sticker book", "Echo game"] { XCTAssertTrue(app.buttons[extra].isHittable, extra) }
        app.buttons["Echo game"].tap()
        XCTAssertTrue(app.buttons["Stop echo game"].waitForExistence(timeout: 2))
        attach("echo-closed-duo")
        app.buttons["Stop echo game"].tap()
        for _ in 0..<3 { spot(0.4, 0.25).tap() }
        XCTAssertTrue(app.staticTexts["Jingle Bells"].waitForExistence(timeout: 2))
        attach("secret-closed-duo")
    }

    private func launchForSongs(_ titles: [String] = ["Jingle Bells"], stars: Int = 0) -> (XCUIApplication, (CGFloat, CGFloat) -> XCUICoordinate) {
        let app = XCUIApplication()
        app.launchArguments = ["-beats", "4", "-stars", "\(stars)", "-hat", "0", "-songQueue", Self.queue(titles)]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        return (app, pondSpots(app))
    }

    /// Songs normally come in a random order. This is how a launch argument spells an array.
    private static func queue(_ titles: [String]) -> String {
        "(" + titles.map { "\"\($0)\"" }.joined(separator: ",") + ")"
    }

    /// The returned function finds a spot on the pond, from (0, 0) to (1, 1). It's anchored to the
    /// window: looking the pond up for every tap is too slow, and taps anchored to the app land in
    /// the wrong place on iPhone Duo's inner screen.
    private func pondSpots(_ app: XCUIApplication) -> (CGFloat, CGFloat) -> XCUICoordinate {
        let pond = app.otherElements["Pond. Tap on the beat to clap along."]
        XCTAssertTrue(pond.waitForExistence(timeout: 10))
        let frame = pond.frame
        let window = app.windows.firstMatch
        return { x, y in
            window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.minX + frame.width * x, dy: frame.minY + frame.height * y))
        }
    }

    /// Poking around the stopped pond by day. While the beat plays, a tap is only ever a clap.
    func testDaySecrets() {
        let (app, spot) = launchPond(.light)
        for (secret, x, y) in [("Fish", 0.6, 0.62), ("Bug", 0.096, 0.745), ("From the reeds", 0.06, 0.4)] {
            spot(x, y).tap()
            XCTAssertTrue(thing(secret, in: app).exists, "No \(secret)")
            attach("secret-\(secret)")
        }

        // Wait for a cloud to drift clear of the badges, the sun and the edges.
        let pond = app.otherElements["Pond. Tap on the beat to clap along."].frame
        let clouds = app.descendants(matching: .any).matching(identifier: "Cloud")
        var rained = false
        let deadline = Date(timeIntervalSinceNow: 90)
        while !rained, Date() < deadline {
            for cloud in clouds.allElementsBoundByIndex {
                let x = (cloud.frame.midX - pond.minX) / pond.width
                let y = (cloud.frame.midY - pond.minY) / pond.height
                guard (0.35...0.5).contains(x), y > 0.16 else { continue }
                spot(x, y).tap()
                rained = true
                break
            }
        }
        XCTAssertTrue(rained, "No cloud came by")
        XCTAssertTrue(thing("Rainbow", in: app).waitForExistence(timeout: 5), "No rainbow after the rain")
        attach("secret-rainbow")

        app.buttons["Play"].tap()
        spot(0.6, 0.62).tap()
        XCTAssertFalse(thing("Fish", in: app).exists, "Secrets should wait until the beat stops")
        XCTAssertFalse(app.staticTexts["Tap the pond on the beat! 👏"].exists, "The tap was not a clap")
    }

    func testNightSecrets() {
        let (app, spot) = launchPond(.dark)
        defer { XCUIDevice.shared.appearance = .light }
        // Set again with the app open: a simulator that has just started can miss the first time.
        XCUIDevice.shared.appearance = .dark
        XCTAssertTrue(thing("Fireflies", in: app).waitForExistence(timeout: 10), "Night did not fall")
        spot(0.4, 0.35).tap()
        XCTAssertTrue(thing("Dancing fireflies", in: app).exists)
        attach("secret-fireflies")
        spot(0.74, 0.25).tap()
        XCTAssertTrue(thing("From the moon", in: app).exists)
        attach("secret-shooting-star")
    }

    func testVisitors() {
        for name in ["Duck", "Dragon", "Golden frog"] {
            let (app, _) = launchPond(.light, ["-autoplay", "YES", "-visitor", name])
            app.buttons["Clap along"].tap()
            let visitor = thing(name, in: app)
            XCTAssertTrue(visitor.waitForExistence(timeout: 5), "\(name) did not come")
            sleep(2)
            attach("visitor-\(name)")
            XCTAssertTrue(visitor.waitForNonExistence(timeout: 12), "\(name) did not leave")
        }
    }

    /// The last of the finds it takes earns the sticker, and the book shows the way there.
    func testStickerBook() {
        // One dragonfly, mosquito or fairy short.
        let finds = "{\"pond.Dragonfly\"=4;\"pond.Mosquito\"=2;\"pond.Crab\"=2;}"
        let (app, spot) = launchPond(.light, ["-stickers", "()", "-freshStickers", "()", "-finds", finds])
        let book = app.buttons["Sticker book"]
        book.tap()
        let mysteries = app.descendants(matching: .any).matching(identifier: "Mystery sticker")
        XCTAssertTrue(mysteries.firstMatch.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["0 found"].exists)
        XCTAssertEqual(mysteries.count, 9)
        // The two closest, and the next thing to collect stars for.
        let hints = Set((0..<3).map { mysteries.element(boundBy: $0).value as? String })
        XCTAssertEqual(hints, ["80% ?", "67% ?", "0% 250⭐️"])
        attach("sticker-progress")
        app.buttons["Close"].tap()

        XCTAssertTrue(book.waitForExistence(timeout: 3))
        sleep(1)
        spot(0.06, 0.4).tap()
        let news = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'New sticker'")).firstMatch
        XCTAssertTrue(news.waitForExistence(timeout: 2), "No sticker")
        attach("sticker-new")
        book.tap()
        XCTAssertTrue(app.staticTexts["1 found"].waitForExistence(timeout: 3))
        app.buttons["Close"].tap()
        XCTAssertTrue(book.waitForExistence(timeout: 3))
        app.buttons["Play"].tap()
        XCTAssertTrue(book.waitForNonExistence(timeout: 3), "The book is in the way of clapping")

        // The sticker is still there next time, but not if it was earned under the old, easy rules.
        for (rules, found) in [([], "1 found"), (["-stickerRules", "1"], "0 found")] {
            let (app, _) = launchPond(.light, rules)
            app.buttons["Sticker book"].tap()
            XCTAssertTrue(app.staticTexts[found].waitForExistence(timeout: 3), "Expected \(found) with \(rules)")
        }
    }

    /// The 400th star brings a new song, which the sun plays next. The echo game is the way to earn
    /// it here, and three even claps don't always come out even on a busy Mac.
    func testStarsBringNewSongs() {
        for attempt in 1...4 {
            let (app, spot) = launchPond(.light, ["-stars", "398", "-songQueue", Self.queue(["Jingle Bells"])])
            app.buttons["Sticker book"].tap()
            XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 3))
            attach("stars-goals")
            app.buttons["Close"].tap()
            sleep(1)
            app.buttons["Echo game"].tap()
            XCTAssertTrue(thing("Your turn! 👏", in: app).waitForExistence(timeout: 8))
            for _ in 0..<3 { spot(0.5, 0.6).tap() }
            guard waitUntil(2, { app.descendants(matching: .any)["401 stars"].firstMatch.exists }) else {
                XCTAssertLessThan(attempt, 4, "Never clapped evenly enough")
                continue
            }
            XCTAssertTrue(thing("Something new! 👀", in: app).exists || thing("A new song! ☀️", in: app).exists)
            attach("stars-new")
            app.buttons["Stop echo game"].tap()
            sleep(1)
            for _ in 0..<3 { spot(0.74, 0.25).tap() }
            XCTAssertTrue(app.staticTexts["Pop Goes the Weasel"].waitForExistence(timeout: 2))
            return
        }
    }

    /// A song has to be played to the end twice.
    func testSongEarnsSticker() {
        for (finds, news) in [("{}", "Once more! 🎵 Two Tigers"), ("{\"songs.Two Tigers\"=1;}", "New sticker! Two Tigers")] {
            let (app, spot) = launchPond(.light, ["-stickers", "()", "-freshStickers", "()", "-finds", finds,
                                                  "-songQueue", Self.queue(["Two Tigers"])])
            for _ in 0..<3 { spot(0.74, 0.25).tap() }
            XCTAssertTrue(app.staticTexts["Two Tigers"].waitForExistence(timeout: 2))
            for _ in 0..<32 { spot(0.5, 0.6).tap() }
            XCTAssertTrue(thing(news, in: app).waitForExistence(timeout: 2), "Expected \(news)")
            attach("sticker-song-\(news.prefix(4))")
        }
    }

    func testSongStickerPlaysAgain() {
        let found = ["pond.Blue fish", "pond.Stripy fish", "pond.Bee", "pond.Rainbow", "pond.Dragonfly", "pond.Old boot",
                     "visitors.Duck", "visitors.Turtle", "visitors.Golden frog",
                     "songs.Hot Cross Buns", "songs.Au Clair de la Lune", "songs.Pop Goes the Weasel"]
        let (app, _) = launchPond(.light, ["-stickers", Self.queue(found), "-freshStickers", Self.queue(["visitors.Duck"])])
        app.buttons["Sticker book"].tap()
        let song = app.buttons["Hot Cross Buns"]
        XCTAssertTrue(song.waitForExistence(timeout: 3))
        attach("sticker-book")
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2)
        XCTAssertTrue(app.buttons["Close"].isHittable, "Can't close the book sideways")
        attach("sticker-sideways")
        XCUIDevice.shared.orientation = .portrait
        sleep(1)
        if !song.isHittable { app.swipeUp() }
        song.tap()
        let progress = thing("Song progress", in: app)
        XCTAssertTrue(progress.waitForExistence(timeout: 3), "The song did not start")
        XCTAssertEqual(progress.value as? String, "0 of 34")
        XCTAssertTrue(app.staticTexts["Hot Cross Buns"].exists)
        XCTAssertFalse(app.buttons["Sticker book"].exists)
        attach("sticker-song")
    }

    /// Hoppy plays, the player claps back, and Hoppy plays again. How well it was clapped depends
    /// on how evenly the simulator taps, so either verdict will do.
    func testEchoGame() {
        let (app, spot) = launchPond(.light)
        // Tap before Hoppy has finished, which takes him 2.5 seconds. A busy Mac may need another go.
        for _ in 0..<5 {
            app.buttons["Echo game"].tap()
            let start = Date()
            spot(0.6, 0.62).tap()
            if Date().timeIntervalSince(start) < 1.5 { break }
            app.buttons["Stop echo game"].tap()
            XCTAssertTrue(app.buttons["Echo game"].waitForExistence(timeout: 3))
        }
        XCTAssertFalse(thing("Fish", in: app).exists, "Secrets should wait until the game is over")
        XCTAssertFalse(app.buttons["Sticker book"].exists)
        let listen = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Listen'")).firstMatch
        attach("echo-listen")

        let turn = thing("Your turn! 👏", in: app)
        XCTAssertTrue(turn.waitForExistence(timeout: 8))
        XCTAssertEqual(turn.value as? String, "Level 1, 0 of 3", "A tap while listening should not count")
        spot(0.6, 0.62).tap()
        app.buttons["Clap along"].tap()
        XCTAssertEqual(turn.value as? String, "Level 1, 2 of 3")
        attach("echo-turn")
        spot(0.6, 0.62).tap()
        let verdict = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'You got it' OR label BEGINSWITH 'Almost'")).firstMatch
        XCTAssertTrue(verdict.waitForExistence(timeout: 2))
        attach("echo-verdict")
        XCTAssertTrue(listen.waitForExistence(timeout: 5), "The next round did not start")

        app.buttons["Stop echo game"].tap()
        XCTAssertTrue(app.buttons["Echo game"].waitForExistence(timeout: 3))
        // The metronome puts the game away, too.
        app.buttons["Echo game"].tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Stop echo game"].waitForNonExistence(timeout: 3))
    }

    /// Stars from other devices are added, and their stickers show up in the book.
    func testICloudBringsBackProgress() {
        let elsewhere = "{\"earnings.IPAD\"={stars={IPAD=4000;OLD=1000;};stickers=(\"visitors.Duck\");finds={\"pond.Dragonfly\"=4;};};"
            + "\"earnings.OLD\"={stars={OLD=1000;};stickers=(\"visitors.Turtle\");finds={};};}"
        let (app, _) = launchPond(.light, ["-otherStars", "{}", "-stickers", "(\"visitors.Swan\")", "-freshStickers", "()",
                                           "-finds", "{}", "-cloud", elsewhere])
        XCTAssertTrue(thing("5,030 stars", in: app).waitForExistence(timeout: 5), "Wrong number of stars")
        app.buttons["Sticker book"].tap()
        XCTAssertTrue(app.staticTexts["3 found"].waitForExistence(timeout: 3))
        attach("icloud-book")
        let begun = app.descendants(matching: .any).matching(identifier: "Mystery sticker").element(boundBy: 0)
        XCTAssertEqual(begun.value as? String, "80% ?")
        // The hats that come with the stars.
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Change hat"].waitForExistence(timeout: 3))
    }

    /// Mom and Dad are the best secret: nothing in the book hints at them until they come.
    func testFamilyIsASecret() {
        let others = ["Duck", "Turtle", "Swan", "Beaver", "Sailboat", "Otter", "Penguin", "Flamingo", "Crocodile", "Hippo",
                      "Speedboat", "Whale", "Butterfly", "Bird", "Balloon", "Kite", "Parrot", "Eagle", "Helicopter", "Owl",
                      "Bat", "Flying saucer", "Friendly ghost", "Unicorn", "Dragon", "Genie", "Golden frog"]
        let stickers = Self.queue(others.map { "visitors.\($0)" })
        let (app, _) = launchPond(.light, ["-stickers", stickers, "-finds", "{}", "-freshStickers", "()",
                                           "-autoplay", "YES", "-visitor", "Mom"])
        app.buttons["Clap along"].tap()
        XCTAssertTrue(app.staticTexts["Mom is here!"].waitForExistence(timeout: 3))
        attach("family-banner")
        XCTAssertTrue(thing("Mom", in: app).exists)
        sleep(3)
        attach("family-mom")
        app.buttons["Stop"].tap()
        app.buttons["Sticker book"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 3))
        // The book only makes what's on the screen, or close to it.
        let mom = app.buttons["Mom"]
        for _ in 0..<6 where !(mom.exists && mom.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(mom.isHittable, "Mom is not in the book")
        attach("family-book")
        // Every other visitor has been found, so nothing may follow Mom on her page, not even a mystery.
        XCTAssertFalse(thing("Dad", in: app).exists)
        let songs = app.staticTexts["🎵 Songs"]
        XCTAssertTrue(songs.exists)
        let page = mom.frame.minY..<songs.frame.minY
        let mysteries = app.descendants(matching: .any).matching(identifier: "Mystery sticker").allElementsBoundByIndex
        XCTAssertFalse(mysteries.contains { page.contains($0.frame.midY) }, "The book hints at Dad")
    }

    /// Perfect after Perfect earns extra stars, until a clap that isn't.
    func testPerfectsEarnExtraStars() {
        // 1+1, then 5 × 2, then 13 × 3 stars: 51. Great: 1. Again 1+1+2. Late: none. And 1+1.
        let claps = String(repeating: "P", count: 20) + "GPPPLPP"
        let (app, _) = launchPond(.light, ["-bpm", "96", "-autoplay", "YES", "-autoclap", claps])
        let bubble = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Perfect ×'")).firstMatch
        XCTAssertTrue(bubble.waitForExistence(timeout: 8), "No bonus")
        attach("perfect-bonus")
        XCTAssertTrue(thing("88 stars", in: app).waitForExistence(timeout: 20), "Wrong number of stars")
        sleep(2)
        XCTAssertTrue(thing("88 stars", in: app).exists)
    }

    private func thing(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[label].firstMatch
    }

    private func launchPond(_ appearance: XCUIDevice.Appearance,
                            _ extra: [String] = []) -> (XCUIApplication, (CGFloat, CGFloat) -> XCUICoordinate) {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        XCUIDevice.shared.appearance = appearance
        app.launchArguments = ["-beats", "4", "-stars", "30", "-hat", "0"] + extra
        app.launch()
        return (app, pondSpots(app))
    }

    /// Hats are earned in order, and Hoppy can wear every one that's unlocked.
    func testChampionHats() {
        checkHats(stars: 4_037, wearing: 5, then: ["🎧", "🎓", "🦋", "🌈", "🦄", ""])
        checkHats(stars: 10_000, wearing: 10, then: ["🐲", "🦖", "🦁", ""])
        checkHats(stars: 100_000, wearing: 13, then: ["🦚", "🐙", "🐳", "⛄️", "🌋", "🎪", "🎡", ""])
    }

    func testMillionStarHats() {
        checkHats(stars: 999_999, wearing: 27, then: ["💎", ""])
        checkHats(stars: 1_000_000, wearing: 20,
                  then: ["🏰", "🤖", "🛸", "👽", "🌍", "🪐", "💫", "💎", "🏆", ""])
    }

    /// Taps through the hats, starting from the one at position `hat`.
    private func checkHats(stars: Int, wearing hat: Int, then hats: [String]) {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-beats", "4", "-stars", "\(stars)", "-hat", "\(hat)"]
        app.launch()
        let chip = app.buttons["Change hat"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        let badge = app.descendants(matching: .any)["\(stars.formatted()) stars"].firstMatch
        XCTAssertTrue(badge.exists)
        XCTAssertLessThan(badge.frame.maxX, chip.frame.minX, "The badges overlap at \(stars) stars")
        for hat in hats {
            chip.tap()
            XCTAssertEqual(chip.value as? String ?? "", hat)
            attach("hat-\(stars)-\(hat)")
        }
    }

    /// iPhone Duo: every control stays reachable, and off the crease, in every pose.
    @MainActor
    func testDuoPoses() throws {
        let device = XCUIDevice.shared
        guard #available(iOS 27.1, *), let hinge = device.hinge else {
            throw XCTSkip("Needs iPhone Duo")
        }
        let app = XCUIApplication()
        app.launchArguments = ["-bpm", "96", "-beats", "4", "-kit", "wood", "-stars", "30", "-hat", "0", "-autoplay", "YES"]
        app.launch()
        defer {
            hinge.angle = .pi
            device.orientation = .portrait
        }

        for (pose, angle) in [("open", CGFloat.pi), ("folded", .pi * 0.6), ("closed", 0)] {
            hinge.angle = angle
            for (name, orientation) in Self.orientations {
                device.orientation = orientation
                sleep(2)
                checkControls(app, "duo-\(pose)-\(name)", folded: pose == "folded")
            }
        }
    }

    /// Everything stays reachable whichever way the device is turned, and so does the fun part.
    func testEveryOrientation() {
        let app = XCUIApplication()
        app.launchArguments = ["-bpm", "96", "-beats", "4", "-kit", "wood", "-stars", "4037", "-hat", "5",
                               "-songQueue", Self.queue(["Jingle Bells", "Twinkle, Twinkle"]), "-autoplay", "YES"]
        app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }

        var orientations = Self.orientations
        if UIDevice.current.userInterfaceIdiom == .pad { orientations.append(("upside-down", .portraitUpsideDown)) }
        for (name, orientation) in orientations {
            XCUIDevice.shared.orientation = orientation
            sleep(2)
            checkControls(app, "turn-\(name)")
        }

        // Hats and secret songs, held sideways each way.
        app.buttons["Stop"].tap()
        for (name, orientation, hat, song) in [("left", UIDeviceOrientation.landscapeLeft, "🎧", "Jingle Bells"),
                                               ("right", .landscapeRight, "🎓", "Twinkle, Twinkle")] {
            XCUIDevice.shared.orientation = orientation
            sleep(2)
            let chip = app.buttons["Change hat"]
            chip.tap()
            XCTAssertEqual(chip.value as? String, hat)
            for extra in ["Sticker book", "Echo game"] {
                XCTAssertTrue(app.buttons[extra].isHittable, "No \(extra) sideways (\(name))")
            }
            let sun = pondSpots(app)(0.74, 0.25)
            for _ in 0..<3 { sun.tap() }
            XCTAssertTrue(app.staticTexts[song].waitForExistence(timeout: 2), "No \(song) sideways (\(name))")
            attach("song-\(name)")
            app.buttons["Play"].tap()
            app.buttons["Stop"].tap()
        }
    }

    private static let orientations: [(String, UIDeviceOrientation)] = [
        ("portrait", .portrait), ("landscape-left", .landscapeLeft), ("landscape-right", .landscapeRight),
    ]

    private func checkControls(_ app: XCUIApplication, _ label: String, folded: Bool = false) {
        attach(label)
        let window = app.windows.firstMatch.frame
        let sideways = window.width > window.height
        for control in ["Stop", "Clap along", "Tap to set the speed", "Snail speed", "Rocket speed",
                        "Slower", "Faster", "Fewer hops", "More hops", "Tock sound", "Count sound", "Change hat"] {
            let button = app.buttons[control]
            // Folding and turning take a moment, and longer on a busy Mac.
            XCTAssertTrue(waitUntil(8) { button.isHittable }, "\(control) not hittable: \(label)")
            let frame = button.frame
            XCTAssertTrue(window.contains(frame), "\(control) off screen: \(label)")
            if folded {
                let crosses = sideways
                    ? frame.minX < window.midX && frame.maxX > window.midX
                    : frame.minY < window.midY && frame.maxY > window.midY
                XCTAssertFalse(crosses, "\(control) sits on the fold: \(label)")
            }
        }
        checkPlayRow(app, label)
    }

    /// Big enough for small fingers in a hurry, and far enough from Stop not to hit it by mistake.
    private func checkPlayRow(_ app: XCUIApplication, _ label: String) {
        let (drum, stop, clap) = (app.buttons["Tap to set the speed"].frame, app.buttons["Stop"].frame, app.buttons["Clap along"].frame)
        let (left, right) = (stop.midX - drum.midX, clap.midX - stop.midX)
        // The frame includes 8 points on every side for near misses.
        let size = clap.width - 16
        // Stop pulses on the beat, so go by its size at rest: 1.25 times the others.
        let gap = right - size / 2 - size * 1.25 / 2
        XCTAssertGreaterThanOrEqual(size, 56, "Too small: \(label)")
        XCTAssertEqual(left, right, accuracy: 3, "Lopsided: \(label)")
        XCTAssertGreaterThanOrEqual(gap, 24, "Too close: \(label)")
        XCTAssertLessThanOrEqual(gap, size, "Too far: \(label)")
    }

    private func waitUntil(_ timeout: TimeInterval, _ isTrue: () -> Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: timeout)
        while !isTrue() {
            guard Date() < deadline else { return false }
            usleep(250_000)
        }
        return true
    }

    private func attach(_ name: String) {
        // Not `app.screenshot()`, which comes out cropped after a rotation.
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
