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

  init(cycles: Bool) { planner.cycles = cycles }

  func setCycles(_ on: Bool) { planner.cycles = on }

  /// Places the focused window of `pid`. Returns false when it could not, such as no window, a full-screen
  /// window, an app that did not answer in time, or a next display with only one display.
  func perform(_ action: Action, pid: pid_t, displays: [Display], host: Display? = nil) -> Bool {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, Self.timeout)
    guard let window = focusedWindow(of: app) else { return false }
    AXUIElementSetMessagingTimeout(window, Self.timeout)
    guard let current = read(window), !current.fullScreen,
      let target = planner.plan(action, pid: pid, window: current.box, displays: displays, host: host),
      write(target, from: current.box, to: window)
    else { return false }
    if let actual = read(window), actual.box != current.box { planner.settle(actual.box) }
    return true
  }

  private func focusedWindow(of app: AXUIElement) -> AXUIElement? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &value) == .success,
      let value, CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    return unsafeDowncast(value, to: AXUIElement.self)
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
