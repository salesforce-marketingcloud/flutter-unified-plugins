// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_inbox Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_inbox/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_inbox.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.
//
// AppGroupSDK (linked by InboxFeatureSDK, not declared by it) is not declared here, matching
// the podspec: apps always include sfmc_marketingcloudsdk or sfmc_mobileappmessaging,
// whose native SDKs bring it in.

import PackageDescription

let package = Package(
    name: "sfmc_inbox",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-inbox", targets: ["sfmc_inbox"])
    ],
    dependencies: [
        // imported by the plugin
        .package(url: "https://github.com/salesforce-marketingcloud/inbox-feature-sdk-ios", .upToNextMinor(from: "1.0.0")),
        // imported by the plugin
        .package(url: "https://github.com/salesforce-marketingcloud/sfmc-sdk-ios", .upToNextMinor(from: "5.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_inbox",
            dependencies: [
                .product(name: "InboxFeatureSDK", package: "inbox-feature-sdk-ios"),
                .product(name: "SFMCSDK", package: "sfmc-sdk-ios"),
            ],
            path: "Sources"
        )
    ]
)
