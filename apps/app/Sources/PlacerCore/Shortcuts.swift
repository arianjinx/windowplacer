import Foundation

/// Carbon modifier bits, as RegisterEventHotKey and CopySymbolicHotKeys use them.
public enum Modifier {
  public static let command: UInt32 = 0x100
  public static let shift: UInt32 = 0x200
  public static let option: UInt32 = 0x800
  public static let control: UInt32 = 0x1000
  public static let all = command | shift | option | control

  /// The modifier symbols of a shortcut label, in the order macOS writes them.
  public static func symbols(_ modifiers: UInt32) -> String {
    var text = ""
    if modifiers & control != 0 { text += "⌃" }
    if modifiers & option != 0 { text += "⌥" }
    if modifiers & shift != 0 { text += "⇧" }
    if modifiers & command != 0 { text += "⌘" }
    return text
  }
}

/// A global shortcut: a virtual key code and Carbon modifier flags, with the label shown when it was recorded.
public struct Hotkey: Codable, Hashable, Sendable {
  public let keyCode: UInt32
  public let modifiers: UInt32
  public let label: String

  public init(keyCode: UInt32, modifiers: UInt32, label: String) {
    self.keyCode = keyCode
    self.modifiers = modifiers
    self.label = label
  }

  public init(keyCode: UInt32, modifiers: UInt32, key: String) {
    self.init(keyCode: keyCode, modifiers: modifiers, label: Modifier.symbols(modifiers) + key)
  }
}

/// A key and its modifiers, without the label, so two shortcuts compare by what they press.
public struct KeyCombo: Hashable, Sendable {
  public let keyCode: UInt32
  public let modifiers: UInt32

  public init(keyCode: UInt32, modifiers: UInt32) {
    self.keyCode = keyCode
    self.modifiers = modifiers & Modifier.all
  }
}

extension Hotkey {
  public var combo: KeyCombo { KeyCombo(keyCode: keyCode, modifiers: modifiers) }

  /// The shortcuts a fresh install starts with: ⌃⌥ with arrows for halves, U I J K for quarters,
  /// D F G for thirds, E and T for two thirds, Return for maximize, C for center, Delete for restore, and
  /// ⌃⌥⌘ with → and ← for the next and previous display. The other actions start without a shortcut.
  public static let defaults: [Action: Hotkey] = defaults(for: .controlOption)

  /// The starting shortcuts for a key set. ⌘⌥ keeps the ⌃⌥ keys where ⌘⌥ is free, and moves the ones
  /// macOS, Finder or browsers already hold under ⌘⌥: the thirds to 1 2 3 (⌘⌥D shows the Dock, ⌘⌥F is
  /// Find and Replace), the quarters to 5 6 7 8 (⌘⌥U I J open a browser's page source and developer tools),
  /// right two thirds to R (⌘⌥T toggles Finder's toolbar), center to G (⌘⌥C copies a path in Finder) and
  /// restore to Z (⌘⌥Delete deletes a file in Finder at once). The numbers add ⇧, because ⌘⌥ with a number sets
  /// a heading in Notion and other editors, and ⇧⌘ with one takes a screenshot. macOS holds ⌥⇧⌘4, so 4 is unused.
  public static func defaults(for set: KeySet) -> [Action: Hotkey] {
    let base = set.modifiers
    let shifted = base | Modifier.shift
    let keys: [(Action, UInt32, UInt32, String)] =
      switch set {
      case .controlOption:
        [
          (.topLeft, 32, base, "U"), (.topRight, 34, base, "I"),
          (.bottomLeft, 38, base, "J"), (.bottomRight, 40, base, "K"),
          (.leftThird, 2, base, "D"), (.centerThird, 3, base, "F"), (.rightThird, 5, base, "G"),
          (.leftTwoThirds, 14, base, "E"), (.rightTwoThirds, 17, base, "T"),
          (.center, 8, base, "C"), (.restore, 51, base, "⌫"),
        ]
      case .commandOption:
        [
          (.topLeft, 23, shifted, "5"), (.topRight, 22, shifted, "6"),
          (.bottomLeft, 26, shifted, "7"), (.bottomRight, 28, shifted, "8"),
          (.leftThird, 18, shifted, "1"), (.centerThird, 19, shifted, "2"), (.rightThird, 20, shifted, "3"),
          (.leftTwoThirds, 14, base, "E"), (.rightTwoThirds, 15, base, "R"),
          (.center, 5, base, "G"), (.restore, 6, base, "Z"),
        ]
      }
    let shared: [(Action, UInt32, UInt32, String)] = [
      (.leftHalf, 123, base, "←"), (.rightHalf, 124, base, "→"), (.topHalf, 126, base, "↑"), (.bottomHalf, 125, base, "↓"),
      (.maximize, 36, base, "↩"),
      (.nextDisplay, 124, base | Modifier.control | Modifier.command, "→"),
      (.previousDisplay, 123, base | Modifier.control | Modifier.command, "←"),
    ]
    return Dictionary(uniqueKeysWithValues: (keys + shared).map { ($0.0, Hotkey(keyCode: $0.1, modifiers: $0.2, key: $0.3)) })
  }
}

/// The two modifiers every starting shortcut is built on. ⌘⌥ arrows switch tabs in most browsers and editors,
/// so ⌘⌥ is a choice a person makes, never the default.
public enum KeySet: String, CaseIterable, Sendable {
  case controlOption, commandOption

  public var modifiers: UInt32 {
    switch self {
    case .controlOption: Modifier.control | Modifier.option
    case .commandOption: Modifier.command | Modifier.option
    }
  }

  public var title: String { Modifier.symbols(modifiers) }
}

/// What already holds a shortcut a person tries to record.
public enum Conflict: Equatable, Sendable {
  /// A shortcut macOS itself uses, from System Settings › Keyboard › Keyboard Shortcuts.
  case system
  /// A menu command nearly every app has, such as ⌘C for Copy.
  case appMenus(String)
  /// Another of WindowPlacer's own actions.
  case action(Action)
  /// Another app registered it, so macOS refused it to WindowPlacer.
  case otherApp

  /// The sentence the recorder shows when it refuses the shortcut.
  public var message: String {
    switch self {
    case .system: localized("macOS already uses this shortcut. Pick another.")
    case .appMenus(let command):
      String(format: localized("Apps use this shortcut for %@. Pick another."), localized(command))
    case .action(let action): String(format: localized("This shortcut is already set for %@. Pick another."), action.title)
    case .otherApp: localized("Another app already uses this shortcut. Pick another.")
    }
  }
}

/// The menu shortcuts that the standard Edit, File, Window and app menus give nearly every Mac app.
/// A global shortcut on one of them would take it away from every app.
public let standardMenuShortcuts: [KeyCombo: String] = {
  let cmd = Modifier.command, shift = Modifier.shift, opt = Modifier.option, ctrl = Modifier.control
  let table: [(UInt32, UInt32, String)] = [
    (0, cmd, "Select All"), (1, cmd, "Save"), (1, cmd | shift, "Save As"), (3, cmd, "Find"),
    (3, cmd | ctrl, "Enter Full Screen"), (4, cmd, "Hide"), (4, cmd | opt, "Hide Others"),
    (5, cmd, "Find Next"), (5, cmd | shift, "Find Previous"), (6, cmd, "Undo"), (6, cmd | shift, "Redo"),
    (7, cmd, "Cut"), (8, cmd, "Copy"), (9, cmd, "Paste"), (9, cmd | opt | shift, "Paste and Match Style"),
    (11, cmd, "Bold"), (12, cmd, "Quit"), (13, cmd, "Close"), (14, cmd, "Use Selection for Find"),
    (17, cmd, "New Tab"), (31, cmd, "Open"), (32, cmd, "Underline"), (34, cmd, "Italic"), (35, cmd, "Print"),
    (43, cmd, "Settings"), (44, cmd | shift, "Help"), (45, cmd, "New"), (46, cmd, "Minimize"),
    (50, cmd, "Cycle Windows"),
  ]
  return Dictionary(uniqueKeysWithValues: table.map { (KeyCombo(keyCode: $0.0, modifiers: $0.1), $0.2) })
}()

/// The first thing that already holds `key`, checked before WindowPlacer tries to register it.
/// `system` holds the enabled shortcuts macOS reports; `current` holds WindowPlacer's own.
public func conflict(
  _ key: Hotkey, for action: Action, current: [Action: Hotkey], system: Set<KeyCombo>
) -> Conflict? {
  let combo = key.combo
  if system.contains(combo) { return .system }
  if let name = standardMenuShortcuts[combo] { return .appMenus(name) }
  if let other = Action.allCases.first(where: { $0 != action && current[$0]?.combo == combo }) {
    return .action(other)
  }
  return nil
}
