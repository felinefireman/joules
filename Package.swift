// swift-tools-version:5.10
import PackageDescription

let package = Package(
  name: "Joules",
  platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(name: "Joules", path: "Sources/Joules")
  ]
)
