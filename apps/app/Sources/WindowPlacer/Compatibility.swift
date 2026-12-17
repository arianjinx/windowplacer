import AppKit

extension NSApplication {
  /// Shadows AppKit's macOS 14 `activate()`, so this app and Signature.swift also run on macOS 13.
  /// On macOS 14 and later it sends the same `activate` message AppKit's method does.
  func activate() {
    if #available(macOS 14, *) {
      _ = perform(NSSelectorFromString("activate"))
    } else {
      activate(ignoringOtherApps: true)
    }
  }
}
