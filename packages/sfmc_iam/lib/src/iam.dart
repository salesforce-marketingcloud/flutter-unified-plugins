// Copyright 2026 Salesforce, Inc
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
// this list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
// this list of conditions and the following disclaimer in the documentation
// and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its contributors
// may be used to endorse or promote products derived from this software without
// specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
// ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
// LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
// CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
// SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
// INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
// CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
// ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
// POSSIBILITY OF SUCH DAMAGE.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Lifecycle phase of an in-app message, as reported by
/// [IamModule.inAppMessageEvents].
enum InAppMessageEventType {
  /// The SDK is about to display a message. Whether it is actually shown
  /// depends on the decision handler configured via
  /// [IamModule.setInAppMessageDecisionHandler].
  shouldShow,

  /// A message has been displayed on screen.
  didShow,

  /// A message has been dismissed.
  didClose,
}

/// A lifecycle event emitted while an in-app message is presented.
///
/// Example:
/// ```dart
/// IamModule.inAppMessageEvents.listen((event) {
///   switch (event.type) {
///     case InAppMessageEventType.shouldShow:
///       // About to display: consult custom rules if needed.
///       break;
///     case InAppMessageEventType.didShow:
///       // Message is now on screen: record impression.
///       break;
///     case InAppMessageEventType.didClose:
///       // Message dismissed: record close.
///       break;
///   }
///   debugPrint('IAM ${event.type.name}: ${event.message.id}');
/// });
/// ```
class InAppMessageEvent {
  const InAppMessageEvent({required this.type, required this.message});

  /// The lifecycle phase this event represents.
  final InAppMessageEventType type;

  /// The in-app message the event refers to.
  final InAppMessage message;

  /// Builds an event from the raw platform-channel map.
  factory InAppMessageEvent.fromMap(Map<String, dynamic> map) {
    final messageMap = map['message'];
    final raw = map['type'];
    final type = InAppMessageEventType.values.firstWhere(
      (t) => t.name == raw,
      orElse: () {
        assert(() {
          debugPrint('sfmc_iam: unknown InAppMessageEventType "$raw", '
              'falling back to shouldShow');
          return true;
        }());
        return InAppMessageEventType.shouldShow;
      },
    );
    return InAppMessageEvent(
      type: type,
      message: InAppMessage.fromMap(
        messageMap is Map ? Map<String, dynamic>.from(messageMap) : const {},
      ),
    );
  }
}

/// An image or video attached to an [InAppMessage].
///
/// Example:
/// ```dart
/// final media = message.media;
/// if (media != null) {
///   debugPrint('media url=${media.url} alt=${media.altText}');
/// }
/// ```
class InAppMessageMedia {
  const InAppMessageMedia({this.url, this.altText, this.aspectRatio});

  /// The media's source URL.
  final String? url;

  /// Alternate text describing the media.
  final String? altText;

  /// The media's aspect ratio (e.g. `"16:9"`).
  final String? aspectRatio;

  /// Builds media from the raw platform-channel map.
  factory InAppMessageMedia.fromMap(Map<String, dynamic> map) {
    return InAppMessageMedia(
      url: map['url'] as String?,
      altText: map['altText'] as String?,
      aspectRatio: map['aspectRatio'] as String?,
    );
  }
}

/// A tappable button rendered within an [InAppMessage].
///
/// Example:
/// ```dart
/// for (final button in message.buttons) {
///   debugPrint('${button.index}: ${button.text} -> ${button.action}');
/// }
/// ```
class InAppMessageButton {
  const InAppMessageButton({
    this.id,
    this.index,
    this.text,
    this.action,
    this.backgroundColor,
  });

  /// The button's identifier.
  final String? id;

  /// The button's position within the message, starting at 0.
  final int? index;

  /// The button's display label.
  final String? text;

  /// The action invoked when the button is tapped (e.g. a URL).
  final String? action;

  /// The button's background color, as a hex string (e.g. `"#FF0000"`).
  final String? backgroundColor;

  /// Builds a button from the raw platform-channel map.
  factory InAppMessageButton.fromMap(Map<String, dynamic> map) {
    return InAppMessageButton(
      id: map['id'] as String?,
      index: (map['index'] as num?)?.toInt(),
      text: map['text'] as String?,
      action: map['action'] as String?,
      backgroundColor: map['backgroundColor'] as String?,
    );
  }
}

/// A cross-platform view of an SFMC in-app message.
///
/// The fields are the subset reliably available on both Android
/// (`InAppMessage`) and iOS (`InAppMessageDetails`); anything present on only
/// one platform — or absent from a given message — arrives as `null`. Color
/// values are the raw hex strings supplied by the SDK.
///
/// Example:
/// ```dart
/// IamModule.setInAppMessageDecisionHandler((InAppMessage message) {
///   debugPrint('id=${message.id} title=${message.title} type=${message.type}');
///   return message.id != 'blocked-id';
/// });
/// ```
class InAppMessage {
  const InAppMessage({
    required this.id,
    this.type,
    this.title,
    this.body,
    this.media,
    this.backgroundColor,
    this.windowColor,
    this.startDateUtc,
    this.endDateUtc,
    this.buttons = const [],
  });

  /// The message's identifier. Always present.
  final String id;

  /// The message layout type (e.g. `"modal"`, `"full"`, `"bannerTop"`), using
  /// the SDK's enum name. `null` if the type is unknown.
  final String? type;

  /// The message's title text.
  final String? title;

  /// The message's body text.
  final String? body;

  /// The message's media (image/video), if any.
  final InAppMessageMedia? media;

  /// The message's background color, as a hex string.
  final String? backgroundColor;

  /// The surrounding window/scrim color, as a hex string.
  final String? windowColor;

  /// The UTC instant from which the message is eligible to display.
  final DateTime? startDateUtc;

  /// The UTC instant after which the message is no longer eligible to display.
  final DateTime? endDateUtc;

  /// The message's buttons, in display order. Empty if none.
  final List<InAppMessageButton> buttons;

  /// Builds a message from the raw platform-channel map.
  factory InAppMessage.fromMap(Map<String, dynamic> map) {
    final mediaMap = map['media'];
    final buttonsList = map['buttons'];
    return InAppMessage(
      id: (map['id'] ?? '').toString(),
      type: map['type'] as String?,
      title: map['title'] as String?,
      body: map['body'] as String?,
      media: mediaMap is Map
          ? InAppMessageMedia.fromMap(Map<String, dynamic>.from(mediaMap))
          : null,
      backgroundColor: map['backgroundColor'] as String?,
      windowColor: map['windowColor'] as String?,
      startDateUtc: _dateFromMillis(map['startDateUtc']),
      endDateUtc: _dateFromMillis(map['endDateUtc']),
      buttons: buttonsList is List
          ? buttonsList
              .whereType<Map>()
              .map((b) =>
                  InAppMessageButton.fromMap(Map<String, dynamic>.from(b)))
              .toList(growable: false)
          : const [],
    );
  }

  static DateTime? _dateFromMillis(Object? value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }
    return null;
  }
}

/// Decides whether an in-app message should be displayed.
///
/// Receives the full [InAppMessage] so the app can base its decision on more
/// than the id. Returns (or completes with) `true` to display the message,
/// `false` to suppress it. See [IamModule.setInAppMessageDecisionHandler].
typedef InAppMessageDecisionHandler = FutureOr<bool> Function(
    InAppMessage message);

/// Flutter bridge for SFMC In-App Messaging.
class IamModule {
  static const MethodChannel _channel = MethodChannel('sfmc/iam');
  static const EventChannel _eventChannel = EventChannel('sfmc/iam_events');
  static Stream<InAppMessageEvent>? _inAppMessageEvents;
  static _IamLifecycleObserver? _lifecycleObserver;

  static InAppMessageDecisionHandler? _decisionHandler;
  static bool _methodCallHandlerSet = false;

  /// Registers a lifecycle observer (once) so cached streams and the method
  /// call handler are released when the app is detached, avoiding leaks and
  /// stale listeners across the Flutter engine lifecycle (e.g. add-to-app
  /// re-attach).
  static void _ensureLifecycleObserver() {
    if (_lifecycleObserver != null) return;
    final observer = _IamLifecycleObserver();
    WidgetsBinding.instance.addObserver(observer);
    _lifecycleObserver = observer;
  }

  /// Releases the cached event stream and unregisters the method call handler.
  /// Invoked when the app is detached from the engine.
  static void _disposeLifecycle() {
    _inAppMessageEvents = null;
    _decisionHandler = null;
    if (_methodCallHandlerSet) {
      _methodCallHandlerSet = false;
      _channel.setMethodCallHandler(null);
    }
    if (_lifecycleObserver != null) {
      WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
      _lifecycleObserver = null;
    }
  }

  /// Requests the SFMC In-App Messaging SDK module. Call this before using
  /// any other IAM methods.
  static Future<void> requestSdk() async {
    await _channel.invokeMethod('requestIamSdk');
  }

  /// Registers a handler that decides, per message, whether the SDK should
  /// display an in-app message — giving the app the final say over the native
  /// `shouldShowMessage`/`shouldShow` delegate.
  ///
  /// **Why the defer-then-show model.** The SDK's native `shouldShow` callback
  /// is synchronous and expects a `bool` immediately, but a Dart handler is
  /// reached over an asynchronous method channel — the native thread cannot
  /// block waiting for a Dart reply without deadlocking the UI. To bridge this
  /// gap, when a handler is registered the SDK is told *not* to show the
  /// message immediately; the [handler] is then invoked with the full
  /// [InAppMessage], and if it returns `true` the message is re-displayed via
  /// the same path as [showInAppMessage]. The visible effect is that an
  /// approved message appears a few milliseconds later than it would natively.
  /// This delay is inherent to the sync-vs-async bridge, not a plugin
  /// limitation.
  ///
  /// Pass `null` to clear the handler and restore default SDK behavior (every
  /// message shows immediately).
  ///
  /// **Thread safety:** If the handler becomes `null` during a native callback
  /// (race condition), the message will be shown by default. This fail-open
  /// behavior ensures messages aren't permanently suppressed due to timing
  /// issues.
  static Future<void> setInAppMessageDecisionHandler(
      InAppMessageDecisionHandler? handler) async {
    _decisionHandler = handler;
    if (handler != null) {
      _ensureLifecycleObserver();
      if (!_methodCallHandlerSet) {
        _channel.setMethodCallHandler(_handleNativeCall);
        _methodCallHandlerSet = true;
      }
    } else if (_methodCallHandlerSet) {
      _methodCallHandlerSet = false;
      _channel.setMethodCallHandler(null);
    }
    await _channel.invokeMethod(
        'setInAppMessageDecisionEnabled', {'enabled': handler != null});
  }

  /// Dispatches calls the native side makes back into Dart. Currently only
  /// `onShouldShowInAppMessage` is handled, returning the app's decision.
  ///
  /// Returns `true` (show message) if the handler is null, which can happen if
  /// the handler was cleared between native invocation and Dart execution. This
  /// fail-open behavior prevents messages from being permanently suppressed.
  static Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onShouldShowInAppMessage') {
      final handler = _decisionHandler;
      if (handler == null) {
        return true; // Fail-open: show message if handler is gone
      }
      final message = InAppMessage.fromMap(
          Map<String, dynamic>.from(call.arguments as Map));
      return await handler(message);
    }
    return null;
  }

  /// Displays a specific in-app message by its identifier.
  ///
  /// [id] The identifier of the in-app message to display. Must be non-empty;
  /// empty ids are rejected before the platform call because the native SDKs
  /// treat them as invalid and would silently no-op.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/inappmessagingfeaturemodule/com.salesforce.marketingcloud.inappmessagingfeature/-in-app-message-manager/show-message.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InAppMessagingFeatureSdk/1.0/Classes/InAppMessagingFeature.html#/c:@CM@InAppMessagingFeatureSDK@objc(cs)SFInAppMessagingFeature(im)showInAppMessageWithMessageId:).
  static Future<void> showInAppMessage(String id) async {
    assert(id.isNotEmpty, 'InAppMessage id must be non-empty');
    await _channel.invokeMethod('showInAppMessage', {'id': id});
  }

  /// A broadcast stream of in-app message lifecycle events
  /// ([InAppMessageEventType.shouldShow], [InAppMessageEventType.didShow],
  /// [InAppMessageEventType.didClose]).
  ///
  /// Use [setInAppMessageDecisionHandler] to control which messages display,
  /// or observe [InAppMessageEventType.shouldShow] events to track display
  /// attempts and cache message ids for later display via [showInAppMessage].
  static Stream<InAppMessageEvent> get inAppMessageEvents {
    _ensureLifecycleObserver();
    _inAppMessageEvents ??= _eventChannel.receiveBroadcastStream().map(
        (event) =>
            InAppMessageEvent.fromMap(Map<String, dynamic>.from(event as Map)));
    return _inAppMessageEvents!;
  }

  /// Sets the font used to render in-app messages, by font name.
  ///
  /// On Android the name is resolved with `Typeface.create`; on iOS it is the
  /// PostScript name passed to `setInAppMessageFont`. Pass `null` to revert to
  /// the system default.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/inappmessagingfeaturemodule/com.salesforce.marketingcloud.inappmessagingfeature/-in-app-message-manager/set-typeface.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InAppMessagingFeatureSdk/1.0/Classes/InAppMessagingFeature.html#/c:@CM@InAppMessagingFeatureSDK@objc(cs)SFInAppMessagingFeature(im)setInAppMessageFontWithName:).
  static Future<void> setInAppMessageFont(String? fontName) async {
    await _channel.invokeMethod('setInAppMessageFont', {'fontName': fontName});
  }

  /// Sets the status bar color of the in-app message activity.
  ///
  /// [colorArgb] A packed 32-bit ARGB color value (e.g. `0xFF0000FF`).
  ///
  /// Android only — iOS does not expose a public status-bar setter for in-app
  /// messages and the call is a no-op there.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/inappmessagingfeaturemodule/com.salesforce.marketingcloud.inappmessagingfeature/-in-app-message-manager/set-status-bar-color.html).
  static Future<void> setStatusBarColor(int colorArgb) async {
    await _channel.invokeMethod('setStatusBarColor', {'color': colorArgb});
  }

  /// Resets all cached state between tests: the cached [inAppMessageEvents]
  /// stream, the decision handler, the channel's method-call handler
  /// registration, and the lifecycle observer. Delegates to the same
  /// teardown the SDK runs on app detach ([_disposeLifecycle]), so tests
  /// exercise the identical cleanup path production relies on. Not part of
  /// the public API surface — for test isolation only.
  @visibleForTesting
  static void resetForTesting() {
    _disposeLifecycle();
  }
}

/// Observes app lifecycle and releases [IamModule]'s cached stream, decision
/// handler, and method-call registration when the app is detached from the
/// engine.
class _IamLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      IamModule._disposeLifecycle();
    }
  }
}
