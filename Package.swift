// swift-tools-version:5.9
// Binary distribution of the PulseMonitoring iOS SDK 0.1.9. The XCFramework is attached to the
// GitHub release of this tag; Swift Package Manager verifies the checksum below.
import PackageDescription

let package = Package(
    name: "PulseMonitoring",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "PulseMonitoring", targets: ["PulseMonitoring"]),
    ],
    targets: [
        .binaryTarget(
            name: "PulseMonitoring",
            url: "https://github.com/mhmadidris/pulse-monitoring-ios/releases/download/0.1.9/PulseMonitoring-0.1.9.xcframework.zip",
            checksum: "0c626f7c2b4b6bcf02c0e7b89899c9040e2bc29a91f0d409794c403bfa6b3676"
        ),
    ]
)
