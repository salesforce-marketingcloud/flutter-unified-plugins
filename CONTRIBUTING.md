# Contributing Guide For Salesforce Unified Flutter Plugin

This page lists the operational governance model of this project, as well as the recommendations and requirements for how to best contribute to the Salesforce Unified Flutter Plugin. We strive to obey these as best as possible. As always, thanks for contributing – we hope these guidelines make it easier and shed some light on our approach and processes.

# Governance Model

## Salesforce Sponsored

The intent and goal of open sourcing this project is to increase the contributor and user base. However, only Salesforce employees will be given `admin` rights and will be the final arbiters of what contributions are accepted or not.

# Getting started

Please take a look at the [README](README.md) for setup instructions and links to the official Marketing Cloud SDK integration guides.

## Testing and coverage

Bootstrap from the repository root (`melos bootstrap`), then run:

```bash
melos run test              # Dart unit tests in every package with test/
melos run test:coverage     # Same tests with per-package LCOV line coverage
melos run analyze
melos run format
```

For a focused inbox run:

```bash
cd packages/sfmc_inbox
flutter test --coverage
# Optional, if LCOV is installed:
lcov --summary coverage/lcov.info
```

Each tested package writes `coverage/lcov.info` in its own directory; the example
writes `example/coverage/lcov.info`. This is a local coverage command; CI coverage
collection and report uploads are deferred to a later ticket. Generated reports
are not committed.
Do not merge the example and package reports without normalizing source paths
and deduplicating library entries: an example can cover the same dependency code.

### Coverage scope and review expectations

Use 90% line coverage as a review goal for changed bridge/model code.
Cover behavior and failure paths, not just the percentage: argument validation,
nested native-payload parsing and round trips, initialization success/failure,
multiple consumers, registration/unregistration, detach/re-attach, and refresh
callback lifetime. Follow GIVEN/WHEN/THEN structure in new regression tests.

`flutter test --coverage` produces Dart line coverage. It does not measure Kotlin,
Swift, the native SDK implementation, or on-device integration. CI currently
requires passing Dart tests; **no coverage reports are collected or uploaded and
no numeric coverage threshold is enforced**. Review coverage changes explicitly.

### Native test suites

From the repository root, run the inbox Android tests through the example host:

```bash
cd example/android
./gradlew :sfmc_inbox:test
```

The example's Gradle daemon criteria select Java 21, required by SDK 36
Robolectric tests. `:sfmc_inbox:test` executes Debug, Profile, and Release unit-test
variants. The inbox package does not have its own Gradle wrapper or standalone
settings project, so use the example host instead of `-p packages/sfmc_inbox/android`.
These tests cover native serialization, handler errors, worker dispatch, and
refresh/listener cleanup. Tests using Android stub defaults do not validate a
real Android main Looper or the native network/storage integration.

For iOS, prepare the example (`flutter pub get` from `example`, then `pod install`
from `example/ios`), choose an installed simulator, and run the XCTest target:

```bash
xcrun simctl list devices available
xcodebuild test \
  -workspace example/ios/Runner.xcworkspace \
  -scheme Runner \
  -destination 'platform=iOS Simulator,id=<simulator-udid>' \
  -only-testing:sfmc_inboxTests \
  -enableCodeCoverage YES \
  -resultBundlePath /tmp/sfmc-inbox-tests.xcresult
```

Use a fresh result-bundle path on each run. Native XCTest coverage is contained
in the `.xcresult` bundle and is separate from the Dart LCOV reports. A successful
`build-for-testing` compiles the tests but does not execute them; report simulator
launch failures separately from test results.

The current `.github/workflows/ci.yml` job runs Dart formatting, analysis, and
Dart tests only. Coverage collection/reporting is deferred; automatic Gradle/XCTest
jobs and native coverage
publication remain tracked in [the native CI follow-up](https://gus.lightning.force.com/lightning/r/ADM_Work__c/a07EE00002sZn1fYAC/view).
Adding native test sources does not enable those CI jobs.

### Inbox payload parity

The serializers map the shared SDK fields to Dart strings, integers, booleans,
lists, and maps. `messageType` uses native index/raw integer values; supported
sources map to `MCE`, `MAM`, and `INBOX`. The iOS SDK's `source`, `audienceType`,
and `InboxAction.type` properties are strings, so those fields do not pass raw
Swift enums to Flutter's codec. Dates are formatted as strings before delivery.
The notification dictionary originates from native JSON data; it is not forwarded
as an opaque SDK object.

Parity is for the documented common contract, not identical map keys in every
case. See [the field comparison](packages/sfmc_inbox/README.md#platform-differences).
Notable remaining differences to account for in fixtures and client code:

- iOS emits `countInBadge`; Android does not. Android additionally supplies
  notification `channelId` and `visibility`. Notification `category` is forwarded
  on Android only when its raw payload includes `category`; there is no typed
  Android category property.
- Both bridges expose notification `richFeatures` as JSON-compatible values.
  Android uses the SDK model's canonical `toJson()` and recursively converts JSON
  objects/arrays into maps/lists, including nested templates and buttons. iOS
  forwards the native `_rf` JSON value under that key. Native-supported content
  can still differ; no raw SDK rich-feature object is passed to the Flutter codec.
- Empty message-level custom-key maps and button lists are omitted on both
  platforms. Notification custom-key maps can still be absent on iOS while
  Android provides `{}`. Android custom keys are string-valued; iOS custom keys
  can contain other JSON values. Avoid assuming equal value types.
- Unknown source fallbacks preserve platform-native names; only the three
  documented source constants are normalized across both platforms.

Serializer tests should round-trip representative output through Flutter's
standard message codec and assert nested values, not just compare field names.
Keep platform extensions separate from shared-field equality assertions. Do not
claim the payloads are fully identical until the differences above are resolved
or explicitly accepted as supported platform extensions.

# Issues, requests & ideas

Use GitHub Issues page to submit issues, enhancement requests and discuss ideas.

### Bug Reports and Fixes
-  If you find a bug, please search for it in the [Issues](https://github.com/salesforce-marketingcloud/flutter-unified-plugins/issues), and if it isn't already tracked,
   [create a new issue](https://github.com/salesforce-marketingcloud/flutter-unified-plugins/issues/new). Fill out the "Bug Report" section of the issue template. Even if an Issue is closed, feel free to comment and add details, it will still
   be reviewed.
-  Issues that have already been identified as a bug (note: able to reproduce) will be labelled `bug`.
-  If you'd like to submit a fix for a bug, [send a Pull Request](#creating-a-pull-request) and mention the Issue number.
  -  Include tests that isolate the bug and verifies that it was fixed.

### New Features
-  If you'd like to add new functionality to this project, describe the problem you want to solve in a [new Issue](https://github.com/salesforce-marketingcloud/flutter-unified-plugins/issues/new).
-  Issues that have been identified as a feature request will be labelled `enhancement`.
-  If you'd like to implement the new feature, please wait for feedback from the project
   maintainers before spending too much time writing the code. In some cases, `enhancement`s may
   not align well with the project objectives at the time.

### Tests, Documentation, Miscellaneous
-  If you'd like to improve the tests, you want to make the documentation clearer, you have an
   alternative implementation of something that may have advantages over the way it's currently
   done, or you have any other change, we would be happy to hear about it!
  -  If it's a trivial change, go ahead and [send a Pull Request](#creating-a-pull-request) with the changes you have in mind.
  -  If not, [open an Issue](https://github.com/salesforce-marketingcloud/flutter-unified-plugins/issues/new) to discuss the idea first.

If you're new to our project and looking for some way to make your first contribution, look for
Issues labelled `good first contribution`.

# Versioning

Each `sfmc_*` package follows [Semantic Versioning](https://semver.org/) and is
versioned independently; a package that does not change keeps its version.

- **Major** (`x.0.0`): breaking changes. Removing or renaming a public API,
  changing a signature, return type or default behavior that callers rely on, or
  moving functionality to another package.
- **Minor** (`1.x.0`): additive changes only, such as new APIs or new optional
  parameters. Existing app code keeps compiling and behaving the same.
- **Patch** (`1.1.x`): backward-compatible bug fixes with no API change.

When you bump a package version:

- Update `version:` in the package `pubspec.yaml`; the podspec reads it from there.
- Update the `sfmc_core` constraint (for example `sfmc_core: ^1.2.0`) in the
  dependent packages when they need the new `sfmc_core` version.
- Add an entry under that package in [CHANGELOG.md](CHANGELOG.md), and mark
  breaking changes with **Breaking:** together with migration steps.

# Contribution Checklist

- [x] Clean, simple, well styled code
- [x] Commits should be atomic and messages must be descriptive. Related issues should be mentioned by Issue number.
- [x] Comments
  - Module-level & function-level comments.
  - Comments on complex blocks of code or algorithms (include references to sources).
- [x] Tests
  - The test suite, if provided, must be complete and pass
  - Increase code coverage, not versa.
- [x] Dependencies
  - Minimize number of dependencies.
  - Prefer Apache 2.0, BSD3, MIT, ISC and MPL licenses.
- [x] Reviews
  - Changes must be approved via peer code review

# Creating a Pull Request

1. **Ensure the bug/feature was not already reported** by searching on GitHub under Issues.  If none exists, create a new issue so that other contributors can keep track of what you are trying to add/fix and offer suggestions (or let you know if there is already an effort in progress).
2. **Clone** the forked repo to your machine.
3. **Create** a new branch to contain your work (e.g. `git br fix-issue-11`)
4. **Commit** changes to your own branch.
5. **Push** your work back up to your fork. (e.g. `git push fix-issue-11`)
6. **Submit** a Pull Request against the `master` branch and refer to the issue(s) you are fixing. Try not to pollute your pull request with unintended changes. Keep it simple and small.
7. **Sign** the Salesforce CLA (you will be prompted to do so when submitting the Pull Request)

> **NOTE**: Be sure to [sync your fork](https://help.github.com/articles/syncing-a-fork/) before making a pull request.

# Contributor License Agreement ("CLA")
In order to accept your pull request, we need you to submit a CLA. You only need
to do this once to work on any of Salesforce's open source projects.

Complete your CLA here: <https://cla.salesforce.com/sign-cla>

# Issues
We use GitHub issues to track public bugs. Please ensure your description is
clear and has sufficient instructions to be able to reproduce the issue.

# Code of Conduct
Please follow our [Code of Conduct](CODE_OF_CONDUCT.md).

# License
By contributing your code, you agree to license your contribution under the terms of our project [LICENSE](LICENSE.md) and to sign the [Salesforce CLA](https://cla.salesforce.com/sign-cla)
