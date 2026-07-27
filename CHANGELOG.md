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

## 1.1.0 — current

Baseline for all five packages: `sfmc_core`, `sfmc_push`, `sfmc_iam`,
`sfmc_marketingcloudsdk`, `sfmc_mobileappmessaging`.

### `sfmc_core` — 1.1.0

- Identity, custom attributes, structured events (`CustomEvent`, `CartEvent`,
  `CatalogObjectEvent`, `OrderEvent`), and SDK logging.
- Flutter lifecycle detach guard for add-to-app scenarios.

### `sfmc_push` — 1.1.0

- Push registration, enable/disable, token retrieval, and a push-token stream.

### `sfmc_iam` — 1.1.0

- In-App Messaging lifecycle events, decision handler, and programmatic display.

### `sfmc_marketingcloudsdk` — 1.1.0

- MarketingCloud Engagement: inbox, tags, attributes, analytics, registration,
  location/proximity, and signed strings.

### `sfmc_mobileappmessaging` — 1.1.0

- MobileAppMessaging: in-app + conversations toggles, user info, and registration.

### Native SDK versions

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
