# SFMC In-App Messaging

> SFMC In-App Messaging Feature for Flutter — SDK readiness and programmatic message display.

## Installation

```bash
flutter pub add sfmc_iam
```

iOS:
```bash
cd ios && pod install
```

Android: no additional steps — Gradle resolves the dependency automatically.

### Required SDK configuration

- **Android** — initialize in your `MainApplication.kt` via `SFMCSdk.configure(...)`. See the [Android SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/android-sdk-integration.html).
- **iOS** — initialize in your `AppDelegate.swift` via `SFMCSdk.initializeSdk(...)`. See the [iOS SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/ios-sdk-integration.html).

## Usage

```dart
import 'package:sfmc_iam/sfmc_iam.dart';

// Initialize the IAM module
await IamModule.requestSdk();

// Programmatically show an in-app message by ID
await IamModule.showInAppMessage('message-id');
```

## API

| Method | Return | Description |
|--------|--------|-------------|
| `requestSdk()` | `Future<void>` | Initialize the In-App Messaging SDK module |
| `showInAppMessage(id)` | `Future<void>` | Programmatically display an in-app message by ID |

## Notes

IAM lifecycle events (will show, did show, did close) are handled on the native side via `InAppMessageEventDelegate` (iOS) and `InAppMessageManager.EventListener` (Android), configured in your AppDelegate/Application class. The bridge module provides SDK readiness and programmatic message display only.

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: inappmessagingfeaturemodule 1.0.0
- iOS: SFInAppMessagingFeatureSDK ~> 1.0.0, MarketingCloud-SFMCSdk ~> 4.0.0

## License

BSD 3-Clause.
