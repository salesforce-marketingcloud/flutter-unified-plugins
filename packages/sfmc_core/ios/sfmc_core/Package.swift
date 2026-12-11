// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_core Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_core/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_core.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.
//
// Native reference (unified-sdk-ios): sfmc-sdk is the foundation module and has no
// dependencies of its own.

import PackageDescription

let package = Package(
    name: "sfmc_core",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-core", targets: ["sfmc_core"])
    ],
    dependencies: [
        // imported by the plugin (SFMCSdk API)
        .package(url: "https://github.com/salesforce-marketingcloud/sfmc-sdk-ios", .upToNextMinor(from: "5.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_core",
            dependencies: [
                .product(name: "SFMCSDK", package: "sfmc-sdk-ios"),
            ],
            path: "Sources"
        )
    ]
)
