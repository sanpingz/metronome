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

    /// Every visit to the sun brings the next song, and after the last one it starts over.
    func testSecretSongsTakeTurns() {
        let (app, spot) = launchForSongs()
        for title in ["Jingle Bells", "Twinkle, Twinkle", "Mary's Lamb", "Two Tigers", "Hot Cross Buns", "Ode to Joy",
                      "London Bridge", "Row Your Boat", "Old MacDonald", "Happy Birthday", "Jingle Bells"] {
            for _ in 0..<3 { spot(0.74, 0.25).tap() }
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 2), "Expected \(title)")
            attach("title-\(title)")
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
        let (app, spot) = launchForSongs(stars: 4037)
        for _ in 0..<3 { spot(0.4, 0.25).tap() }
        XCTAssertTrue(app.staticTexts["Jingle Bells"].waitForExistence(timeout: 2))
        attach("secret-closed-duo")
    }

    private func launchForSongs(stars: Int = 0) -> (XCUIApplication, (CGFloat, CGFloat) -> XCUICoordinate) {
        let app = XCUIApplication()
        app.launchArguments = ["-beats", "4", "-stars", "\(stars)", "-hat", "0", "-nextSong", "0"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        return (app, pondSpots(app))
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

    /// Hats are earned in order, and Hoppy can wear every one that's unlocked.
    func testChampionHats() {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        // Wearing the crown (hat 5): the next ones up to 4,037 stars, then back to no hat.
        app.launchArguments = ["-beats", "4", "-stars", "4037", "-hat", "5"]
        app.launch()
        let chip = app.buttons["Change hat"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        XCTAssertEqual(chip.value as? String, "👑")
        for hat in ["🎧", "🎓", "🦋", "🌈", "🦄", ""] {
            chip.tap()
            XCTAssertEqual(chip.value as? String ?? "", hat)
            attach("hat-4037-\(hat)")
        }
        // Everything is unlocked at 10,000.
        app.launchArguments = ["-beats", "4", "-stars", "10000", "-hat", "10"]
        app.launch()
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        for hat in ["🐲", "💎", "🏆", ""] {
            chip.tap()
            XCTAssertEqual(chip.value as? String ?? "", hat)
            attach("hat-10000-\(hat)")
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
                               "-nextSong", "0", "-autoplay", "YES"]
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
            XCTAssertTrue(button.isHittable, "\(control) not hittable: \(label)")
            let frame = button.frame
            XCTAssertTrue(window.contains(frame), "\(control) off screen: \(label)")
            if folded {
                let crosses = sideways
                    ? frame.minX < window.midX && frame.maxX > window.midX
                    : frame.minY < window.midY && frame.maxY > window.midY
                XCTAssertFalse(crosses, "\(control) sits on the fold: \(label)")
            }
        }
    }

    private func attach(_ name: String) {
        // Not `app.screenshot()`, which comes out cropped after a rotation.
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
