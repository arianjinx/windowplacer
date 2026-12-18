import Foundation

/// Decides where a window goes. It remembers the last half shortcut, so pressing it again steps
/// half, third, two thirds and back, and it forgets that the moment the person does anything else.
public struct Planner: Sendable {
  /// How far a window may sit from where the last shortcut put it and still count as untouched.
  public static let tolerance = 2.0

  private struct Last: Sendable {
    let action: Action
    let pid: Int32
    let frame: Box
    let index: Int
  }

  private var last: Last?

  /// With cycling off, a repeated shortcut always gives the first size.
  public var cycles = true

  /// Points between placed windows and between a window and the edge of the screen.
  public var gap = 0.0 {
    didSet { gap = min(max(gap.rounded(), 0), Self.maxGap) }
  }

  public static let maxGap = 40.0

  public init() {}

  /// The frame `action` gives `window`, or nil when nothing can be done, such as a next display with one display.
  /// `host` names the display to use when the window is not the thing that decides it, such as a drag to an edge.
  /// `restore` and `fullScreen` depend on more than the frame, so the placer answers them and this gives nil.
  public mutating func plan(_ action: Action, pid: Int32, window: Box, displays: [Display], host: Display? = nil) -> Box? {
    guard let host = host ?? Displays.hosting(window, in: displays) else { return nil }
    let area = host.visible.inset(by: gap)
    switch action {
    case .center:
      last = nil
      return Placement.centered(window, in: area)
    case .comfortable:
      last = nil
      return Placement.comfortable(in: area)
    case .nextDisplay, .previousDisplay:
      last = nil
      let other =
        action == .nextDisplay
        ? Displays.next(after: host, in: displays) : Displays.previous(before: host, in: displays)
      guard let other else { return nil }
      return Placement.carried(window, from: area, to: other.visible.inset(by: gap))
    case .restore, .fullScreen:
      last = nil
      return nil
    case .moveLeft, .moveRight, .moveUp, .moveDown, .maximizeWidth, .maximizeHeight:
      last = nil
      return Placement.pinned(action, window, in: area)
    default:
      let steps = Placement.steps(action, in: host.visible, gap: gap)
      guard !steps.isEmpty else { return nil }
      let index = nextIndex(action, pid: pid, window: window, steps: steps)
      let frame = steps[index]
      last = steps.count > 1 ? Last(action: action, pid: pid, frame: frame, index: index) : nil
      return frame
    }
  }

  /// Replaces the frame the last shortcut aimed at with the one the window really took, so a window that
  /// snaps to a grid, such as a terminal, still counts as untouched when the shortcut is pressed again.
  public mutating func settle(_ actual: Box) {
    guard let current = last else { return }
    last = Last(action: current.action, pid: current.pid, frame: actual, index: current.index)
  }

  /// The step after the one this shortcut gave this window, as long as the window has not moved since.
  /// A first press on a window that already fills the first step goes straight to the second.
  private func nextIndex(_ action: Action, pid: Int32, window: Box, steps: [Box]) -> Int {
    guard cycles else { return 0 }
    if let last, last.action == action, last.pid == pid, last.index < steps.count,
      window.isClose(to: last.frame, tolerance: Self.tolerance)
    {
      return (last.index + 1) % steps.count
    }
    if steps.count > 1, window.isClose(to: steps[0], tolerance: Self.tolerance) { return 1 }
    return 0
  }
}

/// Where each window was before WindowPlacer first moved it, so Restore can put it back. A run of placements
/// keeps the frame from before the first; a window moved by hand in between starts a new run from where the
/// person left it. It holds the last `capacity` windows and forgets the oldest.
public struct Restore<Window: Hashable> {
  private struct Entry {
    let window: Window
    let before: Box
    let placed: Box
  }

  public static var capacity: Int { 32 }

  private var entries: [Entry] = []

  public init() {}

  /// Notes that `window` went from `before` to `placed`.
  public mutating func placed(_ window: Window, from before: Box, to placed: Box) {
    let old = entries.firstIndex { $0.window == window }
    var origin = before
    if let old {
      if before.isClose(to: entries[old].placed, tolerance: Planner.tolerance) { origin = entries[old].before }
      entries.remove(at: old)
    }
    entries.append(Entry(window: window, before: origin, placed: placed))
    if entries.count > Self.capacity { entries.removeFirst() }
  }

  /// The frame `window` had before WindowPlacer moved it, and forgets it, or nil when it never moved it.
  public mutating func take(_ window: Window) -> Box? {
    guard let index = entries.firstIndex(where: { $0.window == window }) else { return nil }
    return entries.remove(at: index).before
  }
}

/// Where a window dragged to the edge of a display snaps to.
public enum Edges {
  /// How close to the edge of a display the pointer counts as at the edge.
  public static let edge = 4.0
  /// How far along an edge a corner reaches.
  public static let corner = 64.0

  /// The action for a pointer at `(x, y)` in Accessibility coordinates, and the display it is on.
  /// Left and right edges give halves, the top edge maximizes, and each corner gives a quarter.
  /// The bottom edge between its corners gives nothing, as macOS's own edge tiling does.
  public static func zone(x: Double, y: Double, in displays: [Display]) -> (action: Action, display: Display)? {
    guard let display = displays.first(where: { $0.frame.contains(x: x, y: y) })
      ?? displays.first(where: { $0.frame.contains(x: x - 1, y: y - 1) })
    else { return nil }
    let f = display.frame
    let onLeft = x <= f.x + edge, onRight = x >= f.maxX - edge
    let onTop = y <= f.y + edge, onBottom = y >= f.maxY - edge
    let nearLeft = x < f.x + corner, nearRight = x > f.maxX - corner
    let nearTop = y < f.y + corner, nearBottom = y > f.maxY - corner
    let action: Action?
    if onLeft {
      action = nearTop ? .topLeft : nearBottom ? .bottomLeft : .leftHalf
    } else if onRight {
      action = nearTop ? .topRight : nearBottom ? .bottomRight : .rightHalf
    } else if onTop {
      action = nearLeft ? .topLeft : nearRight ? .topRight : .maximize
    } else if onBottom {
      action = nearLeft ? .bottomLeft : nearRight ? .bottomRight : nil
    } else {
      action = nil
    }
    return action.map { ($0, display) }
  }
}
