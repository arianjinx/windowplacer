import AppKit
import PlacerCore

/// The status item and its menu. The menu fills each time it opens, so launch pays for the icon only and a
/// shortcut changed in Settings shows at once.
final class StatusMenu: NSObject, NSMenuDelegate {
  private let item = Signature.shared.statusItem(length: NSStatusItem.squareLength)
  private let menu = NSMenu()
  private unowned let controller: Controller

  init(controller: Controller) {
    self.controller = controller
    super.init()
    menu.delegate = self
    item.menu = menu
    item.button?.image = Glyph.windowHalves.menuBarImage(label: "WindowPlacer")
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    let access =
      AX.isTrusted()
      ? controller.refusedApps.sorted().map { String(format: localized("Allow Access to Place %@ Windows…"), $0) }
      : [String(format: localized("Allow WindowPlacer in %@…"), accessibilityListName())]
    for title in access { menu.addItem(entry(title, #selector(openAccess))) }
    if !access.isEmpty { menu.addItem(.separator()) }
    let keys = Store.hotkeys()
    for (index, group) in Action.groups.enumerated() {
      if index > 0 { menu.addItem(.separator()) }
      for action in group { menu.addItem(place(action, key: keys[action])) }
    }
    let more = NSMenu()
    for (index, group) in Action.more.enumerated() {
      if index > 0 { more.addItem(.separator()) }
      for action in group { more.addItem(place(action, key: keys[action])) }
    }
    let moreItem = NSMenuItem(title: localized("More Placements"), action: nil, keyEquivalent: "")
    moreItem.submenu = more
    menu.addItem(.separator())
    menu.addItem(moreItem)
    let settings = entry(localized("Settings…"), #selector(openSettings))
    settings.keyEquivalent = ","
    Signature.shared.menuFooter(settings: settings).forEach(menu.addItem)
  }

  @objc private func placeFromMenu(_ sender: NSMenuItem) {
    guard let raw = sender.representedObject as? String, let action = Action(rawValue: raw) else { return }
    controller.perform(action)
  }

  @objc private func openSettings() { controller.openSettings() }

  @objc private func openAccess() { AX.openSettings() }

  private func entry(_ title: String, _ selector: Selector) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: selector, keyEquivalent: "")
    item.target = self
    return item
  }

  private func place(_ action: Action, key: Hotkey?) -> NSMenuItem {
    let item = entry(action.title, #selector(placeFromMenu(_:)))
    item.representedObject = action.rawValue
    if let key, let shown = Self.equivalent(for: key) {
      item.keyEquivalent = shown.characters
      item.keyEquivalentModifierMask = shown.modifiers
    }
    return item
  }

  /// The key equivalent the menu prints beside a shortcut: arrows, Return and single characters. Other keys,
  /// such as F-keys, show no shortcut in the menu and still work.
  private static func equivalent(for key: Hotkey) -> (characters: String, modifiers: NSEvent.ModifierFlags)? {
    var modifiers: NSEvent.ModifierFlags = []
    if key.modifiers & Modifier.control != 0 { modifiers.insert(.control) }
    if key.modifiers & Modifier.option != 0 { modifiers.insert(.option) }
    if key.modifiers & Modifier.shift != 0 { modifiers.insert(.shift) }
    if key.modifiers & Modifier.command != 0 { modifiers.insert(.command) }
    let special: [UInt32: Int] = [
      123: NSLeftArrowFunctionKey, 124: NSRightArrowFunctionKey, 125: NSDownArrowFunctionKey,
      126: NSUpArrowFunctionKey, 36: 0x0D, 51: 0x08,
    ]
    if let code = special[key.keyCode], let scalar = UnicodeScalar(UInt32(code)) {
      return (String(Character(scalar)), modifiers)
    }
    let name = String(key.label.dropFirst(Modifier.symbols(key.modifiers).count))
    return name.count == 1 ? (name.lowercased(), modifiers) : nil
  }
}
