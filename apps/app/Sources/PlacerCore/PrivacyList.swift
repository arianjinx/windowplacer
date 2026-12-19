import Foundation

/// The name of the System Settings › Privacy & Security list that holds the Accessibility permission, as
/// the running macOS shows it in the person's language. macOS 27 renamed the list to Device Control and
/// Data Access; its link anchor and the permission behind it stayed the same. Every text that sends the
/// person to that list takes its name from here.
public func accessibilityListName(macOSMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) -> String {
  macOSMajor >= 27 ? localized("Device Control and Data Access") : localized("Accessibility")
}
