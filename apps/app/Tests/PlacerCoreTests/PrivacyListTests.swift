import PlacerCore
import Testing

@Test(arguments: [(13, "Accessibility"), (26, "Accessibility"), (27, "Device Control and Data Access"), (28, "Device Control and Data Access")])
func `the Accessibility list takes the name its macOS shows`(major: Int, name: String) {
  #expect(accessibilityListName(macOSMajor: major) == name)
}
