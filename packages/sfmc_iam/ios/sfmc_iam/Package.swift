// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_iam Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_iam/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_iam.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.

import PackageDescription

let package = Package(
    name: "sfmc_iam",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-iam", targets: ["sfmc_iam"])
    ],
    dependencies: [
        // imported by the plugin
        .package(url: "https://github.com/salesforce-marketingcloud/iam-feature-sdk-ios", .upToNextMinor(from: "2.0.0")),
        // imported by the plugin
        .package(url: "https://github.com/salesforce-marketingcloud/sfmc-sdk-ios", .upToNextMinor(from: "5.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_iam",
            dependencies: [
                .product(name: "InAppMessagingFeatureSDK", package: "iam-feature-sdk-ios"),
                .product(name: "SFMCSDK", package: "sfmc-sdk-ios"),
            ],
            path: "Sources"
        )
    ]
)
