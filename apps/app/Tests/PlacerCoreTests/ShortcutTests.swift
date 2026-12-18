import Testing
import PlacerCore

@Test(arguments: ArrowSet.allCases)
func `every action in the main menu has a default shortcut and none repeat`(arrows: ArrowSet) {
  let keys = Hotkey.defaults(for: arrows)
  #expect(Set(Action.groups.joined()).isSubset(of: keys.keys))
  #expect(Set(keys.values.map(\.combo)).count == keys.count)
}

@Test func `the command option set moves only the halves`() throws {
  let standard = Hotkey.defaults(for: .controlOption), command = Hotkey.defaults(for: .commandOption)
  #expect(try #require(command[.leftHalf]).label == "⌥⌘←")
  #expect(try #require(command[.topHalf]).label == "⌥⌘↑")
  let halves: Set<Action> = [.leftHalf, .rightHalf, .topHalf, .bottomHalf]
  for (action, key) in standard where !halves.contains(action) { #expect(command[action] == key, "\(action)") }
  #expect(Hotkey.defaults == standard)
}

@Test(arguments: ArrowSet.allCases)
func `no default shortcut is one a standard menu or macOS uses`(arrows: ArrowSet) {
  for (action, key) in Hotkey.defaults(for: arrows) {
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
