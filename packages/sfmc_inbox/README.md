# SFMC Inbox

> SFMC Inbox Feature for Flutter — manage inbox messages, read states, and message events from the Salesforce Marketing Cloud SDK.

## Installation

```bash
flutter pub add sfmc_inbox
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

Android: no additional steps. Gradle resolves the dependency from the Marketing Cloud Maven repository (`https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/repository`).

### Required SDK configuration

Inbox requires SDK v12+ with the Inbox Feature module enabled in your native SDK configuration.

- **Android**: initialize in `MainApplication.kt` via `SFMCSdk.configure(...)`. See the [Android SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/android-sdk-integration.html).

  ```kotlin
  SFMCSdk.configure(this, SFMCSdkModuleConfig.build {
      // ... other module configs
      inboxFeatureModuleConfig = InboxFeatureConfig.builder()
          .setMarkMessageReadOnInboxNotificationOpen(true)
          .build()
  }) { initStatus -> /* ... */ }
  ```

- **iOS**: initialize in `AppDelegate.swift` via `SFMCSdk.initializeSdk(...)`. See the [iOS SDK Integration Guide](https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/ios-sdk-integration.html).

  ```swift
  let inboxConfig = InboxFeatureConfigBuilder()
      .setMarkMessageReadOnInboxNotificationOpen(true)
      .build()
  configBuilder = configBuilder.setInboxFeature(config: inboxConfig)
  ```

## Usage

```dart
import 'package:sfmc_inbox/sfmc_inbox.dart';

// Initialize the Inbox module (throws PlatformException on failure, see below)
final api = await InboxModule.requestSdk();

// Refresh inbox from server (completes with the first native outcome)
await api.refreshInbox();

// Get all messages
final messages = await api.getAllMessages();
final message = messages.first;

// Mark a message as read / deleted
await api.markMessageRead(message.id);
await api.markMessageDeleted(message.id);

// Track message open
await api.trackInboxMessageOpened(message);

// Listen for inbox updates (requires registration)
await api.registerInboxResponseListener();
final sub = InboxModule.events.listen((InboxResponseEvent event) async {
  // event.messages is the batch from event.source, not the full inbox
  final all = await api.getAllMessages();
  print('Inbox updated from ${event.source}: ${all.length} messages');
});

// Every refresh outcome, one per source (Android and iOS)
InboxModule.refreshEvents.listen((InboxRefreshEvent event) {
  print('Refresh from ${event.source}: ${event.success}');
});

// Track button interaction
final button = message.buttons?.first;
if (button != null) {
  await api.trackMessageInteraction(
    message,
    InboxMessageInteraction(type: InboxInteractionType.button, buttonId: button.id),
  );
}

// When done
await sub.cancel();
await api.unregisterInboxResponseListener();
```

## API

### InboxModule

| Member | Type | Description |
|--------|------|-------------|
| `requestSdk()` | `Future<InboxApi>` | Initialize the Inbox SDK module and return the API. Concurrent calls share one request; the result is cached after success. |
| `events` | `Stream<InboxResponseEvent>` | Emits when a producer delivers messages. Carries that producer's batch (may be partial or empty), not the full inbox. Requires `registerInboxResponseListener()`. |
| `refreshEvents` | `Stream<InboxRefreshEvent>` | Emits every `refreshInbox()` outcome on Android and iOS: one per source, or a single `(false, "INBOX")` when refused. |

### InboxApi

| Method | Return | Description |
|--------|--------|-------------|
| `refreshInbox()` | `Future<bool>` | Refresh messages from the server. Completes with the first native outcome. See [Refresh behavior](#refresh-behavior) |
| `getAllMessages()` | `Future<List<InboxMessage>>` | Get all inbox messages |
| `getUnreadMessages()` | `Future<List<InboxMessage>>` | Get unread messages |
| `getReadMessages()` | `Future<List<InboxMessage>>` | Get read messages |
| `getDeletedMessages()` | `Future<List<InboxMessage>>` | Get deleted messages |
| `getMessageCount()` | `Future<int>` | Get total message count |
| `getUnreadMessageCount()` | `Future<int>` | Get unread message count |
| `getReadMessageCount()` | `Future<int>` | Get read message count |
| `getDeletedMessageCount()` | `Future<int>` | Get deleted message count |
| `markMessageRead(id)` | `Future<void>` | Mark a message as read by id |
| `markMessageReadWithMessage(msg)` | `Future<void>` | Mark a message as read |
| `markMessageDeleted(id)` | `Future<void>` | Mark a message as deleted by id |
| `markMessageDeletedWithMessage(msg)` | `Future<void>` | Mark a message as deleted |
| `markAllMessagesRead()` | `Future<void>` | Mark all messages as read |
| `markAllMessagesDeleted()` | `Future<void>` | Mark all messages as deleted |
| `trackInboxMessageOpened(msg)` | `Future<void>` | Track message open analytics |
| `trackMessageInteraction(msg, interaction)` | `Future<void>` | Track button/CTA interactions |
| `registerInboxResponseListener()` | `Future<void>` | Register the native listener for inbox update events |
| `unregisterInboxResponseListener()` | `Future<void>` | Unregister the native listener |
| `setInboxEnabled(enabled)` | `Future<void>` | Enable or disable inbox |
| `isInboxEnabled()` | `Future<bool>` | Check if inbox is enabled |

There is a single native listener shared by all `events` subscribers. Calling `unregisterInboxResponseListener()` stops events for every subscriber.

### Inbox events

`InboxResponseEvent.messages` is forwarded unchanged from the native SDK: it is the batch one producer delivered, not a snapshot of the whole inbox. In an app with both MCE and MAM you receive a separate event per producer, and a batch can be partial or empty. Events fire on successful updates only. To render the inbox, call `getAllMessages()` when the event arrives:

```dart
InboxModule.events.listen((event) async {
  final messages = await api.getAllMessages();
  setState(() => _messages = messages);
});
```

### Refresh behavior

The behavior is the same on Android and iOS.

- **First outcome only.** Native reports one outcome per operational producer (for example MCE and MAM). `refreshInbox()` completes with the first one; it does not wait for every producer. Every outcome, including later ones, is emitted on `InboxModule.refreshEvents` with `success` and `source` (`InboxRefreshEvent`).
- **No messages returned.** The native callbacks only confirm success or failure. Updated messages arrive on `InboxModule.events` (emitted on success only; failures do not fire it) or by calling `getAllMessages()`.
- **One refresh at a time.** A call made while an earlier refresh is still waiting for its first outcome is refused by the native SDK and completes with `false` (source `"INBOX"`). It does not join the pending refresh.
- **Disabled or unavailable.** Completes with `false` (source `"INBOX"`) when the inbox is disabled or no message source is operational.
- **No timeout.** The plugin adds no timeout. In a MAM-only app that is offline, the future (and any UI awaiting it) can stay pending until connectivity returns.
- **Late outcomes.** Native outcomes carry no request identifier, so a late outcome from an earlier refresh can settle a newer one. A completed future does not guarantee the result belongs to a newly started fetch or that every producer has finished.

### Types

- `InboxMessage`: an inbox message with subject, body, media, buttons, and read/deleted state. `id` is always present.
- `InboxMedia`: media attachment with URL and alt text
- `InboxButton`: action button with text and an associated action. `id` and `action` are always present.
- `InboxAction`: action type and value (for example `WEB_URL`)
- `InboxMessageInteraction`: interaction tracking (CTA or button)
- `InboxInteractionType`: enum for interaction types (`cta`, `button`)
- `InboxMessageType`: integer constants for `messageType` (`legacy` = 0, `advanced` = 1, `pcti` = 2)
- `InboxMessageSource`: string constants for `source` (`mce` = `"MCE"`, `mam` = `"MAM"`, `inbox` = `"INBOX"`)
- `InboxResponseEvent`: `{List<InboxMessage> messages, String source}`. `messages` is the batch from `source`, not the full inbox
- `InboxRefreshEvent`: `{bool success, String source}`

#### InboxMessage field values

| Field | Possible Values |
|-------|-----------------|
| `messageType` | `0` (`InboxMessageType.legacy`), `1` (`InboxMessageType.advanced`), `2` (`InboxMessageType.pcti`) |
| `source` | `"MCE"`, `"MAM"`, `"INBOX"` |
| `countInBadge` | iOS only. Always `null` on Android. |

### Platform differences

The common fields use the same Dart types on Android and iOS: `messageType` is an
integer, known `source` values are `"MCE"`, `"MAM"`, and `"INBOX"`, styled text is
flattened into strings, and dates are UTC strings (`yyyy-MM-dd HH:mm:ss`).
`audienceType` and `action.type` are native strings, not serialized Swift enums.
See the [parity notes](../../CONTRIBUTING.md#inbox-payload-parity) for verification
and the remaining differences.

| Field | Android | iOS |
|-------|---------|-----|
| `countInBadge` | Not emitted; Dart reads `null` | Boolean |
| Empty message `customKeys` / `buttons` | Omitted | Omitted |
| `notificationMessage.customKeys` | String-to-string map, including `{}` | Native JSON-valued `keys` map renamed to `customKeys`; may be absent |
| `notificationMessage.category` | Forwarded from raw notification `payload['category']` when present | Passed through when present |
| `notificationMessage.richFeatures` | Native rich-features JSON converted to nested maps/lists | Native `_rf` JSON value renamed to `richFeatures` |
| Unknown `source` values | Native enum name | Native module name / raw producer value; `"UNKNOWN"` for a missing message source |

For notifications, iOS renames `keys` to `customKeys` and `sound` to `soundName`.
Both serializers expose the common `id`, `alert`, `title`, `subtitle`, `url`,
`custom`, `customKeys`, `soundName`, `mediaUrl`, `mediaAltText`, and `requestId`
fields when native supplies them. Both platforms also expose `richFeatures` as
JSON-compatible values when supplied. Android preserves `category` only when its
raw notification payload contains that key: the Android SDK has no typed category
property. Android additionally exposes `channelId` and `visibility`.
Empty message-level `customKeys` and `buttons` are omitted on both platforms;
`countInBadge` remains iOS-only. A field's absence does not indicate a decoding failure. `notificationMessage`
remains a map so consumers can handle these native extensions explicitly.

### Tracking and threading

`trackInboxMessageOpened(message)` and `trackMessageInteraction(message, action)`
send the ID over the platform channel. Dart's `InboxMessage` is a serialized copy,
whereas the native tracking APIs require the SDK-owned message object. The bridge
therefore finds that object by ID before invoking analytics.

On Android, `withNativeMessage()` submits the database lookup and tracking call
to the plugin's worker executor. On iOS, `resolveFromWork()` uses `workQueue` for
the same operation. Results return on the main thread. You can `await` these
methods in a button handler: awaiting yields to Flutter's event loop rather than
performing the native database read on the UI thread. Guard widget updates with
`mounted` after awaiting. If the message is no longer in the active native inbox,
the bridge logs it and completes without recording an interaction.

### Error handling

`requestSdk()` and the other `InboxApi` methods throw `PlatformException` with one of these codes:

| Code | When |
|------|------|
| `E_INBOX_UNAVAILABLE` | The Inbox feature is not configured, or the plugin is detached from the engine |
| `E_INBOX_INIT_FAILED` | Inbox initialization failed |
| `E_INBOX_ERROR` | Any other native error |
| `INVALID_ARGS` | A required argument is missing or has the wrong type |

A failed `requestSdk()` is not cached, so you can call it again to retry.
On Android, pending readiness requests are monitored even when native fails
without invoking its callback. They fail when initialization ends unsuccessfully.
The native listener is released and a late callback cannot run the abandoned
operation or deliver a second result.
Engine detach also completes pending readiness requests with `E_INBOX_UNAVAILABLE`.
The plugin imposes no initialization timeout; requests remain pending while the
native SDK is initializing.

On iOS, the native SDK queues `requestSdk()` until `SFMCSdk.initializeSdk` finishes.
If the SDK is never initialized, the returned future does not complete.

Other errors:

- `refreshInbox()` returns `false` if the first outcome fails (for example a network error), a refresh is already in progress, or the inbox is disabled. See [Refresh behavior](#refresh-behavior).
- `trackMessageInteraction()` throws `PlatformException` with code `INVALID_ARGS` if:
  - `interaction.type` is not `"cta"` or `"button"`
  - `interaction.type` is `"button"` but `buttonId` is null

## Versions

- Flutter: >=3.3.0
- Dart SDK: >=3.0.6 <4.0.0
- Android: minSdk 26; sfmcsdk 3.3.+, inboxfeaturemodule 1.0.+
- iOS: MarketingCloud-SFMCSdk ~> 5.0.0, SFInboxFeatureSDK ~> 1.0.0

## License

BSD 3-Clause.
