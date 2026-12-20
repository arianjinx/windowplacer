import Foundation

/// The name of the System Settings › Privacy & Security list that holds the Accessibility permission, as
/// the running macOS shows it in the person's language. macOS 27.0 to 27.2 call it Device Control and Data
/// Access; 27.3 calls it System & App Protection Override and gives the Accessibility name to a new list
/// for assistive apps only. The link anchor and the permission behind it never changed. Every text that
/// sends the person to that list takes its name from here.
public func accessibilityListName(macOS version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
  switch (version.majorVersion, version.minorVersion) {
  case let (major, minor) where major > 27 || (major == 27 && minor >= 3): localized("System & App Protection Override")
  case (27, _): localized("Device Control and Data Access")
  default: localized("Accessibility")
  }
}
