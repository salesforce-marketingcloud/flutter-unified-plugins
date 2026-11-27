# Change Log

All notable, user-visible changes to the `sfmc_*` Flutter plugin packages are
recorded here. Each release heading names a release; once a release is tagged,
add its date as `## <version> - YYYY-MM-DD`. Each package block under a release
names the package version included in that release.

---

## MCET_266 - current

SDK v12 release. Inbox moves out of `sfmc_marketingcloudsdk` into the new
`sfmc_inbox` feature package.

All packages in this release use the v12 native SDKs. Upgrade every `sfmc_*`
package together. On iOS, add
`source 'https://github.com/salesforce-marketingcloud/cocoapods-specs.git'` to
your `Podfile`; the v12 pods are published there.

### `sfmc_inbox` — 1.0.0 (new)

- New opt-in package wrapping the native Inbox Feature module
  (`inboxfeaturemodule` / `SFInboxFeatureSDK`).
- `InboxModule.requestSdk()` returns `Future<InboxApi>`. Concurrent calls share one
  native request; a failed request is not cached. Errors are `PlatformException`s
  with code `E_INBOX_UNAVAILABLE`, `E_INBOX_INIT_FAILED` or `E_INBOX_ERROR`.
- `InboxModule.events` is a `Stream<InboxResponseEvent>`
  (`{List<InboxMessage> messages, String source}`). `messages` is the batch the
  native SDK delivered for `source` (it may be partial or empty), forwarded
  unchanged on both platforms; call `getAllMessages()` for the full inbox.
- `InboxModule.refreshEvents` is a `Stream<InboxRefreshEvent>`
  (`{bool success, String source}`) on Android and iOS, emitting every refresh
  outcome: one per operational source, or a single `(false, "INBOX")` on refusal.
- `refreshInbox()` completes with the first native outcome. Calls are not
  coalesced: a call made while another refresh is pending completes `false`, as
  does a call while the inbox is disabled. There is no timeout.
- `InboxMessage.id`, `InboxButton.id` and `InboxButton.action` are non-null. `messageType` is an `int` (see
  `InboxMessageType`); `source` is `"MCE"`, `"MAM"` or `"INBOX"` (see
  `InboxMessageSource`). `countInBadge` is iOS only.
- Android reads the inbox database on a background worker thread.
- Android notification payloads now include `richFeatures` as nested JSON-compatible
  maps/lists and forward `category` when present in the native raw payload. Empty
  message `customKeys` and `buttons` are omitted on both platforms. `countInBadge`
  remains iOS-only.
- Android readiness requests fail with `E_INBOX_INIT_FAILED` if initialization
  ends without a callback. The plugin imposes no initialization timeout. Pending
  native listeners are removed on completion/failure/detach, and late callbacks
  cannot execute an abandoned operation.

### `sfmc_marketingcloudsdk` — 2.0.0

- **Breaking:** inbox APIs removed. Use `sfmc_inbox`.
- Requires `sfmc_core` ^1.2.0.

### `sfmc_core` — 1.2.0

- Updates the native SDK to Android `sfmcsdk` 3.3.+ and iOS
  `MarketingCloud-SFMCSdk` ~> 5.0.0. No public API change.

### `sfmc_push` — 1.2.0

- Updates the native SDK to Android `pushfeaturemodule` 2.1.+ and iOS
  `SFPushFeatureSDK` ~> 3.0.0. No public API change.

### `sfmc_iam` — 1.2.0

- Updates the native SDK to Android `inappmessagingfeaturemodule` 1.1.+ and iOS
  `SFInAppMessagingFeatureSDK` ~> 2.0.0. No public API change.

### `sfmc_mobileappmessaging` — 1.2.0

- Updates the native SDK to Android `mobileappmessagingsdk` 1.3.+ and iOS
  `SFMobileAppMessagingSDK` ~> 3.0.0. No public API change.
- Requires `sfmc_core` ^1.2.0.

### Migrating inbox from `sfmc_marketingcloudsdk` 1.x

1. Add `sfmc_inbox` to `pubspec.yaml` and import `package:sfmc_inbox/sfmc_inbox.dart`.
2. Enable the Inbox Feature module in your native SDK configuration
   (`inboxFeatureModuleConfig = InboxFeatureConfig.builder()...build()` on Android,
   `setInboxFeature(config:)` on iOS). See `packages/sfmc_inbox/README.md`.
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

#### Tracking a message open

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

#### Message fields and removed exports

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

### Native SDK versions

- Android `sfmcsdk` 3.3.+, `marketingcloudsdk` 12.0.+, `pushfeaturemodule` 2.1.+,
  `inappmessagingfeaturemodule` 1.1.+, `inboxfeaturemodule` 1.0.+,
  `mobileappmessagingsdk` 1.3.+
- iOS `MarketingCloud-SFMCSdk` ~> 5.0.0, `MarketingCloudSDK` ~> 12.0.0,
  `SFPushFeatureSDK` ~> 3.0.0, `SFInAppMessagingFeatureSDK` ~> 2.0.0,
  `SFInboxFeatureSDK` ~> 1.0.0, `SFMobileAppMessagingSDK` ~> 3.0.0
- The v12 iOS pods are published to
  `https://github.com/salesforce-marketingcloud/cocoapods-specs.git`; add it as a
  Podfile `source`.

---

## MCET_264 - 2026-08-25

### `sfmc_iam` — 1.1.0

- **In-App Message decision handler:** `IamModule.setInAppMessageDecisionHandler()`
  registers an `InAppMessageDecisionHandler`
  (`FutureOr<bool> Function(InAppMessage)`) that decides, per message, whether the
  SDK should display it. Pass `null` to clear and restore the always-show default;
  fails open if the handler is cleared mid-decision.
- **In-App Message lifecycle stream:** `IamModule.inAppMessageEvents` broadcasts
  `InAppMessageEvent`s carrying an `InAppMessageEventType` of `shouldShow`,
  `didShow`, or `didClose`.
- **Message models:** new `InAppMessage`, `InAppMessageMedia`, and
  `InAppMessageButton` give a cross-platform view of a message and its content.
- **Presentation controls:** `IamModule.setInAppMessageFont(String?)` sets the
  render font by name (`null` reverts to the system default);
  `IamModule.setStatusBarColor(int argb)` sets the in-app message activity's status
  bar color (Android only; no-op on iOS).
- `IamModule.showInAppMessage(id)` now asserts a non-empty `id` before the platform
  call.

### `sfmc_marketingcloudsdk` — 1.1.0

- **Signed strings:** `setSignedString(String?)` / `getSignedString()` for
  device/contact authentication (requires the feature enabled on the account).
- **Location:** `enableLocation()`, `disableLocation()`, `isLocationEnabled()`,
  `startWatchingLocation()` (iOS), `stopWatchingLocation()` (iOS),
  `isWatchingLocation()` (iOS), and `getLastKnownLocation()` (iOS).
- **Proximity (Android):** `enableProximityMessaging()`,
  `disableProximityMessaging()`, `isProximityMessagingEnabled()` (no-op / `false` on
  iOS).
- Android location and proximity calls now reject the Dart `Future` with a
  `PlatformException` (`LOCATION_ERROR` / `PROXIMITY_ERROR`) on SDK failure instead
  of resolving silently.
- The deprecated `getAttributes()` and `getContactKey()` now delegate to
  `sfmc_core`; `getAttributes()` coerces null attribute values to `''` rather than
  the literal string `"null"`.

### `sfmc_core` — 1.1.0

- Extracted the add-to-app lifecycle detach guard into a shared helper
  (`registerDetachGuard` / `SfmcDetachHandle`, now exported from `sfmc_core`) so the
  feature modules reuse a single implementation. Internal cross-package contract per
  ADR-0001; excluded from the generated Dart Doc.

### `sfmc_mobileappmessaging` — 1.1.0

- Now releases its cached `registrationEvents` stream on app detach via the shared
  `sfmc_core` lifecycle guard. No public API change.

### `sfmc_push` — 1.1.0

- No public API change. Version-bumped in lockstep; picks up the shared Android
  consumer rules below.

### All Android modules

- Ship consumer R8/ProGuard rules (`consumer-rules.pro`) so the SFMC SDK classes the
  plugins depend on survive shrinking/obfuscation in consuming apps' release builds.

### Packaging & dependencies

- Added `meta ^1.9.0` to `sfmc_push`, `sfmc_iam`, `sfmc_marketingcloudsdk`, and
  `sfmc_mobileappmessaging`.
- Added a per-package `LICENSE.md` (BSD-3-Clause).
- New internal, **unpublished** dev package `sfmc_test_utils` (`0.0.1`) provides
  shared method-channel mocks; consumed only as a `dev_dependency` (`publish_to:
  none`).

### Native SDK versions (unchanged from 1.0.0)

- Android `com.salesforce.marketingcloud:sfmcsdk` 3.1.+
- Android `com.salesforce.marketingcloud:marketingcloudsdk` 11.0.+
- Android `com.salesforce.marketingcloud:pushfeaturemodule` 2.0.+
- Android `com.salesforce.marketingcloud:inappmessagingfeaturemodule` 1.0.+
- Android `com.salesforce.marketingcloud:mobileappmessagingsdk` 1.1.+
- iOS `MarketingCloud-SFMCSdk` ~> 4.0.0
- iOS `MarketingCloudSDK` ~> 11.0.0
- iOS `SFPushFeatureSDK` ~> 2.0.0
- iOS `SFInAppMessagingFeatureSDK` ~> 1.0.0
- iOS `SFMobileAppMessagingSDK` ~> 2.0.0

---

## 1.0.0 — 2026-06-19

Initial release of the five federated `sfmc_*` plugins.

### `sfmc_core` — 1.0.0

- Identity, custom attributes, structured events (`CustomEvent`, `CartEvent`,
  `CatalogObjectEvent`, `OrderEvent`), SDK logging, and state diagnostics.

### `sfmc_push` — 1.0.0

- Push registration, enable/disable, token retrieval, and a push-token stream.

### `sfmc_iam` — 1.0.0

- In-App Messaging module request and programmatic display (`showInAppMessage`).

### `sfmc_marketingcloudsdk` — 1.0.0

- MarketingCloud Engagement: inbox, tags, attributes, device id, contact key,
  analytics / PI analytics, logging, registration callbacks, and inbox response
  listeners.

### `sfmc_mobileappmessaging` — 1.0.0

- MobileAppMessaging: SDK module request, device id, analytics enable/disable, and
  registration callbacks + event stream.
