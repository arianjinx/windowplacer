import ApplicationServices
import PlacerCore

/// Moves another app's focused window. Every Accessibility call to that app happens here, on the actor's own
/// executor and never on the main thread, and each one gives up after `timeout` seconds. A hung app costs one
/// missed snap, never a frozen WindowPlacer. A snap is one pass: the size and the position are each written
/// once, in the order `Placement.order` picks, with no animation steps and no retry.
actor Placer {
  /// How long one Accessibility call may wait for the target app before it gives up.
  private nonisolated static let timeout: Float = 0.1

  private var planner = Planner()
  private var restore = Restore<AXUIElement>()

  init(cycles: Bool, gap: Double) {
    planner.cycles = cycles
    planner.gap = gap
  }

  func setCycles(_ on: Bool) { planner.cycles = on }

  func setGap(_ points: Double) { planner.gap = points }

  /// Places the focused window of `pid`, or says why it could not, such as no window, a full-screen window,
  /// an app that did not answer in time, an app macOS does not let WindowPlacer control, or one display only.
  func perform(_ action: Action, pid: pid_t, displays: [Display], host: Display? = nil) -> Miss? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, Self.timeout)
    var value: CFTypeRef?
    let found = AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value)
    guard found == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
      return Miss(accessibilityError: found.rawValue)
    }
    let window = unsafeDowncast(value, to: AXUIElement.self)
    AXUIElementSetMessagingTimeout(window, Self.timeout)
    guard let current = read(window) else { return .nothing }
    if action == .fullScreen {
      let set = AXUIElementSetAttributeValue(window, "AXFullScreen" as CFString, !current.fullScreen as CFBoolean)
      return set == .success ? nil : .nothing
    }
    guard !current.fullScreen, let target = target(action, pid: pid, window: window, current: current.box,
      displays: displays, host: host), write(target, from: current.box, to: window)
    else { return .nothing }
    let actual = read(window)?.box ?? target
    if actual != current.box { planner.settle(actual) }
    if action != .restore { restore.placed(window, from: current.box, to: actual) }
    return nil
  }

  /// Where `action` puts the window: the planner's frame, or for Restore the frame from before WindowPlacer
  /// first moved it.
  private func target(
    _ action: Action, pid: pid_t, window: AXUIElement, current: Box, displays: [Display], host: Display?
  ) -> Box? {
    guard action == .restore else {
      return planner.plan(action, pid: pid, window: current, displays: displays, host: host)
    }
    _ = planner.plan(action, pid: pid, window: current, displays: displays, host: host)
    return restore.take(window)
  }

  /// The window's frame and whether it is full screen, from one Accessibility call.
  private func read(_ window: AXUIElement) -> (box: Box, fullScreen: Bool)? {
    let names = [kAXPositionAttribute as CFString, kAXSizeAttribute as CFString, "AXFullScreen" as CFString]
    var raw: CFArray?
    guard AXUIElementCopyMultipleAttributeValues(window, names as CFArray, [], &raw) == .success,
      let values = raw as? [AnyObject], values.count == 3,
      let origin = point(values[0]), let extent = size(values[1])
    else { return nil }
    let box = Box(x: origin.x, y: origin.y, width: extent.width, height: extent.height)
    return (box, (values[2] as? Bool) == true)
  }

  /// Writes the size and the position once each. Succeeds when either took, so a window that cannot be resized
  /// still moves.
  private func write(_ target: Box, from current: Box, to window: AXUIElement) -> Bool {
    var origin = CGPoint(x: target.x, y: target.y)
    var extent = CGSize(width: target.width, height: target.height)
    guard let position = AXValueCreate(.cgPoint, &origin), let dimensions = AXValueCreate(.cgSize, &extent) else {
      return false
    }
    func setPosition() -> Bool {
      AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position) == .success
    }
    func setSize() -> Bool {
      AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, dimensions) == .success
    }
    switch Placement.order(from: current, to: target) {
    case .sizeFirst:
      let sized = setSize()
      return setPosition() || sized
    case .positionFirst:
      let moved = setPosition()
      return setSize() || moved
    }
  }

  private func point(_ object: AnyObject) -> CGPoint? {
    guard CFGetTypeID(object) == AXValueGetTypeID() else { return nil }
    var result = CGPoint.zero
    return AXValueGetValue(unsafeDowncast(object, to: AXValue.self), .cgPoint, &result) ? result : nil
  }

  private func size(_ object: AnyObject) -> CGSize? {
    guard CFGetTypeID(object) == AXValueGetTypeID() else { return nil }
    var result = CGSize.zero
    return AXValueGetValue(unsafeDowncast(object, to: AXValue.self), .cgSize, &result) ? result : nil
  }
}
