# Salesforce Unified Flutter Plugin

Unified Flutter plugins for the **Salesforce Marketing Cloud SDK** — a Melos workspace monorepo that wraps the native Android and iOS libraries behind a single, modular Dart surface using Flutter's platform channels.

## Why

Historically, integrating Marketing Cloud features into a Flutter app required a single monolithic plugin covering the entire SDK surface. This monorepo splits the functionality into focused packages — pick the product package you need and add only the optional feature packages (`push`, `iam`, `inbox`) you actually use.

## Packages

| Package | Description |
|---|---|
| [`sfmc_core`](./packages/sfmc_core) | Foundation: identity, custom attributes, structured events, logging |
| [`sfmc_push`](./packages/sfmc_push) | Push registration & notifications |
| [`sfmc_iam`](./packages/sfmc_iam) | In-App Messaging lifecycle events, display control & programmatic display |
| [`sfmc_inbox`](./packages/sfmc_inbox) | Inbox Feature: inbox messages, read/deleted state, message events |
| [`sfmc_marketingcloudsdk`](./packages/sfmc_marketingcloudsdk) | MarketingCloud Engagement: tags, attributes, analytics, registration, location & proximity |
| [`sfmc_mobileappmessaging`](./packages/sfmc_mobileappmessaging) | MobileAppMessaging: analytics, registration |

`sfmc_marketingcloudsdk` and `sfmc_mobileappmessaging` are **product** packages — each transitively depends on `sfmc_core`, so adding a product package resolves the foundation module automatically. `sfmc_push`, `sfmc_iam` and `sfmc_inbox` are independent, opt-in feature packages: add them explicitly to your `pubspec.yaml` if you need push, in-app messaging or inbox.

For SDK v12 inbox upgrades, see the [1.x inbox migration guide](packages/sfmc_marketingcloudsdk/README.md#migrating-inbox-from-1x).
Listener ownership and [native payload differences](packages/sfmc_inbox/README.md#platform-differences)
are documented in the inbox package. See [testing and coverage](CONTRIBUTING.md#testing-and-coverage)
for local commands, report scope, and the deferred CI work.

## Architecture

- **Flutter >=3.3.0** with **Dart >=3.0.6**.
- **Melos workspace** — each package is independently versioned and publishable; the example app consumes packages via path dependencies.
- **`requestSdk()` pattern** — every package exposes a static `requestSdk()` that lazily initializes the native SDK. Subsequent calls are no-ops.
- **Event streams** — modules expose Dart `Stream`s via `EventChannel` for streaming events (push token refresh, registration changes, inbox updates).
- **Platform channels** — each package registers its own `MethodChannel` (`sfmc/sfmc_core`, `sfmc/push`, `sfmc/iam`, `sfmc/inbox`, `sfmc/marketingcloudsdk`, `sfmc/mobileappmessaging`).

```
packages/
├── sfmc_core/                        # foundation: identity, events, logging
├── sfmc_push/                        # push tokens & enable/disable
├── sfmc_iam/                         # in-app messaging
├── sfmc_inbox/                       # inbox feature
├── sfmc_marketingcloudsdk/           # product: engagement (depends on core)
└── sfmc_mobileappmessaging/          # product: MAM (depends on core)
example/                              # Flutter demo app (Android + iOS)
```

## Installation

```bash
flutter pub add sfmc_marketingcloudsdk
# or
flutter pub add sfmc_mobileappmessaging

# add the optional feature packages you need
flutter pub add sfmc_push
flutter pub add sfmc_iam
flutter pub add sfmc_inbox
```

> Installing a product package (`sfmc_marketingcloudsdk` or `sfmc_mobileappmessaging`) auto-resolves `sfmc_core`. `sfmc_push`, `sfmc_iam` and `sfmc_inbox` are opt-in — add them explicitly if you need push, in-app messaging or inbox.

### Android Setup

1. **Add the Marketing Cloud SDK Maven repository** to your project-level `android/build.gradle`:
   ```groovy
   allprojects {
       repositories {
           maven { url "https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/repository" }
       }
   }
   ```
2. **Provide Firebase Cloud Messaging credentials** — place your `google-services.json` in `android/app/` and apply the Google Services plugin.
3. **Provide a Firebase BOM.** The Marketing Cloud SDK declares `firebase-messaging` without a version, expecting the consuming app to pin one via a BOM. Add it to your app and inject it into the SFMC plugin subprojects:
   ```groovy
   // android/app/build.gradle
   dependencies {
       implementation platform("com.google.firebase:firebase-bom:33.0.0")
       implementation "com.google.firebase:firebase-messaging"
   }

   // android/build.gradle (project-level)
   subprojects { sub ->
       if (sub.name.startsWith('sfmc_')) {
           sub.afterEvaluate {
               sub.dependencies {
                   implementation platform("com.google.firebase:firebase-bom:33.0.0")
               }
           }
       }
   }
   ```
   See [`example/android/`](./example/android) for a working reference (the BOM version is centralized in `gradle.properties`).
4. **Configure the SDK** in your `MainApplication.kt` using the multi-module `ConfigBuilder` pattern. See [Initialize the SDK](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/android-sdk-integration.html#initialize-the-sdk).

For full setup instructions, see the [Android SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/android-sdk-integration.html).

### iOS Setup

1. **Run `flutter pub get`** from the project root first — this generates `.flutter-plugins` and `.flutter-plugins-dependencies` which CocoaPods needs to resolve plugin symlinks.
2. **Install CocoaPods dependencies** — the v12 pods are published to the Salesforce Marketing Cloud specs repo, so add both sources to the top of `ios/Podfile`, then run `cd ios && pod install`:

   ```ruby
   source 'https://cdn.cocoapods.org/'
   source 'https://github.com/salesforce-marketingcloud/cocoapods-specs.git'
   ```
3. **Configure APNs** — set up an Authentication Key (`.p8`) or Certificate (`.p12`) in your Apple Developer account and upload to MobilePush Administration.
4. **Configure the SDK** in your `AppDelegate.swift` using the multi-module `ConfigBuilder` pattern. See [Configure the SDK](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/ios-sdk-integration.html#configure-the-sdk). If you are starting from the [`example/ios/Runner/AppDelegate.swift`](./example/ios/Runner/AppDelegate.swift) template, replace the `YOUR_*` placeholder credentials (`appID`, `accessToken`, `appEndpointURL`, `mid`, and the MAM equivalents) with your Marketing Cloud values before running the app.
5. **Enable push notifications** in Xcode: Push Notifications and Background Modes (Remote Notifications) capabilities.

For full setup instructions, see the [iOS SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/ios-sdk-integration.html).

### iOS via Swift Package Manager

Every `sfmc_*` plugin ships both a CocoaPods podspec and a Swift Package Manager
manifest (`packages/<pkg>/ios/<pkg>/Package.swift`). Flutter picks one per build:

- **SPM enabled** — Flutter adds the plugins to the generated
  `FlutterGeneratedPluginSwiftPackage` and Xcode resolves the native SDKs from the public
  `salesforce-marketingcloud` Swift packages. No `pod install` is needed for the plugins,
  and the `cocoapods-specs.git` source is not required.
- **SPM disabled** (the default on Flutter stable) — the CocoaPods setup above applies unchanged.

SPM is opt-in on Flutter stable. Requires Flutter 3.24+ and Xcode 15+. Enable it once per machine:

```bash
flutter config --enable-swift-package-manager
```

or per app, in your app's `pubspec.yaml`:

```yaml
flutter:
  config:
    enable-swift-package-manager: true
```

The first `flutter run` / `flutter build ios` with SPM enabled migrates your `Runner.xcodeproj`
to reference the generated package.

**Notification Service / Content extensions** are your own app targets, so Flutter does not
manage them. With SPM enabled they must use SPM too — do **not** keep
`pod 'MarketingCloud-ExtensionSDK'` in your `Podfile`. That pod pulls in a second copy of
`AppGroupSDK`, and the build fails with
`Multiple commands produce '.../Runner.app/Frameworks/AppGroupSDK.framework'`.

1. Remove the extension targets' `MarketingCloud-ExtensionSDK` pods from your `Podfile`.
2. In Xcode: **File → Add Package Dependencies…**, add
   `https://github.com/salesforce-marketingcloud/extension-sdk-ios` (Up to Next Minor from `4.0.0`).
3. Add the `MCExtensionSDK` product to **each extension target** *and* to the **Runner** target.
   `MCExtensionSDK` is a dynamic framework; extensions cannot embed frameworks, so the app
   target must embed it, otherwise the extension fails at launch with
   `Library not loaded: @rpath/MCExtensionSDK.framework`.
4. In each extension target's Build Settings, set **Runpath Search Paths**
   (`LD_RUNPATH_SEARCH_PATHS`) to `$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks`
   (CocoaPods used to set this for you).

If you switch SPM back off, reverse these steps.

## Usage

```dart
import 'package:sfmc_core/sfmc_core.dart';
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';
import 'package:sfmc_inbox/sfmc_inbox.dart';

// Initialize core
await SFMCSdkModule.requestSdk();
await SFMCSdkModule.setProfileId('user-123');
await SFMCSdkModule.setAttribute('plan', 'pro');
await SFMCSdkModule.track(
  CustomEvent(name: 'purchase', attributes: {'amount': '49.99'}),
);

// Use the engagement product
await MarketingCloudSdk.requestSdk();

// Inbox lives in the opt-in sfmc_inbox package
final inbox = await InboxModule.requestSdk();
final unread = await inbox.getUnreadMessages();
if (unread.isNotEmpty) {
  await inbox.markMessageRead(unread.first.id);
}
```

See each package's README for full API documentation with links to native SDK docs.

## Design decisions

Architecture decisions for this monorepo are recorded as ADRs under
[`docs/decisions/`](./docs/decisions):

- [ADR 0001: Federated plugin design](./docs/decisions/0001-federated-plugin-design.md) — why we keep a single package per module instead of adopting Flutter's federated plugin pattern.

## Requirements

| Platform | Minimum |
|---|---|
| Flutter | 3.3.0 |
| Dart SDK | >=3.0.6 <4.0.0 |
| iOS | 12.0+ |
| Android | minSdk 26, compileSdk 36 |

## SDK Versions

| Android Artifact | Version |
|---|---|
| sfmcsdk | 3.3.+ |
| marketingcloudsdk | 12.0.+ |
| pushfeaturemodule | 2.1.+ |
| inappmessagingfeaturemodule | 1.1.+ |
| inboxfeaturemodule | 1.0.+ |
| mobileappmessagingsdk | 1.3.+ |

| iOS Pod | Version |
|---|---|
| MarketingCloud-SFMCSdk | ~> 5.0.0 |
| MarketingCloudSDK | ~> 12.0.0 |
| SFPushFeatureSDK | ~> 3.0.0 |
| SFInAppMessagingFeatureSDK | ~> 2.0.0 |
| SFInboxFeatureSDK | ~> 1.0.0 |
| SFMobileAppMessagingSDK | ~> 3.0.0 |

The v12 iOS pods are published to the Salesforce Marketing Cloud specs repo. Add `source 'https://github.com/salesforce-marketingcloud/cocoapods-specs.git'` (after the CDN source) to your `Podfile`.

| iOS Swift package (SPM) | Product | Version |
|---|---|---|
| [sfmc-sdk-ios](https://github.com/salesforce-marketingcloud/sfmc-sdk-ios) | `SFMCSDK` | upToNextMinor 5.0.0 |
| [MarketingCloudSDK-iOS](https://github.com/salesforce-marketingcloud/MarketingCloudSDK-iOS) | `MarketingCloudSDK` | upToNextMinor 12.0.0 |
| [push-feature-sdk-ios](https://github.com/salesforce-marketingcloud/push-feature-sdk-ios) | `PushFeatureSDK` | upToNextMinor 3.0.0 |
| [iam-feature-sdk-ios](https://github.com/salesforce-marketingcloud/iam-feature-sdk-ios) | `InAppMessagingFeatureSDK` | upToNextMinor 2.0.0 |
| [inbox-feature-sdk-ios](https://github.com/salesforce-marketingcloud/inbox-feature-sdk-ios) | `InboxFeatureSDK` | upToNextMinor 1.0.0 |
| [mam-core-sdk-ios](https://github.com/salesforce-marketingcloud/mam-core-sdk-ios) | `MobileAppMessagingSDK` | upToNextMinor 3.0.0 |

Native SDK patch releases (X.Y.z) are picked up automatically on all platforms (SPM
`upToNextMinor`, CocoaPods `~> X.Y.0`, Gradle `X.Y.+`). A native minor or major release needs
a Flutter release: update the plugin's `Package.swift` (`.upToNextMinor(from: "X.Y.0")`),
its podspec (`~> X.Y.0`) and, for the Android SDK, its `android/build.gradle` (`X.Y.+`).

## 3rd Party Product Language Disclaimers

Where possible, we changed noninclusive terms to align with our company value of Equality. We retained noninclusive terms to document a third-party system, but we encourage the developer community to embrace more inclusive language. We can update the term when it's no longer required for technical accuracy.

## License

BSD 3-Clause.
