import AppKit
import PlacerCore

/// The screens and the pointer in Accessibility coordinates, where y grows downward from the top of the
/// primary screen, which is the first of `NSScreen.screens`.
enum Screens {
  static func displays() -> [Display] {
    let screens = NSScreen.screens
    guard let primary = screens.first?.frame.height else { return [] }
    return screens.map { Display(frame: box($0.frame, primary), visible: box($0.visibleFrame, primary)) }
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
