// swift-tools-version:5.9
// Binary distribution of the PulseMonitoring iOS SDK 0.1.10. The XCFramework is attached to the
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
            url: "https://github.com/mhmadidris/pulse-monitoring-ios/releases/download/0.1.10/PulseMonitoring-0.1.10.xcframework.zip",
            checksum: "7a96d2a7b162c552a8d5592d9a88acc44e6e3b63992a503c68bbf10f4b369286"
        ),
    ]
)
