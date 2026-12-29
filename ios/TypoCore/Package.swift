// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "TypoCore",
  defaultLocalization: "en",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "TypoCore", targets: ["TypoCore"]),
  ],
  targets: [
    .target(name: "TypoCore"),
    .testTarget(name: "TypoCoreTests", dependencies: ["TypoCore"]),
  ]
)
