// swift-tools-version: 5.9
// Swift Package Manager manifest for the sfmc_marketingcloudsdk Flutter plugin.
//
// Flutter discovers this file at ios/sfmc_marketingcloudsdk/Package.swift when Swift Package
// Manager is enabled (flutter config --enable-swift-package-manager). When SPM
// is disabled, Flutter falls back to ../sfmc_marketingcloudsdk.podspec, which compiles the same
// sources. Native SDKs use upToNextMinor (patch releases float), the same as the
// podspec's `~> X.Y.0`. Keep the dependencies here in sync with the podspec.
//
// Native reference (unified-sdk-ios/mce-sdk): the MarketingCloudSDK package declares SFMCSDK
// and AppGroupSDK itself (MarketingCloudSDKWrapper target), so they resolve transitively.
// Add sfmc-sdk-ios here only if this plugin starts importing SFMCSDK directly.

import PackageDescription

let package = Package(
    name: "sfmc_marketingcloudsdk",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "sfmc-marketingcloudsdk", targets: ["sfmc_marketingcloudsdk"])
    ],
    dependencies: [
        // imported by the plugin; brings SFMCSDK + AppGroupSDK
        .package(url: "https://github.com/salesforce-marketingcloud/MarketingCloudSDK-iOS", .upToNextMinor(from: "12.0.0")),
    ],
    targets: [
        .target(
            name: "sfmc_marketingcloudsdk",
            dependencies: [
                .product(name: "MarketingCloudSDK", package: "MarketingCloudSDK-iOS"),
            ],
            path: "Sources"
        )
    ]
)
