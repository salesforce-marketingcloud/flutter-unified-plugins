# SFMC MarketingCloud SDK (Engagement)

> Salesforce Marketing Cloud Engagement SDK for Flutter — registration, tags, attributes, analytics.

## Installation

```bash
flutter pub add sfmc_marketingcloudsdk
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

#### Location & proximity — config-time arming

The runtime toggles below (`enableLocation()`, `enableProximityMessaging()`) only work if the feature is armed **at SDK-configuration time**. Skipping this step means the runtime calls appear to succeed but no geofence transitions or beacon detections ever fire (the native SDK only logs a warning).

- **Android** — in `MarketingCloudConfig.builder()`:
  ```kotlin
  .setGeofencingEnabled(true)        // required for enableLocation()
  .setProximityEnabled(true)         // required for enableProximityMessaging()
  .setProximityNotificationOptions(
      ProximityNotificationCustomizationOptions.create(iconResId),
  )
  ```
  Also declare `ACCESS_FINE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `BLUETOOTH_SCAN`, and `BLUETOOTH_CONNECT` in `AndroidManifest.xml`, and request them at runtime.
- **iOS** — in `MarketingCloudSdkConfigBuilder`, call `.setLocationEnabled(true)`. Add `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, and `UIBackgroundModes → location` to `Info.plist`. Proximity (beacon) messaging is Android-only.

## Migrating inbox from 1.x

Version 2.0.0 removes the inbox methods and the `InboxMessage`, `InboxMedia`,
`NotificationMessage`, and `InboxResponseListener` exports from this package.
Inbox now lives in the `sfmc_inbox` feature package.

1. Add `sfmc_inbox` to `pubspec.yaml` and import `package:sfmc_inbox/sfmc_inbox.dart`.
2. Enable the Inbox Feature module in your native SDK configuration
   (`inboxFeatureModuleConfig = InboxFeatureConfig.builder()...build()` on Android,
   `setInboxFeature(config:)` on iOS). See the [`sfmc_inbox` README](../sfmc_inbox/README.md).
3. Replace `MarketingCloudSdk.<inboxMethod>(...)` calls with
   `(await InboxModule.requestSdk()).<inboxMethod>(...)`.
4. Replace `registerInboxResponseListener((messages) => ...)` with
   `await api.registerInboxResponseListener()` plus
   `InboxModule.events.listen((event) => ...)`. The event carries
   `event.messages` and a `String` `event.source`. `event.messages` is the batch
   from that source, not the full inbox; call `getAllMessages()` to render the
   inbox. There is one native listener
   shared by all subscribers; `unregisterInboxResponseListener()` stops events for
   every subscriber.
5. `messageType` stays an `int`; compare with the `InboxMessageType.legacy`,
   `.advanced` or `.pcti` constants. `source` values are `"MCE"`, `"MAM"` or
   `"INBOX"`, the same on Android and iOS.
6. `message.id` is non-null; remove `!` and null checks.
7. `refreshInbox()` completes with the first native outcome and returns no
   messages. Listen to `InboxModule.refreshEvents` for every outcome, and read
   updated messages from `InboxModule.events` or `getAllMessages()`.

### Tracking a message open

The old API took an ID; the new API takes the message returned by the inbox API:

```dart
// 1.x: await MarketingCloudSdk.trackInboxMessageOpened(messageId);
final api = await InboxModule.requestSdk();
final messages = await api.getAllMessages();
final message = messages.firstWhere((message) => message.id == messageId);
await api.trackInboxMessageOpened(message);
```

In signatures: `MarketingCloudSdk.trackInboxMessageOpened(String id)` becomes
`InboxApi.trackInboxMessageOpened(InboxMessage message)`. The bridge looks up the
SDK-owned native message by ID on a background queue before recording analytics.

### Message fields and removed exports

| 1.x field | Inbox Feature replacement |
|-----------|---------------------------|
| `title` / `subject` | `subject` for the inbox heading; push title is `notificationMessage?['title']` |
| `alert` / `inboxMessage` | `message` for inbox body text; push alert is `notificationMessage?['alert']` |
| `subtitle` / `inboxSubtitle` | `subtitle` for inbox content; push subtitle is `notificationMessage?['subtitle']` |
| `url` | `action?.value` for the inbox CTA; push URL is `notificationMessage?['url']` |
| `messageType` | Still an integer; compare with `InboxMessageType` constants |

The SDK v12 inbox and push content are separate. Use the inbox fields for inbox
UI and the nested `notificationMessage` map for content from a push notification;
a push-only value is not guaranteed to populate the inbox field.

`sfmc_marketingcloudsdk` no longer exports these types:

| Removed export | Migration replacement |
|----------------|-----------------------|
| `InboxMessage` | `InboxMessage` with the field changes above |
| `InboxMedia` | `InboxMedia` (`url`, `altText`, optional `mediaType` / `mimeType`) |
| `NotificationMessage` | No replacement class; `InboxMessage.notificationMessage` is `Map<String, dynamic>?` |
| `InboxResponseListener` | A `StreamSubscription<InboxResponseEvent>` from `InboxModule.events.listen(...)`; no callback typedef replacement |

Import the replacement message, media, and event models from
`package:sfmc_inbox/sfmc_inbox.dart`. If you explicitly declare a
`StreamSubscription<InboxResponseEvent>` variable, also import `dart:async` for
`StreamSubscription`.

An inbox message no longer exposes a typed `NotificationMessage` object. For
example, change `message.notificationMessage?.title` to
`message.notificationMessage?['title'] as String?`.

## Usage

```dart
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';

// Initialize the MarketingCloudSdk module
await MarketingCloudSdk.requestSdk();

// Tags
await MarketingCloudSdk.addTag('beta-tester');
final tags = await MarketingCloudSdk.getTags();

// Device identity
final deviceId = await MarketingCloudSdk.getDeviceId();
final contactKey = await MarketingCloudSdk.getContactKey();

// Location & proximity
await MarketingCloudSdk.enableLocation();
await MarketingCloudSdk.startWatchingLocation(); // iOS only
final lastLocation = await MarketingCloudSdk.getLastKnownLocation();
await MarketingCloudSdk.enableProximityMessaging(); // Android only

// Registration callback
await MarketingCloudSdk.setRegistrationCallback();
MarketingCloudSdk.registrationEvents.listen((registration) {
  print('MC registration changed: $registration');
});

// Cleanup
await MarketingCloudSdk.unsetRegistrationCallback();
```

## API

| Method | Return | Description |
|--------|--------|-------------|
| `requestSdk()` | `Future<void>` | Initialize the MarketingCloudSdk module |
| `addTag(tag)` | `Future<void>` | Add a tag |
| `addTags(tags)` | `Future<void>` | Add multiple tags |
| `removeTag(tag)` | `Future<void>` | Remove a tag |
| `removeTags(tags)` | `Future<void>` | Remove multiple tags |
| `getTags()` | `Future<List<String>?>` | Get all tags |
| `getAttributes()` | `Future<Map<String, String>?>` | Get all attributes |
| `getDeviceId()` | `Future<String?>` | Get device identifier |
| `getContactKey()` | `Future<String?>` | Get contact key |
| `setSignedString(signedString)` | `Future<void>` | Set signed JWT for device/contact authentication |
| `getSignedString()` | `Future<String?>` | Get the currently set signed string |
| `enablePiAnalytics()` | `Future<void>` | Enable PI analytics |
| `disablePiAnalytics()` | `Future<void>` | Disable PI analytics |
| `isPiAnalyticsEnabled()` | `Future<bool>` | Check PI analytics state |
| `enableAnalytics()` | `Future<void>` | Enable analytics |
| `disableAnalytics()` | `Future<void>` | Disable analytics |
| `isAnalyticsEnabled()` | `Future<bool>` | Check analytics state |
| `enableLogging()` | `Future<void>` | Enable debug logging |
| `disableLogging()` | `Future<void>` | Disable debug logging |
| `setRegistrationCallback()` | `Future<void>` | Start receiving registration change events |
| `unsetRegistrationCallback()` | `Future<void>` | Stop receiving registration change events |
| `enableLocation()` | `Future<void>` | Enable Location (geofence) messaging |
| `disableLocation()` | `Future<void>` | Disable Location (geofence) messaging |
| `isLocationEnabled()` | `Future<bool>` | Check whether Location (geofence) messaging is enabled |
| `startWatchingLocation()` | `Future<void>` | Start location watching (iOS only — no-op on Android) |
| `stopWatchingLocation()` | `Future<void>` | Stop location watching (iOS only — no-op on Android) |
| `isWatchingLocation()` | `Future<bool>` | Check whether SDK is watching location (iOS only — always `false` on Android) |
| `getLastKnownLocation()` | `Future<Map<String, String>?>` | Last known device location (iOS only — always `null` on Android) |
| `enableProximityMessaging()` | `Future<void>` | Enable proximity (beacon) messaging (Android only — no-op on iOS) |
| `disableProximityMessaging()` | `Future<void>` | Disable proximity (beacon) messaging (Android only — no-op on iOS) |
| `isProximityMessagingEnabled()` | `Future<bool>` | Check whether proximity messaging is enabled (Android only — always `false` on iOS) |

### Streams

| Stream | Type | Description |
|--------|------|-------------|
| `registrationEvents` | `Stream<Map<String, dynamic>>` | Emitted when registration state changes |

## Notes

Installing this package auto-resolves the shared `sfmc_core` foundation package. `sfmc_push`, `sfmc_iam` and `sfmc_inbox` are independent, opt-in feature packages — add them explicitly with `flutter pub add sfmc_push` / `flutter pub add sfmc_iam` / `flutter pub add sfmc_inbox` if you need push, in-app messaging or inbox.

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: marketingcloudsdk 12.0.+
- iOS: MarketingCloudSDK ~> 12.0.0

## License

BSD 3-Clause.
