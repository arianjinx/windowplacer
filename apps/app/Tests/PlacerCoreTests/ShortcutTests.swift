import Testing
import PlacerCore

@Test(arguments: KeySet.allCases)
func `every action in the main menu has a default shortcut and none repeat`(set: KeySet) {
  let keys = Hotkey.defaults(for: set)
  #expect(Set(Action.groups.joined()).isSubset(of: keys.keys))
  #expect(Set(keys.values.map(\.combo)).count == keys.count)
}

@Test func `the command option set builds every shortcut on command option`() throws {
  let command = Hotkey.defaults(for: .commandOption)
  let both = Modifier.command | Modifier.option
  for (action, key) in command { #expect(key.modifiers & both == both, "\(action)") }
  #expect(try #require(command[.leftHalf]).label == "⌥⌘←")
  #expect(try #require(command[.leftThird]).label == "⌥⇧⌘1")
  #expect(try #require(command[.nextDisplay]).label == "⌃⌥⌘→")
  #expect(Hotkey.defaults == Hotkey.defaults(for: .controlOption))
}

@Test func `the command option set leaves the keys apps hold under command option`() {
  let taken: [UInt32: String] = [
    2: "Dock", 3: "Find and Replace", 32: "Page Source", 34: "Developer Tools", 38: "Console", 8: "Copy Path",
    51: "Delete Immediately", 17: "Toolbar", 4: "Hide Others", 46: "Minimize All", 13: "Close All",
    37: "Downloads", 11: "Bookmarks", 35: "Path Bar", 1: "Save All", 9: "Move", 53: "Force Quit", 49: "Finder Search",
    29: "Text", 18: "Heading 1", 19: "Heading 2", 20: "Heading 3", 21: "To-do", 23: "Bullets", 22: "Numbers",
    26: "Toggle", 28: "Code", 25: "Page",
  ]
  for (action, key) in Hotkey.defaults(for: .commandOption) where key.modifiers == Modifier.command | Modifier.option {
    #expect(taken[key.keyCode] == nil, "\(action) takes ⌘⌥ \(taken[key.keyCode] ?? "")")
  }
}

@Test(arguments: KeySet.allCases)
func `no default shortcut is a number shortcut macOS holds`(set: KeySet) {
  let shift = Modifier.command | Modifier.shift
  let screenshots = [20, 21, 23, 22, 26].map { KeyCombo(keyCode: $0, modifiers: shift) }
  let held = Set(screenshots + [KeyCombo(keyCode: 21, modifiers: shift | Modifier.option)])
  for (action, key) in Hotkey.defaults(for: set) { #expect(!held.contains(key.combo), "\(action) takes \(key.label)") }
}

@Test(arguments: KeySet.allCases)
func `no default shortcut is one a standard menu or macOS uses`(set: KeySet) {
  for (action, key) in Hotkey.defaults(for: set) {
    #expect(standardMenuShortcuts[key.combo] == nil, "\(action)")
    #expect(key.modifiers & (Modifier.control | Modifier.option) != 0, "\(action) needs ⌃ or ⌥")
  }
}

@Test func `a default label lists modifiers in the order macOS writes them`() throws {
  #expect(try #require(Hotkey.defaults[.leftHalf]).label == "⌃⌥←")
  #expect(try #require(Hotkey.defaults[.nextDisplay]).label == "⌃⌥⌘→")
}

@Test func `a shortcut macOS uses is refused`() throws {
  let spotlight = Hotkey(keyCode: 49, modifiers: Modifier.command, label: "⌘Space")
  let system: Set = [KeyCombo(keyCode: 49, modifiers: Modifier.command)]
  #expect(conflict(spotlight, for: .maximize, current: Hotkey.defaults, system: system) == .system)
}

@Test func `system shortcuts compare without non-modifier bits`() {
  let system: Set = [KeyCombo(keyCode: 49, modifiers: Modifier.command | 0x8000_0000)]
  let key = Hotkey(keyCode: 49, modifiers: Modifier.command, label: "⌘Space")
  #expect(conflict(key, for: .maximize, current: [:], system: system) == .system)
}

@Test func `a standard menu shortcut is refused by its name`() {
  let copy = Hotkey(keyCode: 8, modifiers: Modifier.command, label: "⌘C")
  #expect(conflict(copy, for: .center, current: Hotkey.defaults, system: []) == .appMenus("Copy"))
  #expect(conflict(copy, for: .center, current: [:], system: [])?.message == "Apps use this shortcut for Copy. Pick another.")
}

@Test func `another action's shortcut is refused, the same action's is not`() throws {
  let left = try #require(Hotkey.defaults[.leftHalf])
  #expect(conflict(left, for: .rightHalf, current: Hotkey.defaults, system: []) == .action(.leftHalf))
  #expect(conflict(left, for: .leftHalf, current: Hotkey.defaults, system: []) == nil)
}

@Test func `a free shortcut, or one differing only by shift, passes`() throws {
  let left = try #require(Hotkey.defaults[.leftHalf])
  let shifted = Hotkey(keyCode: left.keyCode, modifiers: left.modifiers | Modifier.shift, key: "←")
  #expect(shifted.label == "⌃⌥⇧←")
  #expect(conflict(shifted, for: .rightHalf, current: Hotkey.defaults, system: []) == nil)
}
