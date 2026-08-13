# Change Log

All notable, user-visible changes to the `sfmc_*` Flutter plugin packages are
recorded here. Each release heading names a release; once a release is tagged,
add its date as `## <version> - YYYY-MM-DD`. Each package block under a release
names the package version included in that release.

## Conventions

- Group entries under the affected package (`sfmc_core`, `sfmc_push`, `sfmc_iam`,
  `sfmc_marketingcloudsdk`, `sfmc_mobileappmessaging`).
- A **breaking change** MUST be prefixed `**BREAKING:**`, name the removed/changed
  symbol and its replacement (migration guidance), and carry a target MAJOR version.
- Packages with no user-visible change in a release are omitted.

## Unreleased

_No unreleased user-visible changes. Tooling and release-workflow scaffolding
(formatter configs, lefthook hooks, CI + docs-drift workflows) is
developer-facing only and does not change any package's public API._

---

## MCET_264 - current

All five published packages move `1.0.0` → `1.1.0` in lockstep. Entries below are
changes **relative to 1.0.0**; the headline additions land in `sfmc_iam` and
`sfmc_marketingcloudsdk`.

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
