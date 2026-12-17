import AppKit
import Carbon.HIToolbox
import PlacerCore

/// An accessory app has no main menu, so nothing maps Escape or ⌘W to Close unless the window does.
final class ClosableWindow: NSWindow {
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let commandW = flags == .command && event.charactersIgnoringModifiers == "w"
    let escape = flags.isEmpty && Int(event.keyCode) == kVK_Escape
    guard commandW || escape else { return super.performKeyEquivalent(with: event) }
    performClose(nil)
    return true
  }
}

/// Built on first open only, so an app that is never configured never pays for it.
final class SettingsWindow: NSObject, NSWindowDelegate {
  private static let controlWidth: CGFloat = 170
  private static let contentWidth: CGFloat = 392

  private let window: NSWindow
  private unowned let controller: Controller
  private var recorders: [Action: NSButton] = [:]
  private var clears: [Action: NSButton] = [:]
  private var recording: (action: Action, monitor: Any)?
  private let warning = NSTextField(wrappingLabelWithString: "")
  private let cycles = NSButton(checkboxWithTitle: localized("Cycle sizes on repeat"), target: nil, action: nil)
  private let dragSnap = NSButton(
    checkboxWithTitle: localized("Snap windows dragged to a screen edge"), target: nil, action: nil)

  init(controller: Controller) {
    self.controller = controller
    window = ClosableWindow(
      contentRect: NSRect(x: 0, y: 0, width: 440, height: 600), styleMask: [.titled, .closable],
      backing: .buffered, defer: true)
    super.init()
    window.title = localized("WindowPlacer Settings")
    window.isReleasedWhenClosed = false
    window.delegate = self
    cycles.target = self
    cycles.action = #selector(cyclesChanged(_:))
    dragSnap.target = self
    dragSnap.action = #selector(dragSnapChanged(_:))
    warning.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    warning.textColor = .systemOrange
    warning.preferredMaxLayoutWidth = Self.contentWidth
    warning.isHidden = true

    let grid = NSGridView()
    for action in Action.groups.joined() { grid.addRow(with: recorderRow(for: action)) }
    grid.column(at: 0).xPlacement = .trailing
    grid.rowAlignment = .firstBaseline
    grid.rowSpacing = 8
    grid.columnSpacing = 8

    let separator = NSBox()
    separator.boxType = .separator
    let reset = NSButton(title: localized("Reset to Defaults…"), target: self, action: #selector(confirmReset))
    let content = NSStackView(views: [
      cycles, hint(localized("Press a half shortcut again to step half, third and two thirds.")),
      dragSnap, hint(localized("Drag a window to an edge or corner to snap it. Needs Accessibility access.")),
      grid, warning, separator, reset, Signature.shared.creditButton(),
    ])
    content.orientation = .vertical
    content.alignment = .leading
    content.spacing = 8
    content.setCustomSpacing(16, after: content.views[1])
    content.setCustomSpacing(20, after: content.views[3])
    content.setCustomSpacing(20, after: grid)
    content.setCustomSpacing(12, after: separator)
    content.setCustomSpacing(8, after: reset)
    content.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 20, right: 24)
    separator.widthAnchor.constraint(equalToConstant: Self.contentWidth).isActive = true
    window.contentView = content
    window.autorecalculatesKeyViewLoop = true
    refreshControls()
    window.setContentSize(content.fittingSize)
    window.center()
    window.setFrameAutosaveName("Settings")
    fitToContent(animate: false)
  }

  func show() {
    NSApp.activate()
    refreshControls()
    window.makeKeyAndOrderFront(nil)
    window.orderFrontRegardless()
  }

  func windowWillClose(_ notification: Notification) { stopRecording() }

  func windowDidResignKey(_ notification: Notification) { stopRecording() }

  @objc private func cyclesChanged(_ sender: NSButton) { controller.setCycles(sender.state == .on) }

  @objc private func dragSnapChanged(_ sender: NSButton) {
    let on = sender.state == .on
    guard on, EdgeTiling.isOn else {
      controller.setDragSnap(on)
      return
    }
    let alert = NSAlert()
    alert.messageText = localized("Turn off macOS edge tiling?")
    alert.informativeText = localized("macOS also tiles windows dragged to a screen edge, so both would act. WindowPlacer can turn macOS's edge tiling off for you.")
    alert.addButton(withTitle: localized("Turn Off"))
    alert.addButton(withTitle: localized("Keep On"))
    alert.beginSheetModal(for: window) { [unowned self] response in
      if response == .alertFirstButtonReturn { EdgeTiling.turnOff() }
      controller.setDragSnap(true)
    }
  }

  @objc private func clear(_ sender: NSButton) {
    stopRecording()
    showWarning(nil)
    controller.setHotkey(nil, for: Action.allCases[sender.tag])
    refreshLabels()
  }

  /// A click on the recorder that is listening cancels it. Global hotkeys would swallow the combination
  /// being typed, so they are off while recording.
  @objc private func record(_ sender: NSButton) {
    let action = Action.allCases[sender.tag]
    let wasRecording = recording?.action == action
    stopRecording()
    showWarning(nil)
    guard !wasRecording else { return }
    controller.setRecording(true)
    sender.state = .on
    sender.title = localized("Type Shortcut…")
    let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [unowned self] event in
      handle(event, for: action)
    }
    recording = monitor.map { (action, $0) }
  }

  private func handle(_ event: NSEvent, for action: Action) -> NSEvent? {
    guard !event.isARepeat else { return nil }
    let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
    switch (Int(event.keyCode), flags.isEmpty) {
    case (kVK_Escape, true):
      stopRecording()
    case (kVK_Tab, _):
      stopRecording()
      return event
    case (kVK_Delete, true), (kVK_ForwardDelete, true):
      controller.setHotkey(nil, for: action)
      stopRecording()
    default:
      guard let key = Hotkey(event: event) else {
        showWarning(localized("Use ⌘, ⌥ or ⌃ in the shortcut."))
        NSSound.beep()
        return nil
      }
      if let held = controller.record(key, for: action) {
        showWarning(held.message)
        NSSound.beep()
      } else {
        showWarning(nil)
        stopRecording()
      }
    }
    return nil
  }

  private func stopRecording() {
    guard let recording else { return }
    NSEvent.removeMonitor(recording.monitor)
    self.recording = nil
    controller.setRecording(false)
    refreshLabels()
  }

  @objc private func confirmReset() {
    stopRecording()
    Self.resetAlert().beginSheetModal(for: window) { [unowned self] response in
      guard response == .alertFirstButtonReturn else { return }
      controller.resetToDefaults()
      showWarning(nil)
      refreshControls()
    }
  }

  static func resetAlert() -> NSAlert {
    let alert = NSAlert()
    alert.messageText = localized("Reset WindowPlacer to its defaults?")
    alert.informativeText = localized("Shortcuts and options return to their defaults. Start at Login and the icon's place in the menu bar don't change.")
    alert.addButton(withTitle: localized("Reset")).hasDestructiveAction = true
    alert.addButton(withTitle: localized("Cancel"))
    return alert
  }

  private func refreshControls() {
    cycles.state = Store.cycles ? .on : .off
    dragSnap.state = Store.dragSnap ? .on : .off
    refreshLabels()
  }

  private func refreshLabels() {
    let keys = Store.hotkeys()
    for (action, button) in recorders {
      button.state = .off
      clears[action]?.isHidden = keys[action] == nil
      if let key = keys[action] {
        button.title = key.label
      } else {
        let center = NSMutableParagraphStyle()
        center.alignment = .center
        button.attributedTitle = NSAttributedString(
          string: localized("Record Shortcut"),
          attributes: [
            .foregroundColor: NSColor.secondaryLabelColor, .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
            .paragraphStyle: center,
          ])
      }
    }
  }

  private func showWarning(_ text: String?) {
    warning.stringValue = text ?? ""
    warning.isHidden = text == nil
    if let text {
      NSAccessibility.post(
        element: warning, notification: .announcementRequested,
        userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
    fitToContent(animate: window.isVisible)
  }

  /// Resizes to the content with the title bar held still, so controls never jump under the pointer.
  private func fitToContent(animate: Bool) {
    guard let size = window.contentView?.fittingSize else { return }
    var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
    frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
    window.setFrame(frame, display: true, animate: animate)
  }

  private func recorderRow(for action: Action) -> [NSView] {
    let tag = Action.allCases.firstIndex(of: action) ?? 0
    let button = NSButton(title: "", target: self, action: #selector(record(_:)))
    button.setButtonType(.pushOnPushOff)
    button.tag = tag
    button.widthAnchor.constraint(equalToConstant: Self.controlWidth).isActive = true
    let clear = NSButton(image: Glyph.close.image(16, filled: true), target: self, action: #selector(clear(_:)))
    clear.isBordered = false
    clear.contentTintColor = .tertiaryLabelColor
    clear.tag = tag
    clear.setAccessibilityLabel(String(format: localized("Clear the %@ shortcut"), action.title))
    for size in [clear.widthAnchor, clear.heightAnchor] { size.constraint(equalToConstant: 20).isActive = true }
    recorders[action] = button
    clears[action] = clear
    let label = NSTextField(labelWithString: String(format: localized("%@:"), action.title))
    button.setAccessibilityTitleUIElement(label)
    let controls = NSStackView(views: [button, clear])
    controls.spacing = 4
    return [label, controls]
  }

  /// One short secondary line under the control above it, for an option whose title does not say its effect.
  private func hint(_ text: String) -> NSTextField {
    let field = NSTextField(wrappingLabelWithString: text)
    field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    field.textColor = .secondaryLabelColor
    field.preferredMaxLayoutWidth = Self.contentWidth - 18
    return field
  }
}
