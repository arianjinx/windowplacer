import AppKit
import ApplicationServices

/// The Accessibility permission. Checking it is a local call that never messages another app.
enum AX {
  private static var asked = false

  static func isTrusted() -> Bool { AXIsProcessTrusted() }

  /// True when allowed. The first miss in a run also shows macOS's own prompt; later misses stay quiet.
  static func ensureTrusted() -> Bool {
    if isTrusted() { return true }
    if !asked {
      asked = true
      _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
    return false
  }

  static func openSettings() {
    let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
  }
}

/// macOS 15 and later tile a window dragged to a screen edge on their own. With drag snapping on, both would act.
enum EdgeTiling {
  private static let domain = "com.apple.WindowManager"
  private static let keys = ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag"]

  static var isOn: Bool {
    guard #available(macOS 15, *) else { return false }
    let saved = UserDefaults(suiteName: domain)?.object(forKey: keys[0]) as? Bool
    return saved ?? true
  }

  static func turnOff() {
    guard let defaults = UserDefaults(suiteName: domain) else { return }
    for key in keys { defaults.set(false, forKey: key) }
  }
}
