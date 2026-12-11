# SFMC MobileAppMessaging SDK

> Salesforce Marketing Cloud MobileAppMessaging SDK for Flutter — analytics and registration.

## Installation

```bash
flutter pub add sfmc_mobileappmessaging
```

iOS: the v12 pods are published to the Salesforce Marketing Cloud CocoaPods specs repo. Add both sources to the top of your `ios/Podfile`, then install:

```ruby
source 'https://cdn.cocoapods.org/'
source 'https://github.com/salesforce-marketingcloud/cocoapods-specs.git'
```

```bash
cd ios && pod install
```

iOS via Swift Package Manager (alternative to CocoaPods): this plugin ships a `Package.swift`, so with SPM enabled Flutter resolves the native SDKs from the public `salesforce-marketingcloud` Swift packages and no `pod install` is needed for this plugin. SPM is opt-in on Flutter stable; enable it once with:

```bash
flutter config --enable-swift-package-manager
```

or per app, in your app's `pubspec.yaml`:

```yaml
flutter:
  config:
    enable-swift-package-manager: true
```

Requires Flutter 3.24+ and Xcode 15+. See the [root README](../../README.md#ios-via-swift-package-manager) for details.

Android: no additional steps — Gradle resolves the dependency automatically.

### Required SDK configuration

- **Android** — initialize in your `MainApplication.kt` via `SFMCSdk.configure(...)`. See the [Android SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/android-sdk-integration.html).
- **iOS** — initialize in your `AppDelegate.swift` via `SFMCSdk.initializeSdk(...)`. See the [iOS SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/ios-sdk-integration.html).

## Usage

```dart
import 'package:sfmc_mobileappmessaging/sfmc_mobileappmessaging.dart';

// Initialize the MobileAppMessaging module
await MobileAppMessaging.requestSdk();

// Device identity
final deviceId = await MobileAppMessaging.getDeviceId();

// Analytics
await MobileAppMessaging.enableAnalytics();
final enabled = await MobileAppMessaging.isAnalyticsEnabled();

// Registration callback
await MobileAppMessaging.setRegistrationCallback();
MobileAppMessaging.registrationEvents.listen((registration) {
  print('MAM registration changed: $registration');
});

// Cleanup
await MobileAppMessaging.unsetRegistrationCallback();
```

## API

| Method | Return | Description |
|--------|--------|-------------|
| `requestSdk()` | `Future<void>` | Initialize the MobileAppMessaging SDK module |
| `getDeviceId()` | `Future<String?>` | Get device identifier |
| `enableAnalytics()` | `Future<void>` | Enable analytics |
| `disableAnalytics()` | `Future<void>` | Disable analytics |
| `isAnalyticsEnabled()` | `Future<bool>` | Check analytics state |
| `setRegistrationCallback()` | `Future<void>` | Start receiving registration change events |
| `unsetRegistrationCallback()` | `Future<void>` | Stop receiving registration change events |

### Streams

| Stream | Type | Description |
|--------|------|-------------|
| `registrationEvents` | `Stream<Map<String, dynamic>>` | Emitted when registration state changes |

## Notes

Installing this package auto-resolves the shared `sfmc_core` foundation package. `sfmc_push`, `sfmc_iam` and `sfmc_inbox` are independent, opt-in feature packages — add them explicitly with `flutter pub add sfmc_push` / `flutter pub add sfmc_iam` / `flutter pub add sfmc_inbox` if you need push, in-app messaging or inbox.

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: mobileappmessagingsdk 1.3.+
- iOS: SFMobileAppMessagingSDK ~> 3.0.0

## License

BSD 3-Clause.
