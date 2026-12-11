// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_mobileappmessaging Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_mobileappmessaging/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_mobileappmessaging.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.
//
// Native reference (unified-sdk-ios/mam-core-module): the MobileAppMessagingSDK package declares
// SFMCSDK and AppGroupSDK itself (MobileAppMessagingSDKWrapper target), so they resolve
// transitively. Add sfmc-sdk-ios here only if this plugin starts importing SFMCSDK directly.

import PackageDescription

let package = Package(
    name: "sfmc_mobileappmessaging",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-mobileappmessaging", targets: ["sfmc_mobileappmessaging"])
    ],
    dependencies: [
        // imported by the plugin; brings SFMCSDK + AppGroupSDK
        .package(url: "https://github.com/salesforce-marketingcloud/mam-core-sdk-ios", .upToNextMinor(from: "3.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_mobileappmessaging",
            dependencies: [
                .product(name: "MobileAppMessagingSDK", package: "mam-core-sdk-ios"),
            ],
            path: "Sources"
        )
    ]
)
