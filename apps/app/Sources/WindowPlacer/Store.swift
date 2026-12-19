import Foundation
import PlacerCore

/// UserDefaults boundary. Launch arguments such as `-cycles NO` override any key.
enum Store {
  private static let defaults = UserDefaults.standard

  private enum Key {
    static let cycles = "cycles"
    static let dragSnap = "dragSnap"
    static let gap = "gap"
    static let keySet = "arrows"
    static let readyFile = "readyFile"
    static func hotkey(_ action: Action) -> String { "hotkey.\(action.rawValue)" }
  }

  /// A repeated half shortcut steps half, third, two thirds. On unless the person turned it off.
  static var cycles: Bool {
    get { defaults.object(forKey: Key.cycles) == nil || defaults.bool(forKey: Key.cycles) }
    set { defaults.set(newValue, forKey: Key.cycles) }
  }

  /// Snapping a window dragged to a screen edge. Off unless the person turned it on.
  static var dragSnap: Bool {
    get { defaults.bool(forKey: Key.dragSnap) }
    set { defaults.set(newValue, forKey: Key.dragSnap) }
  }

  /// Points between placed windows and from the screen's edges. 0 unless the person set one.
  static var gap: Double {
    get { min(max(defaults.double(forKey: Key.gap).rounded(), 0), Planner.maxGap) }
    set { defaults.set(newValue, forKey: Key.gap) }
  }

  /// The modifiers every starting shortcut is built on, such as `-arrows commandOption`. The key keeps its
  /// first name so a saved choice carries over.
  static var keySet: KeySet {
    get { defaults.string(forKey: Key.keySet).flatMap(KeySet.init(rawValue:)) ?? .controlOption }
    set { defaults.set(newValue.rawValue, forKey: Key.keySet) }
  }

  /// A missing key means the default shortcut for the key set; empty data means the person cleared it.
  static func hotkeys() -> [Action: Hotkey] {
    var keys: [Action: Hotkey] = [:]
    let starting = Hotkey.defaults(for: keySet)
    for action in Action.allCases {
      guard let data = defaults.data(forKey: Key.hotkey(action)) else {
        keys[action] = starting[action]
        continue
      }
      keys[action] = try? JSONDecoder().decode(Hotkey.self, from: data)
    }
    return keys
  }

  static func setHotkey(_ key: Hotkey?, for action: Action) {
    let data = key.flatMap { try? JSONEncoder().encode($0) } ?? Data()
    defaults.set(data, forKey: Key.hotkey(action))
  }

  /// With `-readyFile <path>`, creates that file once the app is up. The bench times launch to this file.
  static func signalReady() {
    guard let path = defaults.string(forKey: Key.readyFile) else { return }
    FileManager.default.createFile(atPath: path, contents: nil)
  }
}
