// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "NetMounter",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "NetMounter",
            targets: ["NetMounter"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0"),
    ],
    targets: [
        // Official static SDKs: pin the artifact and checksum without downloading unused variants.
        .binaryTarget(
            name: "Sentry",
            url: "https://github.com/getsentry/sentry-cocoa/releases/download/9.31.0/Sentry.xcframework.zip",
            checksum: "86dde13e6145ea3049ee2eb0b07ccb66e137a4d3af0d0dfe0b9d895f80b43237"
        ),
        // Sparkle 2.8.1 SPM distribution: an xcframework with arm64 + x86_64 macOS slices,
        // pulled straight from the official GitHub release. No git clone of the full repo.
        .binaryTarget(
            name: "Sparkle",
            url: "https://github.com/sparkle-project/Sparkle/releases/download/2.8.1/Sparkle-for-Swift-Package-Manager.zip",
            checksum: "995f913935fe903d50b3be5344fc52a638f56b39ef7984bf7a44244786d28638"
        ),
        // Targets are the basic building blocks of a package. A target can define a module or a test suite.
        // Targets can depend on other targets in this package, and on products in packages this package depends on.
        .executableTarget(
            name: "NetMounter",
            dependencies: [
                .product(name: "Logging", package: "swift-log"),
                "Sparkle",
                "Sentry",
            ],
            path: "Sources/NetMounter",
            resources: [
                .process("Resources")
            ],
            // Embed @rpath/Sparkle.framework by exposing Contents/Frameworks at runtime.
            // package_app.sh copies the framework into the bundle; this rpath lets
            // dyld resolve it from inside Contents/MacOS/.
            linkerSettings: [
                .linkedLibrary("c++"),
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path/../Frameworks"]),
            ]),
        .testTarget(
            name: "NetMounterTests",
            dependencies: ["NetMounter"],
            path: "Tests/NetMounterTests"),
    ]
)
