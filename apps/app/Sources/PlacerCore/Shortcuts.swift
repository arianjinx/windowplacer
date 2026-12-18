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

  /// The starting shortcuts for an arrow set. Only the four halves change with it.
  public static func defaults(for arrows: ArrowSet) -> [Action: Hotkey] {
    let ctrlOpt = Modifier.control | Modifier.option
    let table: [(Action, UInt32, UInt32, String)] = [
      (.leftHalf, 123, arrows.modifiers, "←"), (.rightHalf, 124, arrows.modifiers, "→"),
      (.topHalf, 126, arrows.modifiers, "↑"), (.bottomHalf, 125, arrows.modifiers, "↓"),
      (.topLeft, 32, ctrlOpt, "U"), (.topRight, 34, ctrlOpt, "I"),
      (.bottomLeft, 38, ctrlOpt, "J"), (.bottomRight, 40, ctrlOpt, "K"),
      (.leftThird, 2, ctrlOpt, "D"), (.centerThird, 3, ctrlOpt, "F"), (.rightThird, 5, ctrlOpt, "G"),
      (.leftTwoThirds, 14, ctrlOpt, "E"), (.rightTwoThirds, 17, ctrlOpt, "T"),
      (.maximize, 36, ctrlOpt, "↩"), (.center, 8, ctrlOpt, "C"), (.restore, 51, ctrlOpt, "⌫"),
      (.nextDisplay, 124, ctrlOpt | Modifier.command, "→"), (.previousDisplay, 123, ctrlOpt | Modifier.command, "←"),
    ]
    return Dictionary(uniqueKeysWithValues: table.map { ($0.0, Hotkey(keyCode: $0.1, modifiers: $0.2, key: $0.3)) })
  }
}

/// The modifiers the four arrow keys use for halves. ⌘⌥ arrows switch tabs in most browsers and editors, so
/// it is a choice a person makes, never the default.
public enum ArrowSet: String, CaseIterable, Sendable {
  case controlOption, commandOption

  public var modifiers: UInt32 {
    switch self {
    case .controlOption: Modifier.control | Modifier.option
    case .commandOption: Modifier.command | Modifier.option
    }
  }

  public var title: String { Modifier.symbols(modifiers) + " ← → ↑ ↓" }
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
