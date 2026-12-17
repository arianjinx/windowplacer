import Foundation

/// The text for `key` in the person's language, from the app's Localizable.strings, or `key` itself.
public func localized(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }

/// Everything a shortcut can ask for.
public enum Action: String, CaseIterable, Sendable {
  case leftHalf, rightHalf, topHalf, bottomHalf
  case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
  case topLeft, topRight, bottomLeft, bottomRight
  case maximize, center, nextDisplay

  /// The order a menu lists the actions in, with a gap between groups.
  public static let groups: [[Action]] = [
    [.leftHalf, .rightHalf, .topHalf, .bottomHalf],
    [.leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds],
    [.topLeft, .topRight, .bottomLeft, .bottomRight],
    [.maximize, .center, .nextDisplay],
  ]

  public var title: String {
    switch self {
    case .leftHalf: localized("Left half")
    case .rightHalf: localized("Right half")
    case .topHalf: localized("Top half")
    case .bottomHalf: localized("Bottom half")
    case .leftThird: localized("Left third")
    case .centerThird: localized("Center third")
    case .rightThird: localized("Right third")
    case .leftTwoThirds: localized("Left two thirds")
    case .rightTwoThirds: localized("Right two thirds")
    case .topLeft: localized("Top left quarter")
    case .topRight: localized("Top right quarter")
    case .bottomLeft: localized("Bottom left quarter")
    case .bottomRight: localized("Bottom right quarter")
    case .maximize: localized("Maximize")
    case .center: localized("Center")
    case .nextDisplay: localized("Next display")
    }
  }
}

public enum WriteOrder: Equatable, Sendable {
  case sizeFirst
  case positionFirst
}

/// Where each action puts a window. Every edge is rounded to a whole point from the same formula, so two
/// areas that share an edge share it exactly and never leave a gap or an overlap.
public enum Placement {
  /// The frames `action` steps through inside `visible`. A half shortcut steps half, third, two thirds;
  /// every other area action has one frame, and `center` and `nextDisplay` depend on the window and have none.
  public static func steps(_ action: Action, in visible: Box) -> [Box] {
    let v = visible
    switch action {
    case .leftHalf: return [columns(0, 1, of: 2, v), columns(0, 1, of: 3, v), columns(0, 2, of: 3, v)]
    case .rightHalf: return [columns(1, 2, of: 2, v), columns(2, 3, of: 3, v), columns(1, 3, of: 3, v)]
    case .topHalf: return [rows(0, 1, of: 2, v), rows(0, 1, of: 3, v), rows(0, 2, of: 3, v)]
    case .bottomHalf: return [rows(1, 2, of: 2, v), rows(2, 3, of: 3, v), rows(1, 3, of: 3, v)]
    case .leftThird: return [columns(0, 1, of: 3, v)]
    case .centerThird: return [columns(1, 2, of: 3, v)]
    case .rightThird: return [columns(2, 3, of: 3, v)]
    case .leftTwoThirds: return [columns(0, 2, of: 3, v)]
    case .rightTwoThirds: return [columns(1, 3, of: 3, v)]
    case .topLeft: return [quarter(0, 0, v)]
    case .topRight: return [quarter(1, 0, v)]
    case .bottomLeft: return [quarter(0, 1, v)]
    case .bottomRight: return [quarter(1, 1, v)]
    case .maximize: return [v]
    case .center, .nextDisplay: return []
    }
  }

  /// The window at its own size, clamped to the area, in the middle of it.
  public static func centered(_ window: Box, in visible: Box) -> Box {
    let w = min(window.width, visible.width), h = min(window.height, visible.height)
    return Box(
      x: (visible.x + (visible.width - w) / 2).rounded(.down),
      y: (visible.y + (visible.height - h) / 2).rounded(.down),
      width: w, height: h)
  }

  /// The window on another display, in the same relative place and at the same share of the screen.
  public static func carried(_ window: Box, from source: Box, to target: Box) -> Box {
    guard source.width > 0, source.height > 0 else { return centered(window, in: target) }
    let sx = target.width / source.width, sy = target.height / source.height
    let w = min((window.width * sx).rounded(), target.width)
    let h = min((window.height * sy).rounded(), target.height)
    let x = min(max(target.x + ((window.x - source.x) * sx).rounded(), target.x), target.maxX - w)
    let y = min(max(target.y + ((window.y - source.y) * sy).rounded(), target.y), target.maxY - h)
    return Box(x: x, y: y, width: w, height: h)
  }

  /// A window that only shrinks changes its size first, so it never reaches past the edge of its screen on the way.
  public static func order(from current: Box, to target: Box) -> WriteOrder {
    target.width <= current.width && target.height <= current.height ? .sizeFirst : .positionFirst
  }

  private static func columns(_ from: Int, _ to: Int, of parts: Int, _ v: Box) -> Box {
    let (start, length) = span(v.x, v.width, from, to, of: parts)
    return Box(x: start, y: v.y, width: length, height: v.height)
  }

  private static func rows(_ from: Int, _ to: Int, of parts: Int, _ v: Box) -> Box {
    let (start, length) = span(v.y, v.height, from, to, of: parts)
    return Box(x: v.x, y: start, width: v.width, height: length)
  }

  private static func quarter(_ column: Int, _ row: Int, _ v: Box) -> Box {
    let across = span(v.x, v.width, column, column + 1, of: 2)
    let down = span(v.y, v.height, row, row + 1, of: 2)
    return Box(x: across.start, y: down.start, width: across.length, height: down.length)
  }

  private static func span(
    _ origin: Double, _ length: Double, _ from: Int, _ to: Int, of parts: Int
  ) -> (start: Double, length: Double) {
    let start = max(origin, (origin + length * Double(from) / Double(parts)).rounded())
    let end = min(origin + length, (origin + length * Double(to) / Double(parts)).rounded())
    return (start, end - start)
  }
}
