import Foundation

/// The text for `key` in the person's language, from the app's Localizable.strings, or `key` itself.
public func localized(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }

/// Everything a shortcut can ask for.
public enum Action: String, CaseIterable, Sendable {
  case leftHalf, rightHalf, topHalf, bottomHalf
  case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
  case topLeft, topRight, bottomLeft, bottomRight
  case maximize, center, nextDisplay
  case previousDisplay, restore
  case firstFourth, secondFourth, thirdFourth, lastFourth
  case topLeftSixth, topCenterSixth, topRightSixth, bottomLeftSixth, bottomCenterSixth, bottomRightSixth
  case maximizeWidth, maximizeHeight, comfortable, fullScreen
  case moveLeft, moveRight, moveUp, moveDown

  /// The order the menu lists the actions in, with a gap between groups.
  public static let groups: [[Action]] = [
    [.leftHalf, .rightHalf, .topHalf, .bottomHalf],
    [.leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds],
    [.topLeft, .topRight, .bottomLeft, .bottomRight],
    [.maximize, .center, .restore, .nextDisplay, .previousDisplay],
  ]

  /// The actions the menu keeps in a submenu, in the same grouped order.
  public static let more: [[Action]] = [
    [.firstFourth, .secondFourth, .thirdFourth, .lastFourth],
    [.topLeftSixth, .topCenterSixth, .topRightSixth, .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth],
    [.maximizeWidth, .maximizeHeight, .comfortable, .fullScreen],
    [.moveLeft, .moveRight, .moveUp, .moveDown],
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
    case .previousDisplay: localized("Previous display")
    case .restore: localized("Restore")
    case .firstFourth: localized("First fourth")
    case .secondFourth: localized("Second fourth")
    case .thirdFourth: localized("Third fourth")
    case .lastFourth: localized("Last fourth")
    case .topLeftSixth: localized("Top left sixth")
    case .topCenterSixth: localized("Top center sixth")
    case .topRightSixth: localized("Top right sixth")
    case .bottomLeftSixth: localized("Bottom left sixth")
    case .bottomCenterSixth: localized("Bottom center sixth")
    case .bottomRightSixth: localized("Bottom right sixth")
    case .maximizeWidth: localized("Maximize width")
    case .maximizeHeight: localized("Maximize height")
    case .comfortable: localized("Comfortable size")
    case .fullScreen: localized("Full screen")
    case .moveLeft: localized("Move to left edge")
    case .moveRight: localized("Move to right edge")
    case .moveUp: localized("Move to top edge")
    case .moveDown: localized("Move to bottom edge")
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
  /// The frames `action` steps through inside `visible`, `gap` points apart and from the edges. A half shortcut
  /// steps half, third, two thirds; every other area action has one frame, and an action that depends on the
  /// window, such as `center`, has none.
  public static func steps(_ action: Action, in visible: Box, gap: Double = 0) -> [Box] {
    areas(action, in: visible).map { gapped($0, in: visible, gap: gap) }
  }

  /// A frame cut from `visible` pulled in by `gap` where it meets the edge of `visible`, and by half of it where
  /// it meets a neighbour, so two neighbours always end up exactly `gap` apart.
  public static func gapped(_ frame: Box, in visible: Box, gap: Double) -> Box {
    guard gap > 0 else { return frame }
    let near = gap - (gap / 2).rounded(.down), far = (gap / 2).rounded(.down)
    let left = frame.x <= visible.x ? gap : near, right = frame.maxX >= visible.maxX ? gap : far
    let top = frame.y <= visible.y ? gap : near, bottom = frame.maxY >= visible.maxY ? gap : far
    let inner = Box(
      x: frame.x + left, y: frame.y + top, width: frame.width - left - right, height: frame.height - top - bottom)
    return inner.width >= 1 && inner.height >= 1 ? inner : frame
  }

  /// A comfortable window for reading or writing, in the middle of the area: 60% of its width, up to 1024
  /// points, and 75% of its height, up to 768 points.
  public static func comfortable(in area: Box) -> Box {
    let w = min((area.width * 0.6).rounded(), 1024), h = min((area.height * 0.75).rounded(), 768)
    return centered(Box(x: area.x, y: area.y, width: w, height: h), in: area)
  }

  /// The window at its own size, clamped to the area, pushed against one of the area's edges or stretched
  /// across it. Returns nil for an action that is not about one edge.
  public static func pinned(_ action: Action, _ window: Box, in area: Box) -> Box? {
    let w = min(window.width, area.width), h = min(window.height, area.height)
    let x = min(max(window.x, area.x), area.maxX - w), y = min(max(window.y, area.y), area.maxY - h)
    switch action {
    case .moveLeft: return Box(x: area.x, y: y, width: w, height: h)
    case .moveRight: return Box(x: area.maxX - w, y: y, width: w, height: h)
    case .moveUp: return Box(x: x, y: area.y, width: w, height: h)
    case .moveDown: return Box(x: x, y: area.maxY - h, width: w, height: h)
    case .maximizeWidth: return Box(x: area.x, y: y, width: area.width, height: h)
    case .maximizeHeight: return Box(x: x, y: area.y, width: w, height: area.height)
    default: return nil
    }
  }

  private static func areas(_ action: Action, in visible: Box) -> [Box] {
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
    case .topLeft: return [cell(0, 0, of: 2, by: 2, v)]
    case .topRight: return [cell(1, 0, of: 2, by: 2, v)]
    case .bottomLeft: return [cell(0, 1, of: 2, by: 2, v)]
    case .bottomRight: return [cell(1, 1, of: 2, by: 2, v)]
    case .firstFourth: return [columns(0, 1, of: 4, v)]
    case .secondFourth: return [columns(1, 2, of: 4, v)]
    case .thirdFourth: return [columns(2, 3, of: 4, v)]
    case .lastFourth: return [columns(3, 4, of: 4, v)]
    case .topLeftSixth: return [cell(0, 0, of: 3, by: 2, v)]
    case .topCenterSixth: return [cell(1, 0, of: 3, by: 2, v)]
    case .topRightSixth: return [cell(2, 0, of: 3, by: 2, v)]
    case .bottomLeftSixth: return [cell(0, 1, of: 3, by: 2, v)]
    case .bottomCenterSixth: return [cell(1, 1, of: 3, by: 2, v)]
    case .bottomRightSixth: return [cell(2, 1, of: 3, by: 2, v)]
    case .maximize: return [v]
    case .center, .nextDisplay, .previousDisplay, .restore, .maximizeWidth, .maximizeHeight, .comfortable,
      .fullScreen, .moveLeft, .moveRight, .moveUp, .moveDown:
      return []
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

  private static func cell(_ column: Int, _ row: Int, of columns: Int, by rows: Int, _ v: Box) -> Box {
    let across = span(v.x, v.width, column, column + 1, of: columns)
    let down = span(v.y, v.height, row, row + 1, of: rows)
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
