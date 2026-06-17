# Spec: Cross-Platform Parity Fixes (2026-06-17 audit)

Source: `audit-parity-flow` run `6b850e06-5e09-42f5-a65b-b7957a329a77`
(2026-06-17). Five packages audited (sfmc_core, sfmc_iam, sfmc_push,
sfmc_mobileappmessaging, sfmc_marketingcloudsdk). This spec implements
**all** actionable findings, prioritized by user impact.

> Guiding principle for every change: method-channel names, argument
> keys, and response payload shapes must be **identical** across the
> Dart / iOS / Android layers. Add tests at the layer you change.

---

## P0 — `sfmc_push`: iOS never emits `pushTokenStream` (functional bug)

**Problem.** Dart exposes `PushModule.pushTokenStream` over the
EventChannel `sfmc/push_events`. Android registers that EventChannel
(`SfmcPushPlugin.kt` `onAttachedToEngine`) and a
`registerTokenRefreshListener` that pushes new tokens into a
`TokenStreamHandler` sink. **iOS registers neither** — `SfmcPushPlugin.swift`
sets up only the `sfmc/push` method channel. As a result, on iOS the
stream never emits and consumers silently get nothing.

**Reference implementation (Android, already correct):**
- `packages/sfmc_push/android/.../SfmcPushPlugin.kt`
  - `eventChannel = EventChannel(binding.binaryMessenger, "sfmc/push_events")`
  - `TokenStreamHandler` (onListen/onCancel manage the sink; `send` posts to main).
  - `handleRequestSdk` registers the refresh listener exactly once, guarded by a
    `synchronized(this)` + `tokenListenerRegistered` flag to avoid duplicate
    emissions when `requestSdk` callbacks fire on concurrent threads.

**iOS work (`packages/sfmc_push/ios/Classes/SfmcPushPlugin.swift`):**
1. In `register(with:)`, create a `FlutterEventChannel` named
   `sfmc/push_events` and set a stream handler (a `NSObject` conforming to
   `FlutterStreamHandler`) that retains the `FlutterEventSink` between
   `onListen`/`onCancel`.
2. When the push SDK is ready, register for device-token refresh using the
   PushFeatureSDK's token-refresh / device-token API and forward the new
   token into the event sink on the main queue. Discover the correct
   PushFeatureSDK API (e.g. a token-refresh delegate/callback or
   `deviceToken()` re-read on registration) — do **not** guess a symbol that
   doesn't compile.
3. Register the listener **exactly once** (mirror Android's idempotency
   guard) so a second `requestPushSdk` call can't double-register.
4. Emit `String?` to match the Dart `Stream<String?>` and Android sink type.

**Tests / verification:**
- Dart unit test: `pushTokenStream` yields values pushed over a mocked
  `sfmc/push_events` EventChannel (platform-agnostic, guards the Dart side).
- iOS: confirm the EventChannel name string is `sfmc/push_events` (must match
  Dart and Android byte-for-byte) and the plugin compiles against PushFeatureSDK.
- Do not regress the existing method-channel handlers.

---

## P1 — `sfmc_core`: iOS SDK-readiness timing drift (behavioral)

**Problem.** For several methods Android waits for the SDK-ready callback
before resolving, while iOS calls `result(nil)` immediately, so the Dart
Future resolves before the operation is actually applied. Affected:
- `requestSfmcSdk` (`SfmcCorePlugin.swift:44` — immediate vs Android
  `SFMCSdkReadyListener`).
- `track` (`:207`) and `sendImmediate` (`:219`) — confirm whether they
  execute before the SDK is ready.
- `getAttributes` — iOS returns `[:]` when nil; Android returns
  `.toMap()`. Align the empty/nil response shape (prefer the shape Dart's
  `getAttributes` → `Map?` and existing tests expect).

**Work (`packages/sfmc_core/ios/Classes/SfmcCorePlugin.swift`):** route the
affected methods through the SDK-ready callback (as the other iOS handlers
already do) so `result(...)` fires only after the operation is applied,
matching Android semantics. Keep method names and arg keys unchanged.

**Tests:** add/extend iOS handler tests asserting the result is delivered
after the SDK-ready closure runs. Verify Dart-side behavior is unchanged.

---

## P2 — `sfmc_marketingcloudsdk`: native delete aliases not in Dart

**Problem.** iOS (`SfmcMcPlugin.swift:93,97`) and Android
(`SfmcMcPlugin.kt:89,91`) both accept `deleteMessage` / `deleteAllMessages`
as aliases for `markMessageDeleted` / `markAllMessagesDeleted`, but Dart
never exposes them. Not a functional gap (aliases map to existing
handlers), but the native surface is wider than Dart.

**Decision required by implementer — pick the lower-risk option and state
it in the PR:**
- (a) **Expose** `deleteMessage(id)` / `deleteAllMessages()` in
  `mc.dart` invoking the existing native alias method strings, with Dart
  tests; **or**
- (b) **Remove** the unused native aliases so all three layers expose the
  same surface.

Prefer (a) if there's any chance external callers already invoke the
aliases; prefer (b) if the aliases are dead. Keep names/arg keys identical
across whichever layers remain.

Also align the two **minor serialization source diffs** noted in the audit
(no output-shape change required, document only): iOS coalesces
`messageDeleted|deleted` for the `deleted` key, and parses `customKeys`
from a `[{key,value}]` array vs Android's native map. Confirm both produce
the identical Dart-facing payload; add a serialization test pinning the
shared output shape.

---

## P3 — `sfmc_iam`: `showInAppMessage` completion timing (behavioral, low)

**Problem.** iOS resolves `result(nil)` inside the `requestSdk` callback
after the message is shown; confirm Android resolves with equivalent
timing. If they differ, align iOS/Android so the Dart Future resolves at
the same logical point. Single method, no arg-key drift. Lowest priority —
only adjust if a genuine timing mismatch is confirmed.

---

## Out of scope
- `sfmc_mobileappmessaging`: audit found **no drift**. No changes.

## Acceptance
- `melos run analyze` and `melos run test` (or per-package equivalents) pass.
- Each changed package keeps channel names + arg keys + payload shapes
  identical across Dart/iOS/Android.
- The P0 iOS push EventChannel is registered and emits token updates.
