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
import 'package:meta/meta.dart';
import 'package:sfmc_core/sfmc_core.dart';

import 'types.dart';

/// Inbox module for the Salesforce Marketing Cloud SDK.
///
/// Provides access to inbox messaging functionality including message retrieval,
/// message management (read/delete), and response listener registration.
///
/// Usage:
/// ```dart
/// final api = await InboxModule.requestSdk();
/// final messages = await api.getAllMessages();
/// ```
class InboxModule {
  static const MethodChannel _channel = MethodChannel('sfmc/inbox');
  static const EventChannel _eventChannel = EventChannel('sfmc/inbox_events');
  static const EventChannel _refreshEventChannel =
      EventChannel('sfmc/inbox_refresh_events');

  static InboxApi? _api;
  static Future<InboxApi>? _pendingApi;
  static Stream<InboxResponseEvent>? _eventStream;
  static Stream<InboxRefreshEvent>? _refreshEventStream;
  static SfmcDetachHandle? _detachHandle;

  /// Registers a lifecycle observer (once) so cached state is released when the
  /// app is detached from the engine (e.g. add-to-app re-attach).
  static void _ensureLifecycleObserver() {
    _detachHandle ??= registerDetachGuard(_disposeLifecycle);
  }

  static Future<void> _disposeLifecycle() async {
    _api = null;
    _pendingApi = null;
    _eventStream = null;
    _refreshEventStream = null;
    _detachHandle?.cancel();
    _detachHandle = null;
  }

  /// Requests the Inbox SDK and returns the API interface.
  ///
  /// Concurrent callers share one native request. The result is cached once it
  /// succeeds; a failed request is not cached, so the next call retries.
  ///
  /// Throws a [PlatformException] with code:
  /// - `E_INBOX_UNAVAILABLE` when the Inbox feature is not configured or the
  ///   plugin is detached.
  /// - `E_INBOX_INIT_FAILED` when the Inbox feature failed to initialize.
  /// - `E_INBOX_ERROR` for any other native error.
  ///
  /// On iOS, the native SDK queues the request until the SDK is operational,
  /// so this future does not complete until `SFMCSdk.initializeSdk` finishes.
  static Future<InboxApi> requestSdk() {
    final api = _api;
    if (api != null) return Future.value(api);
    return _pendingApi ??= _requestSdk();
  }

  static Future<InboxApi> _requestSdk() async {
    _ensureLifecycleObserver();
    try {
      await _channel.invokeMethod('requestInboxSdk');
      return _api = InboxApi._();
    } finally {
      _pendingApi = null;
    }
  }

  /// Stream of inbox message changes from the native SDK.
  ///
  /// Each event carries the batch the native SDK delivered for one producer
  /// ([InboxResponseEvent.source]). The batch may be partial or empty and is
  /// not the merged inbox; call [InboxApi.getAllMessages] for the full list.
  /// Events fire on successful updates only.
  ///
  /// Events are delivered only while a native listener is registered with
  /// [InboxApi.registerInboxResponseListener]. There is a single native
  /// listener shared by all subscribers; calling
  /// [InboxApi.unregisterInboxResponseListener] stops events for everyone.
  ///
  /// ```dart
  /// final api = await InboxModule.requestSdk();
  /// await api.registerInboxResponseListener();
  /// final sub = InboxModule.events.listen((event) async {
  ///   // event.messages is one producer's batch; re-read the merged inbox.
  ///   final all = await api.getAllMessages();
  ///   print('${event.source} changed; ${all.length} messages');
  /// });
  /// ```
  static Stream<InboxResponseEvent> get events {
    _ensureLifecycleObserver();
    return _eventStream ??= _eventChannel.receiveBroadcastStream().map(
        (event) => InboxResponseEvent.fromMap(
            Map<String, dynamic>.from(event as Map)));
  }

  /// Stream of refresh outcomes on Android and iOS.
  ///
  /// Every outcome of [InboxApi.refreshInbox] is emitted here: one per
  /// operational producer (`MCE` / `MAM`), or a single `(false, "INBOX")` when
  /// the refresh is refused (already pending, inbox disabled, or no sources).
  /// Outcomes carry no messages.
  ///
  /// ```dart
  /// InboxModule.refreshEvents.listen((event) {
  ///   print('refresh from ${event.source}: ${event.success}');
  /// });
  /// ```
  static Stream<InboxRefreshEvent> get refreshEvents {
    _ensureLifecycleObserver();
    return _refreshEventStream ??= _refreshEventChannel
        .receiveBroadcastStream()
        .map((event) =>
            InboxRefreshEvent.fromMap(Map<String, dynamic>.from(event as Map)));
  }

  /// Resets the module state for testing purposes.
  @visibleForTesting
  static void resetForTesting() {
    _api = null;
    _pendingApi = null;
    _eventStream = null;
    _refreshEventStream = null;
    _detachHandle?.cancel();
    _detachHandle = null;
  }
}

/// API for interacting with the Salesforce Marketing Cloud Inbox feature.
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html)
class InboxApi {
  InboxApi._();

  /// Refreshes inbox messages from the server.
  ///
  /// Completes with the `success` flag of the FIRST native outcome. The native
  /// SDK reports one outcome per operational producer (`MCE` / `MAM`), each
  /// carrying only `(success, source)` and no messages. Every outcome,
  /// including later ones, is emitted on [InboxModule.refreshEvents]. Updated
  /// messages arrive on [InboxModule.events] or via [getAllMessages].
  ///
  /// Completes with `false` when:
  /// - another refresh is still pending (the SDK refuses it with `INBOX`);
  /// - the inbox is disabled or no source is operational.
  ///
  /// Calls are not coalesced and the SDK has no timeout. An outcome that
  /// arrives late from an earlier refresh is still emitted on
  /// [InboxModule.refreshEvents].
  ///
  /// ```dart
  /// final ok = await api.refreshInbox();
  /// if (ok) {
  ///   final messages = await api.getAllMessages();
  /// }
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/refresh-inbox.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)refreshMessages:)
  Future<bool> refreshInbox() async {
    final result =
        await InboxModule._channel.invokeMethod<bool>('refreshInbox');
    return result ?? false;
  }

  /// Returns all inbox messages.
  ///
  /// ```dart
  /// final messages = await api.getAllMessages();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-messages.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getAllMessages)
  Future<List<InboxMessage>> getAllMessages() async {
    final result = await InboxModule._channel.invokeMethod('getAllMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns all unread inbox messages.
  ///
  /// ```dart
  /// final unread = await api.getUnreadMessages();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-unread-messages.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getUnreadMessages)
  Future<List<InboxMessage>> getUnreadMessages() async {
    final result = await InboxModule._channel.invokeMethod('getUnreadMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns all read inbox messages.
  ///
  /// ```dart
  /// final read = await api.getReadMessages();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-read-messages.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getReadMessages)
  Future<List<InboxMessage>> getReadMessages() async {
    final result = await InboxModule._channel.invokeMethod('getReadMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns all deleted inbox messages.
  ///
  /// ```dart
  /// final deleted = await api.getDeletedMessages();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-deleted-messages.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getDeletedMessages)
  Future<List<InboxMessage>> getDeletedMessages() async {
    final result =
        await InboxModule._channel.invokeMethod('getDeletedMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Returns the total count of all inbox messages.
  ///
  /// ```dart
  /// final total = await api.getMessageCount();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-message-count.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getAllMessagesCount)
  Future<int> getMessageCount() async {
    final result =
        await InboxModule._channel.invokeMethod<int>('getMessageCount');
    return result ?? 0;
  }

  /// Returns the count of unread inbox messages.
  ///
  /// ```dart
  /// final unreadCount = await api.getUnreadMessageCount();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-unread-message-count.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getUnreadMessagesCount)
  Future<int> getUnreadMessageCount() async {
    final result =
        await InboxModule._channel.invokeMethod<int>('getUnreadMessageCount');
    return result ?? 0;
  }

  /// Returns the count of read inbox messages.
  ///
  /// ```dart
  /// final readCount = await api.getReadMessageCount();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-read-message-count.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getReadMessagesCount)
  Future<int> getReadMessageCount() async {
    final result =
        await InboxModule._channel.invokeMethod<int>('getReadMessageCount');
    return result ?? 0;
  }

  /// Returns the count of deleted inbox messages.
  ///
  /// ```dart
  /// final deletedCount = await api.getDeletedMessageCount();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/get-deleted-message-count.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)getDeletedMessagesCount)
  Future<int> getDeletedMessageCount() async {
    final result =
        await InboxModule._channel.invokeMethod<int>('getDeletedMessageCount');
    return result ?? 0;
  }

  /// Marks a message as read by its ID.
  ///
  /// ```dart
  /// await api.markMessageRead(message.id);
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/set-message-read.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markMessageReadWithId:)
  Future<void> markMessageRead(String messageId) async {
    await InboxModule._channel
        .invokeMethod('markMessageRead', {'id': messageId});
  }

  /// Marks a message as read using the message object.
  ///
  /// ```dart
  /// await api.markMessageReadWithMessage(message);
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/set-message-read.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markMessageReadWithMessage:)
  Future<void> markMessageReadWithMessage(InboxMessage message) async {
    await InboxModule._channel
        .invokeMethod('markMessageRead', {'id': message.id});
  }

  /// Marks a message as deleted by its ID.
  ///
  /// ```dart
  /// await api.markMessageDeleted(message.id);
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/delete-message.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markMessageDeletedWithId:)
  Future<void> markMessageDeleted(String messageId) async {
    await InboxModule._channel
        .invokeMethod('markMessageDeleted', {'id': messageId});
  }

  /// Marks a message as deleted using the message object.
  ///
  /// ```dart
  /// await api.markMessageDeletedWithMessage(message);
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/delete-message.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markMessageDeletedWithMessage:)
  Future<void> markMessageDeletedWithMessage(InboxMessage message) async {
    await InboxModule._channel
        .invokeMethod('markMessageDeleted', {'id': message.id});
  }

  /// Marks all inbox messages as read.
  ///
  /// ```dart
  /// await api.markAllMessagesRead();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/mark-all-messages-read.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markAllMessagesRead)
  Future<void> markAllMessagesRead() async {
    await InboxModule._channel.invokeMethod('markAllMessagesRead');
  }

  /// Marks all inbox messages as deleted.
  ///
  /// ```dart
  /// await api.markAllMessagesDeleted();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/mark-all-messages-deleted.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)markAllMessagesDeleted)
  Future<void> markAllMessagesDeleted() async {
    await InboxModule._channel.invokeMethod('markAllMessagesDeleted');
  }

  /// Tracks that an inbox message was opened/viewed.
  ///
  /// The native SDK requires its own message object, so the bridge resolves the
  /// ID against the native inbox on a background queue before tracking the open.
  ///
  /// ```dart
  /// // Records an open analytic only; does not mark the message read.
  /// await api.trackInboxMessageOpened(message);
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/track-message-open-event.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)trackMessageOpenEvent:)
  Future<void> trackInboxMessageOpened(InboxMessage message) async {
    await InboxModule._channel
        .invokeMethod('trackInboxMessageOpened', {'id': message.id});
  }

  /// Tracks a user interaction with an inbox message (CTA or button tap).
  ///
  /// The bridge sends the message ID and looks up the SDK-owned native message.
  /// Lookup and tracking run on the Android worker / iOS work queue; callers can
  /// await this from a UI handler without running database reads on the UI thread.
  ///
  /// ```dart
  /// await api.trackMessageInteraction(
  ///   message,
  ///   const InboxMessageInteraction(type: InboxInteractionType.cta),
  /// );
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/track-message-interaction-event.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)trackMessageInteractionEvent:interaction:)
  Future<void> trackMessageInteraction(
      InboxMessage message, InboxMessageInteraction interaction) async {
    await InboxModule._channel.invokeMethod('trackMessageInteraction', {
      'id': message.id,
      'interaction': interaction.toMap(),
    });
  }

  /// Registers a listener for inbox response events.
  ///
  /// When registered, the inbox events stream will emit when messages change.
  ///
  /// ```dart
  /// await api.registerInboxResponseListener();
  /// InboxModule.events.listen((event) => print(event.source));
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/register-inbox-response-listener.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)registerInboxResponseDelegate:)
  Future<void> registerInboxResponseListener() async {
    await InboxModule._channel.invokeMethod('registerInboxResponseListener');
  }

  /// Unregisters the inbox response listener.
  ///
  /// ```dart
  /// await api.unregisterInboxResponseListener();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/unregister-inbox-response-listener.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)unregisterInboxResponseDelegate:)
  Future<void> unregisterInboxResponseListener() async {
    await InboxModule._channel.invokeMethod('unregisterInboxResponseListener');
  }

  /// Enables or disables the inbox feature.
  ///
  /// ```dart
  /// await api.setInboxEnabled(false);
  /// ```
  ///
  /// See also:
  /// - [Android Docs (enable)](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/enable-inbox.html)
  /// - [Android Docs (disable)](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/disable-inbox.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)setInboxEnabled:)
  Future<void> setInboxEnabled(bool enabled) async {
    await InboxModule._channel
        .invokeMethod('setInboxEnabled', {'enabled': enabled});
  }

  /// Checks if the inbox feature is enabled.
  ///
  /// ```dart
  /// final enabled = await api.isInboxEnabled();
  /// ```
  ///
  /// See also:
  /// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxfeaturemodule/com.salesforce.marketingcloud.inboxfeature/-inbox-message-manager/is-inbox-enabled.html)
  /// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/InboxFeatureSdk/1.0/Classes/InboxFeature.html#/c:@CM@InboxFeatureSDK@objc(cs)SFInboxFeature(im)isInboxEnabled)
  Future<bool> isInboxEnabled() async {
    final result =
        await InboxModule._channel.invokeMethod<bool>('isInboxEnabled');
    return result ?? false;
  }
}
