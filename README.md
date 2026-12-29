# Hoppy Beat 🐸

A metronome for young kids (about 6), for iPhone, iPhone Duo and iPad. Hoppy the frog hops from lily pad to lily pad and lands exactly on every beat.

## What's inside

- **Hop on the beat.** Each lily pad is one beat in the bar. The pink-flower pad is beat 1. Hoppy squashes on landing, crouches, and jumps so that every landing is a beat. A big number pops up to help kids count. If there are more than 4 pads on a narrow screen, they wrap into a two-row path.
- **Speeds named after animals.** 🐌 Snail · 🐢 Turtle · 🐰 Bunny · 🐎 Pony · 🐆 Cheetah · 🚀 Rocket. The −/+ buttons change the speed by 1; hold them to keep going (30–200 BPM).
- **Six sounds, all generated in code** (no audio files): woodblock, drum, bell, *Song* (a do-mi-sol-do tune, or a scale climb for longer bars), *Ribbit* (a synthesized frog croak), and *Count*, which says "one, two, three…" in the device's language.
- **Clap-along game.** Tap the pond or 👏 on the beat to earn ⭐️. Hits are judged by timing ("Perfect!", "Great!", "A bit early 🐇", "A bit late 🐢"), with streaks 🔥 and confetti. Perfect after Perfect earns extra: ⭐️⭐️ from the 3rd in a row, ⭐️⭐️⭐️ from the 8th.
- **Hats to unlock.** Stars unlock 🎀 🌼 🧢 🎩 👑 for Hoppy, and champions can earn 🎧 🎓 🦋 🌈 🦄 🐲 and many more, all the way to 1,000,000 stars. Tap the hat chip to switch.
- **A pond to explore.** Poke around while the beat is stopped: more things are hiding than you'd think, and some only come out at night. Keep clapping on the beat and somebody may drop by.
- **Sticker book 📖.** Find things around the pond, clap for visitors and play songs to earn stickers. Common ones take a few goes, some are very rare, and more turn up as you collect stars. Tap a song's sticker to play it again.
- **Echo game 👂.** Hoppy plays a rhythm, shown as dots, and you clap it back on the pond or with 👏. It grows as you go, and gets easier when it's too hard. Only the rhythm counts, not the speed.
- **Tap speed 🥁.** Tap the drum a few times and the metronome matches your speed.
- **Day/night.** Light mode is a sunny pond. Dark mode is a night pond with a sleeping moon and fireflies that pulse on the beat.
- **Saved in iCloud.** Stars, hats and stickers survive deleting the app, and are shared between devices with the same Apple Account: stars add up and stickers combine. Without iCloud, everything stays on the device.
- **Keeps playing with the screen off.** Lock the phone or switch apps and the beat carries on (the `audio` background mode). The screen stays awake while it plays, unless you lock it yourself.
- **Lock Screen and Dynamic Island.** While the beat plays, a Live Activity shows Hoppy (with hat), the speed animal and BPM, the sound, the beats per bar and how long it has been playing, with a Stop button.
- **Made for iPhone Duo.** On the inner screen the pond and the controls each get their own side of the fold, open or half folded. Stand it up like a little laptop: Hoppy hops on the top half and the buttons are on the bottom half.
- Strong haptic on beat 1 and light haptics on the other beats (iPhone). Leave it alone for 30 seconds and Hoppy falls asleep 💤.

## Timing

`MetronomeEngine` renders every sound itself inside one `AVAudioSourceNode`, so beats are sample-accurate. It never uses timers for audio. For each beat it records the host time when the beat will reach the speaker (output latency included). Animation, haptics and clap scoring all read from that one clock, so what the child sees, feels and hears stays in sync.

## Build

```sh
open HoppyBeat.xcodeproj
```

Choose your iPhone and press Run. Requires iOS 18+. The simulator works right away. For a real iPhone, create `Local.xcconfig` next to `Signing.xcconfig` with your team and app id, as shown in that file. Git ignores it, so they stay private. Don't pick the team in Xcode's Signing tab: that writes it into the project file. iCloud needs a paid developer account.

**Don't run `xcodegen generate`.** The project began from `project.yml`, but the signing settings, bundle ids, minimum iOS version and some build settings have since been changed in Xcode only, and regenerating would undo them. When you change the version number, change it in both places.

UI tests (taps, clapping, tap speed, hats, songs, every orientation):

```sh
xcodebuild test -project HoppyBeat.xcodeproj -scheme HoppyBeat -destination 'platform=iOS Simulator,name=iPhone 17e'
```

On an iPhone Duo simulator (iOS 27.1+) the tests also open, half fold and close the phone in every orientation, and check that every control stays reachable and off the fold.

`Tools/make-icon.sh` regenerates the app icon from the same SwiftUI frog the app draws.
