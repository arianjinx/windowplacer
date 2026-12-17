// swift-tools-version: 6.2
import PackageDescription

let approachableConcurrency: [SwiftSetting] = [
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
]

var targets: [Target] = [
  .target(name: "PlacerCore", swiftSettings: approachableConcurrency),
  .testTarget(name: "PlacerCoreTests", dependencies: ["PlacerCore"], swiftSettings: approachableConcurrency),
]
#if os(macOS)
targets.append(
  .executableTarget(
    name: "WindowPlacer",
    dependencies: ["PlacerCore"],
    swiftSettings: approachableConcurrency + [.defaultIsolation(MainActor.self)]))
#endif

let package = Package(
  name: "WindowPlacer",
  platforms: [.macOS(.v13)],
  targets: targets
)
