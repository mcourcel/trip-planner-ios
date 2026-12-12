// swift-tools-version:5.9
// Only for testing the packing list logic with `swift test`; the app itself is built from project.yml.
import PackageDescription

let package = Package(
    name: "TripLogic",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(name: "TripLogic", path: "TripPlanner/Logic"),
        .testTarget(name: "LogicTests", dependencies: ["TripLogic"], path: "Tests/LogicTests"),
    ]
)
