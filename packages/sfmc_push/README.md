# SFMC Push

> SFMC Push Feature for Flutter — FCM/APNs registration, push enable/disable, and push token events.

## Installation

```bash
flutter pub add sfmc_push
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
- Configure Firebase (Android) and APNs (iOS) credentials before push will deliver.

## Usage

```dart
import 'package:sfmc_push/sfmc_push.dart';

// Initialize the Push module
await PushModule.requestSdk();

// Enable push notifications
await PushModule.enablePush();

// Check push state
final enabled = await PushModule.isPushEnabled();

// Get push token
final token = await PushModule.getPushToken();

// Subscribe to token refresh events
PushModule.pushTokenStream.listen((token) {
  print('Token refreshed: $token');
});
```

## API

| Method | Return | Description |
|--------|--------|-------------|
| `requestSdk()` | `Future<void>` | Initialize the Push SDK module |
| `enablePush()` | `Future<void>` | Enable push notifications |
| `disablePush()` | `Future<void>` | Disable push notifications |
| `isPushEnabled()` | `Future<bool>` | Check if push is enabled |
| `getPushToken()` | `Future<String?>` | Get the current device push token |

### Streams

| Stream | Type | Description |
|--------|------|-------------|
| `pushTokenStream` | `Stream<String?>` | Emits a new token whenever the push token changes (Android only) |

## Notes

Push registration requires Firebase configuration on Android (`google-services.json` in your app). On iOS, ensure the target has Push Notifications and Background Modes (Remote Notifications) capabilities enabled in your Apple Developer account.

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: pushfeaturemodule 2.1.+
- iOS: SFPushFeatureSDK ~> 3.0.0, MarketingCloud-SFMCSdk ~> 5.0.0

## License

BSD 3-Clause.
