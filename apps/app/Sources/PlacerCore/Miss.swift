import Foundation

/// Why a shortcut or a drag placed no window. Only `refused` asks the person to act: since macOS 27.3 they can let
/// WindowPlacer control chosen apps only, and a refused app needs their yes, while a slow app needs nothing.
public enum Miss: Equatable, Sendable {
  /// Nothing to place, such as no focused window, a full-screen window, or a next display with one display.
  case nothing
  /// The app did not answer within the timeout.
  case noAnswer
  /// macOS refused to let WindowPlacer control the app.
  case refused

  /// `kAXErrorAPIDisabled` is the refusal; `kAXErrorCannotComplete` is what a call that timed out returns.
  public init(accessibilityError code: Int32) {
    switch code {
    case -25211: self = .refused
    case -25204: self = .noAnswer
    default: self = .nothing
    }
  }
}
