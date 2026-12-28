// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TypoKit",
  defaultLocalization: "en",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "TypoKit", targets: ["TypoKit"]),
  ],
  targets: [
    .target(name: "TypoKit"),
    .testTarget(name: "TypoKitTests", dependencies: ["TypoKit"]),
  ]
)
