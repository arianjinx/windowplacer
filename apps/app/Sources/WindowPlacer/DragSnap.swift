import AppKit
import ApplicationServices
import PlacerCore

/// Snaps a window that is dragged to a screen edge. While the option is off, none of this exists: no observer,
/// no event monitor, no window. While it is on, the only standing cost is one Accessibility observer on the
/// frontmost app, which sleeps until that app moves a window. A mouse monitor and the preview window exist
/// only from the moment a window starts moving with the button down until the button comes up.
final class DragSnap {
  private let placer: Placer
  private let observer = MoveObserver()
  private var isOn = false
  private var activation: NSObjectProtocol?
  private var launch: NSObjectProtocol?
  private var monitor: Any?
  private var preview: NSWindow?
  private var zone: (action: Action, display: Display)?
  private var displays: [Display] = []
  private var dragged: pid_t = 0

  init(placer: Placer) { self.placer = placer }

  func setOn(_ on: Bool) {
    guard on != isOn else { return }
    isOn = on
    if on { start() } else { stop() }
  }

  /// Called on the main thread by the observer each time the watched app moves a window.
  func windowMoved() {
    guard isOn, monitor == nil, NSEvent.pressedMouseButtons & 1 != 0,
      let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
    else { return }
    dragged = pid
    displays = Screens.displays()
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [unowned self] event in
      let released = event.type == .leftMouseUp
      MainActor.assumeIsolated {
        track()
        if released { finish() }
      }
    }
  }

  /// An app that is still launching when it comes to the front can refuse the observer, so the app is watched
  /// again once it finishes launching. Both are app events, so an idle Mac wakes nothing here.
  private func start() {
    let center = NSWorkspace.shared.notificationCenter
    activation = center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) {
      [unowned self] note in
      let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
      let pid = app?.processIdentifier
      MainActor.assumeIsolated { watch(pid) }
    }
    launch = center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) {
      [unowned self] note in
      let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
      let pid = app?.processIdentifier
      MainActor.assumeIsolated {
        if let pid, pid == NSWorkspace.shared.frontmostApplication?.processIdentifier { watch(pid) }
      }
    }
    watch(NSWorkspace.shared.frontmostApplication?.processIdentifier)
  }

  private func stop() {
    for event in [activation, launch].compactMap({ $0 }) { NSWorkspace.shared.notificationCenter.removeObserver(event) }
    activation = nil
    launch = nil
    stopTracking()
    Task { await observer.stop() }
  }

  private func watch(_ pid: pid_t?) {
    guard let pid, pid != ProcessInfo.processInfo.processIdentifier else {
      Task { await observer.stop() }
      return
    }
    let context = UInt(bitPattern: Unmanaged.passUnretained(self).toOpaque())
    Task { await observer.watch(pid: pid, context: context) }
  }

  private func track() {
    guard let pointer = Screens.pointer() else { return }
    setZone(Edges.zone(x: pointer.x, y: pointer.y, in: displays))
  }

  private func setZone(_ next: (action: Action, display: Display)?) {
    guard next?.action != zone?.action || next?.display != zone?.display else { return }
    zone = next
    guard let next, let frame = Placement.steps(next.action, in: next.display.visible).first else {
      hidePreview()
      return
    }
    showPreview(Screens.rect(frame))
  }

  private func finish() {
    let chosen = zone
    let pid = dragged
    let layout = displays
    stopTracking()
    guard let chosen else { return }
    Task { _ = await placer.perform(chosen.action, pid: pid, displays: layout, host: chosen.display) }
  }

  private func stopTracking() {
    if let monitor { NSEvent.removeMonitor(monitor) }
    monitor = nil
    zone = nil
    hidePreview()
  }

  private func showPreview(_ rect: NSRect) {
    if let preview {
      preview.setFrame(rect, display: true)
      return
    }
    let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.level = .floating
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    let tint = NSView(frame: NSRect(origin: .zero, size: rect.size))
    tint.autoresizingMask = [.width, .height]
    tint.wantsLayer = true
    tint.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.2).cgColor
    tint.layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.6).cgColor
    tint.layer?.borderWidth = 2
    tint.layer?.cornerRadius = 10
    window.contentView = tint
    window.orderFrontRegardless()
    preview = window
  }

  private func hidePreview() {
    preview?.orderOut(nil)
    preview = nil
  }
}

/// Holds the one Accessibility observer, off the main thread. It tells `DragSnap` on the main run loop each
/// time the watched app moves a window, and does nothing else.
actor MoveObserver {
  private var observer: AXObserver?

  func watch(pid: pid_t, context: UInt) {
    stop()
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.1)
    var created: AXObserver?
    guard AXObserverCreate(pid, axWindowMoved, &created) == .success, let created else { return }
    let refcon = UnsafeMutableRawPointer(bitPattern: context)
    guard AXObserverAddNotification(created, app, kAXWindowMovedNotification as CFString, refcon) == .success else {
      return
    }
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
    CFRunLoopWakeUp(CFRunLoopGetMain())
    observer = created
  }

  func stop() {
    guard let observer else { return }
    CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    self.observer = nil
  }
}

/// The observer's run loop source sits on the main run loop, so this runs on the main thread.
private nonisolated func axWindowMoved(
  _: AXObserver, _: AXUIElement, _: CFString, _ context: UnsafeMutableRawPointer?
) {
  guard let context else { return }
  let snap = Unmanaged<DragSnap>.fromOpaque(context).takeUnretainedValue()
  MainActor.assumeIsolated { snap.windowMoved() }
}
