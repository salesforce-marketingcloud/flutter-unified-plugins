// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_push Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_push/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_push.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.
//
// AppGroupSDK (linked by PushFeatureSDK, not declared by it) is not declared here, matching
// the podspec: apps always include sfmc_marketingcloudsdk or sfmc_mobileappmessaging,
// whose native SDKs bring it in.

import PackageDescription

let package = Package(
    name: "sfmc_push",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-push", targets: ["sfmc_push"])
    ],
    dependencies: [
        // imported by the plugin
        .package(url: "https://github.com/salesforce-marketingcloud/push-feature-sdk-ios", .upToNextMinor(from: "3.0.0")),
        // declared by the podspec as well
        .package(url: "https://github.com/salesforce-marketingcloud/sfmc-sdk-ios", .upToNextMinor(from: "5.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_push",
            dependencies: [
                .product(name: "PushFeatureSDK", package: "push-feature-sdk-ios"),
                .product(name: "SFMCSDK", package: "sfmc-sdk-ios"),
            ],
            path: "Sources"
        )
    ]
)
