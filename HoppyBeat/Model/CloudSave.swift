import Foundation

/// Everything a child has earned. Devices can merge theirs in any order, any number of times,
/// and nothing is ever lost or counted twice.
struct Earnings: Equatable {
    /// By the installation that earned them. Each one only ever adds to its own, and they add up.
    var stars: [String: Int] = [:]
    var stickers: Set<String> = []
    var finds: [String: Int] = [:]

    var totalStars: Int { stars.values.reduce(0, +) }

    mutating func merge(_ other: Earnings) {
        stars.merge(other.stars, uniquingKeysWith: max)
        stickers.formUnion(other.stickers)
        finds.merge(other.finds, uniquingKeysWith: max)
        for sticker in stickers { finds[sticker] = nil }
    }
}

extension Earnings {
    init?(saved: Any?) {
        guard let saved = saved as? [String: Any] else { return nil }
        stars = Self.counts(saved["stars"])
        stickers = Set(saved["stickers"] as? [String] ?? [])
        finds = Self.counts(saved["finds"])
    }

    var saved: [String: Any] {
        ["stars": stars, "stickers": stickers.sorted(), "finds": finds]
    }

    /// Launch arguments spell numbers as strings.
    static func counts(_ saved: Any?) -> [String: Int] {
        (saved as? [String: Any] ?? [:]).compactMapValues { Int("\($0)") }
    }
}

/// Keeps the earnings in the family's own iCloud, so that they survive deleting the app and are
/// shared between devices. Without iCloud, everything just stays on the device.
@MainActor
final class CloudSave {
    private static let prefix = "earnings."

    /// Called when another device has saved something, or the first download after installing is done.
    var onChange: (() -> Void)?

    private let store = NSUbiquitousKeyValueStore.default
    /// Every installation writes only under its own key, so none can overwrite another's.
    private let key: String

    init(installation: String) {
        key = Self.prefix + installation
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange?() }
        }
        store.synchronize()
    }

    func load() -> [Earnings] {
        var entries = store.dictionaryRepresentation
        #if DEBUG
        // Something from another device, for UI tests.
        if let fake = UserDefaults.standard.dictionary(forKey: "cloud") { entries = fake }
        #endif
        return entries.filter { $0.key.hasPrefix(Self.prefix) }.compactMap { Earnings(saved: $0.value) }
    }

    /// iCloud slows down apps that save all the time, so this is not for every single star.
    func save(_ earnings: Earnings) {
        // Ask the store: it drops what is saved before the first download is done.
        guard earnings != Earnings(saved: store.dictionary(forKey: key)) else { return }
        #if DEBUG
        guard UserDefaults.standard.object(forKey: "cloud") == nil else { return }
        #endif
        store.set(earnings.saved, forKey: key)
        store.synchronize()
    }

    func refresh() {
        store.synchronize()
    }
}
