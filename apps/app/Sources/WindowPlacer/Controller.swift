import AppKit
import PlacerCore

/// Owns the shortcuts, the placer and the optional drag watcher, and turns a shortcut into a placed window.
/// At rest it does nothing: Carbon holds the shortcuts, so an idle WindowPlacer has no timer, no event tap and
/// no standing Accessibility connection.
final class Controller {
  private let placer = Placer(cycles: Store.cycles, gap: Store.gap)
  private lazy var hotkeys = Hotkeys { [unowned self] in perform($0) }
  private lazy var drag = DragSnap(placer: placer)
  private lazy var settings = SettingsWindow(controller: self)
  private var menu: StatusMenu?
  private var recording = false

  /// Shortcuts macOS refused at the last registration because another app holds them.
  private(set) var refused: Set<Action> = []

  func start() {
    menu = StatusMenu(controller: self)
    registerHotkeys()
    if Store.dragSnap { drag.setOn(true) }
  }

  /// Apps macOS did not let WindowPlacer control at their last shortcut, by name, so the menu can ask for access.
  private(set) var refusedApps: Set<String> = []

  /// Places the frontmost app's focused window. The work runs on the placer's executor, so this returns at once.
  func perform(_ action: Action) {
    guard AX.ensureTrusted(), let app = frontmostApp() else {
      NSSound.beep()
      return
    }
    let displays = Screens.displays()
    let pid = app.processIdentifier, name = app.localizedName ?? app.bundleIdentifier ?? ""
    Task {
      let missed = await placer.perform(action, pid: pid, displays: displays)
      if missed == .refused { refusedApps.insert(name) } else { refusedApps.remove(name) }
      if missed != nil { NSSound.beep() }
    }
  }

  func setHotkey(_ key: Hotkey?, for action: Action) {
    Store.setHotkey(key, for: action)
    registerHotkeys()
  }

  /// Saves `key` unless something already holds it, and says what does.
  func record(_ key: Hotkey, for action: Action) -> Conflict? {
    let current = Store.hotkeys()
    if let held = conflict(key, for: action, current: current, system: Hotkeys.systemShortcuts()) { return held }
    Store.setHotkey(key, for: action)
    if hotkeys.register(Store.hotkeys()).contains(action) {
      Store.setHotkey(current[action], for: action)
      registerHotkeys()
      return .otherApp
    }
    registerHotkeys()
    return nil
  }

  /// The shortcuts belong to the recorder while it listens, so they would not swallow the keys being typed.
  func setRecording(_ on: Bool) {
    recording = on
    registerHotkeys()
  }

  func setCycles(_ on: Bool) {
    Store.cycles = on
    Task { await placer.setCycles(on) }
  }

  func setGap(_ points: Double) {
    Store.gap = points
    let gap = Store.gap
    Task { await placer.setGap(gap) }
  }

  /// Switches the arrow set. A half the person recorded by hand keeps its shortcut.
  func setArrows(_ arrows: ArrowSet) {
    Store.arrows = arrows
    registerHotkeys()
  }

  func setDragSnap(_ on: Bool) {
    Store.dragSnap = on
    if on { _ = AX.ensureTrusted() }
    drag.setOn(on)
  }

  func openSettings() { settings.show() }

  /// Every saved setting goes and the shortcuts, cycling and drag snapping follow at once.
  func resetToDefaults() {
    ResetToDefaults.run()
    registerHotkeys()
    let cycles = Store.cycles, gap = Store.gap
    Task {
      await placer.setCycles(cycles)
      await placer.setGap(gap)
    }
    drag.setOn(Store.dragSnap)
  }

  private func registerHotkeys() {
    if recording {
      hotkeys.unregisterAll()
    } else {
      refused = hotkeys.register(Store.hotkeys())
    }
  }

  private func frontmostApp() -> NSRunningApplication? {
    guard let app = NSWorkspace.shared.frontmostApplication,
      app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    else { return nil }
    return app
  }
}
