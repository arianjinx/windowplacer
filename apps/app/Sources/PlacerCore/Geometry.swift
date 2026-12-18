import Foundation

/// A rectangle in points whose `y` grows downward, the way the Accessibility API reports a window.
public struct Box: Equatable, Sendable {
  public var x: Double
  public var y: Double
  public var width: Double
  public var height: Double

  public init(x: Double, y: Double, width: Double, height: Double) {
    self.x = x
    self.y = y
    self.width = width
    self.height = height
  }

  public var maxX: Double { x + width }
  public var maxY: Double { y + height }
  public var midX: Double { x + width / 2 }
  public var midY: Double { y + height / 2 }
  public var area: Double { width * height }

  /// The area both boxes cover, zero when they only touch.
  public func overlap(with other: Box) -> Double {
    let w = min(maxX, other.maxX) - max(x, other.x)
    let h = min(maxY, other.maxY) - max(y, other.y)
    return w > 0 && h > 0 ? w * h : 0
  }

  public func contains(x px: Double, y py: Double) -> Bool {
    px >= x && px < maxX && py >= y && py < maxY
  }

  public func isInside(_ outer: Box) -> Bool {
    x >= outer.x && y >= outer.y && maxX <= outer.maxX && maxY <= outer.maxY
  }

  /// The box pulled in by `amount` on every side, or the box itself when that would leave nothing.
  public func inset(by amount: Double) -> Box {
    guard amount > 0, width > 2 * amount + 1, height > 2 * amount + 1 else { return self }
    return Box(x: x + amount, y: y + amount, width: width - 2 * amount, height: height - 2 * amount)
  }

  public func isClose(to other: Box, tolerance: Double) -> Bool {
    abs(x - other.x) <= tolerance && abs(y - other.y) <= tolerance
      && abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
  }
}

/// AppKit counts y upward from the bottom of the primary display, and Accessibility counts it downward
/// from the top. The same flip converts in both directions.
public enum Space {
  public static func flipped(_ box: Box, primaryHeight: Double) -> Box {
    Box(x: box.x, y: primaryHeight - box.y - box.height, width: box.width, height: box.height)
  }

  public static func flipped(y: Double, primaryHeight: Double) -> Double { primaryHeight - y }
}

/// One screen in Accessibility coordinates: its full frame and the part below the menu bar and beside the Dock.
public struct Display: Equatable, Sendable {
  public let frame: Box
  public let visible: Box

  public init(frame: Box, visible: Box) {
    self.frame = frame
    self.visible = visible
  }
}

extension Display {
  /// How wide a strip Stage Manager's recent apps take beside the windows, in points.
  public static let stageStrip = 180.0

  /// The display with a strip of `width` points left out of its visible area, on the right when `onRight` and
  /// otherwise on the left, so a placed window leaves Stage Manager's recent apps in view. A display too narrow
  /// to give the strip up keeps its whole area.
  public func reserving(strip width: Double, onRight: Bool) -> Display {
    guard width > 0, visible.width > 2 * width else { return self }
    let x = onRight ? visible.x : visible.x + width
    return Display(frame: frame, visible: Box(x: x, y: visible.y, width: visible.width - width, height: visible.height))
  }
}

public enum Displays {
  /// The display the window mostly sits on, or the nearest one when it sits on none.
  public static func hosting(_ window: Box, in displays: [Display]) -> Display? {
    guard let best = displays.max(by: { window.overlap(with: $0.frame) < window.overlap(with: $1.frame) }) else { return nil }
    if window.overlap(with: best.frame) > 0 { return best }
    return displays.min { distance(from: window, to: $0.frame) < distance(from: window, to: $1.frame) }
  }

  /// The display to the right of `display`, wrapping to the leftmost after the last. Equal x orders by y.
  public static func next(after display: Display, in displays: [Display]) -> Display? {
    neighbour(of: display, in: displays, step: 1)
  }

  /// The display to the left of `display`, wrapping to the rightmost before the first.
  public static func previous(before display: Display, in displays: [Display]) -> Display? {
    neighbour(of: display, in: displays, step: -1)
  }

  private static func neighbour(of display: Display, in displays: [Display], step: Int) -> Display? {
    let ordered = displays.sorted { ($0.frame.x, $0.frame.y) < ($1.frame.x, $1.frame.y) }
    guard ordered.count > 1, let index = ordered.firstIndex(where: { $0.frame == display.frame }) else { return nil }
    return ordered[(index + step + ordered.count) % ordered.count]
  }

  private static func distance(from window: Box, to frame: Box) -> Double {
    let dx = window.midX - frame.midX, dy = window.midY - frame.midY
    return dx * dx + dy * dy
  }
}
