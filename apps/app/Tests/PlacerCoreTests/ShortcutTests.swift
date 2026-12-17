import Testing
import PlacerCore

@Test func `every action has a default shortcut and none repeat`() {
  #expect(Set(Hotkey.defaults.keys) == Set(Action.allCases))
  #expect(Set(Hotkey.defaults.values.map(\.combo)).count == Action.allCases.count)
}

@Test func `no default shortcut is one a standard menu or macOS uses`() {
  for (action, key) in Hotkey.defaults {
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
