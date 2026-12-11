# SFMC Core

> Unified SFMC SDK core for Flutter — identity, attributes, custom events, logging.

## Installation

```bash
flutter pub add sfmc_core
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
import 'package:sfmc_core/sfmc_core.dart';

// Initialize the SDK
await SFMCSdkModule.requestSdk();

// Identity
await SFMCSdkModule.setProfileId('user-1234');
final profileId = await SFMCSdkModule.getProfileId();

// Attributes
await SFMCSdkModule.setAttribute('email', 'sample@example.com');
await SFMCSdkModule.setAttributes({'first_name': 'Jane', 'last_name': 'Doe'});
final attrs = await SFMCSdkModule.getAttributes();

// Custom event
await SFMCSdkModule.track(
  CustomEvent(name: 'app_open', attributes: {'screen': 'home'}),
);

// Cart event
await SFMCSdkModule.track(
  AddToCartEvent(
    lineItem: LineItem(
      catalogObjectType: 'Product',
      catalogObjectId: 'sku-1',
      quantity: 2,
      price: 9.99,
      currency: 'USD',
    ),
  ),
);
```

## API

| Method | Return | Description |
|--------|--------|-------------|
| `requestSdk()` | `Future<void>` | Initialize the SFMC Core SDK |
| `setProfileId(id)` | `Future<void>` | Set profile/contact key |
| `getProfileId()` | `Future<String?>` | Get current profile ID |
| `setAttribute(key, value)` | `Future<void>` | Set a single attribute |
| `setAttributes(attrs)` | `Future<void>` | Set multiple attributes at once |
| `clearAttribute(key)` | `Future<void>` | Remove an attribute |
| `clearAllAttributes()` | `Future<void>` | Remove all attributes |
| `getAttributes()` | `Future<Map<String, String>?>` | Get all attributes |
| `setPartyIdentificationName(name)` | `Future<void>` | Set party identification name |
| `setPartyIdentificationNumber(num)` | `Future<void>` | Set party identification number |
| `setPartyIdentificationType(type)` | `Future<void>` | Set party identification type |
| `getPartyIdentificationName()` | `Future<String?>` | Get party identification name |
| `getPartyIdentificationNumber()` | `Future<String?>` | Get party identification number |
| `getPartyIdentificationType()` | `Future<String?>` | Get party identification type |
| `track(SFMCEvent)` | `Future<void>` | Track a structured event |
| `sendImmediate(SFMCEvent)` | `Future<void>` | Send event immediately (bypasses batching) |
| `flush()` | `Future<void>` | Flush pending analytics (60s throttle) |
| `setLogging(LogLevel)` | `Future<void>` | Set log level: `LogLevel.debug`, `LogLevel.warn`, `LogLevel.error`, `LogLevel.none` |
| `getSdkState()` | `Future<dynamic>` | Get full SDK state (a `Map`, or raw JSON `String` if the SDK emits non-strict JSON) |

## Notes

`sfmc_core` is the dependency root for every SFMC Flutter plugin. Other packages depend on it transitively — installing a product package (`sfmc_marketingcloudsdk` or `sfmc_mobileappmessaging`) auto-resolves this.

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: sfmcsdk 3.3.+
- iOS: MarketingCloud-SFMCSdk ~> 5.0.0

## License

BSD 3-Clause.
