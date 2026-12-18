import AppKit
import PlacerCore

/// The screens and the pointer in Accessibility coordinates, where y grows downward from the top of the
/// primary screen, which is the first of `NSScreen.screens`.
enum Screens {
  /// Each display, its visible area narrowed to leave Stage Manager's recent apps in view while they show.
  static func displays() -> [Display] {
    let screens = NSScreen.screens
    guard let primary = screens.first?.frame.height else { return [] }
    let strip = StageManager.strip()
    return screens.map {
      let display = Display(frame: box($0.frame, primary), visible: box($0.visibleFrame, primary))
      return strip.map { display.reserving(strip: Display.stageStrip, onRight: $0) } ?? display
    }
  }

  static func pointer() -> (x: Double, y: Double)? {
    guard let primary = NSScreen.screens.first?.frame.height else { return nil }
    let at = NSEvent.mouseLocation
    return (Double(at.x), Space.flipped(y: Double(at.y), primaryHeight: Double(primary)))
  }

  /// An Accessibility box as an AppKit rectangle, for the drag preview.
  static func rect(_ box: Box) -> NSRect {
    let primary = Double(NSScreen.screens.first?.frame.height ?? 0)
    let flipped = Space.flipped(box, primaryHeight: primary)
    return NSRect(x: flipped.x, y: flipped.y, width: flipped.width, height: flipped.height)
  }

  private static func box(_ rect: NSRect, _ primary: Double) -> Box {
    Space.flipped(
      Box(x: Double(rect.minX), y: Double(rect.minY), width: Double(rect.width), height: Double(rect.height)),
      primaryHeight: primary)
  }
}

/// Stage Manager's settings, read from its own preferences each time a window is placed, so turning it on or off
/// takes effect at the next shortcut with nothing watching in between.
enum StageManager {
  /// nil when Stage Manager is off or hides its recent apps; otherwise whether the strip is on the right, which
  /// it is when the Dock sits on the left.
  static func strip() -> Bool? {
    guard let manager = UserDefaults(suiteName: "com.apple.WindowManager"),
      manager.bool(forKey: "GloballyEnabled"), !manager.bool(forKey: "AutoHide")
    else { return nil }
    return UserDefaults(suiteName: "com.apple.dock")?.string(forKey: "orientation") == "left"
  }
}
