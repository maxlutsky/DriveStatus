// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "DriveHealthKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DriveHealthKit", targets: ["DriveHealthKit"])
    ],
    targets: [
        // Private C shim exposing the IOKit NVMe SMART plug-in headers, which are
        // shipped in the macOS SDK but excluded from the IOKit module map.
        // Deliberately not a product: it must stay unreachable from the app.
        .target(name: "CNVMeSMART"),
        .target(
            name: "DriveHealthKit",
            dependencies: ["CNVMeSMART"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "DriveHealthKitTests", dependencies: ["DriveHealthKit"])
    ]
)
