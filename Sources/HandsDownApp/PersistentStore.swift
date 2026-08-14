import Foundation

/// Small JSON-in-`UserDefaults` store. Two keys, both tiny: the preferences and
/// the touch counters. Nothing else about a session is written anywhere.
enum PersistentStore {
    private static var defaults: UserDefaults { .standard }

    enum Key {
        static let preferences = "preferences"
        static let stats = "stats"
    }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func save(_ value: some Encodable, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
