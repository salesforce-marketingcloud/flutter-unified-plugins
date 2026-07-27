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

import 'package:flutter/services.dart';
import 'package:meta/meta.dart';
import 'package:sfmc_core/sfmc_core.dart';

import 'types.dart';

/// Flutter bridge for the Salesforce MarketingCloudSDK.
///
/// Provides access to inbox messages, tags, attributes, analytics,
/// PI analytics, logging, and registration callbacks.
class MarketingCloudSdk {
  static const MethodChannel _channel = MethodChannel('sfmc/marketingcloudsdk');
  static const EventChannel _eventChannel = EventChannel('sfmc/mc_events');

  static Stream<Map<String, dynamic>>? _registrationStream;
  static final List<InboxResponseListener> _inboxResponseListeners = [];
  static bool _inboxHandlerRegistered = false;
  static SfmcDetachHandle? _detachHandle;

  /// Registers a lifecycle observer (once) so cached streams and listeners are
  /// released when the app is detached, avoiding leaks and stale listeners
  /// across the Flutter engine lifecycle (e.g. add-to-app re-attach).
  static void _ensureLifecycleObserver() {
    _detachHandle ??= registerDetachGuard(_disposeLifecycle);
  }

  /// Releases cached streams, listeners and native handler registration.
  /// Invoked when the app is detached from the engine.
  static Future<void> _disposeLifecycle() async {
    _registrationStream = null;
    if (_inboxResponseListeners.isNotEmpty || _inboxHandlerRegistered) {
      _inboxResponseListeners.clear();
      if (_inboxHandlerRegistered) {
        _inboxHandlerRegistered = false;
        _channel.setMethodCallHandler(null);
        await _channel.invokeMethod('unregisterInboxResponseListener');
      }
    }
    _detachHandle?.cancel();
    _detachHandle = null;
  }

  /// Requests the MarketingCloudSDK module. Call this before using any other
  /// MarketingCloudSdk methods.
  static Future<void> requestSdk() async {
    await _channel.invokeMethod('requestMcSdk');
  }

  // ---------------------------------------------------------------------------
  // Inbox Messages
  // ---------------------------------------------------------------------------

  /// Requests an updated list of Inbox Messages from the Marketing Cloud servers.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/refresh-inbox.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)refreshMessages).
  static Future<bool> refreshInbox() async {
    final result = await _channel.invokeMethod<bool>('refreshInbox');
    return result ?? false;
  }

  /// Retrieves the list of Active, Read & Unread, not Deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-messages.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getAllMessages).
  static Future<List<InboxMessage>> getAllMessages() async {
    final result = await _channel.invokeMethod('getAllMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Retrieves the list of Active, Unread, not Deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-unread-messages.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getUnreadMessages).
  static Future<List<InboxMessage>> getUnreadMessages() async {
    final result = await _channel.invokeMethod('getUnreadMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Retrieves the list of Active, Read, not Deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-read-messages.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getReadMessages).
  static Future<List<InboxMessage>> getReadMessages() async {
    final result = await _channel.invokeMethod('getReadMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Retrieves the list of Active, Deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-deleted-messages.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getDeletedMessages).
  static Future<List<InboxMessage>> getDeletedMessages() async {
    final result = await _channel.invokeMethod('getDeletedMessages');
    if (result == null) return [];
    return (result as List)
        .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Retrieves the total number of not deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-message-count.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getAllMessagesCount).
  static Future<int?> getMessageCount() async {
    return await _channel.invokeMethod<int>('getMessageCount');
  }

  /// Retrieves the total number of unread, not deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-unread-message-count.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getUnreadMessagesCount).
  static Future<int?> getUnreadMessageCount() async {
    return await _channel.invokeMethod<int>('getUnreadMessageCount');
  }

  /// Retrieves the total number of read, not deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-read-message-count.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getReadMessagesCount).
  static Future<int?> getReadMessageCount() async {
    return await _channel.invokeMethod<int>('getReadMessageCount');
  }

  /// Retrieves the total number of deleted Inbox Messages.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/get-deleted-message-count.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)getDeletedMessagesCount).
  static Future<int?> getDeletedMessageCount() async {
    return await _channel.invokeMethod<int>('getDeletedMessageCount');
  }

  /// Marks an InboxMessage as read in local storage.
  ///
  /// [id] The InboxMessage id to mark as read.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/set-message-read.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)markMessageWithIdReadWithMessageId:).
  static Future<void> markMessageRead(String id) async {
    await _channel.invokeMethod('markMessageRead', {'id': id});
  }

  /// Marks an InboxMessage as deleted in local storage.
  ///
  /// [id] The InboxMessage id to mark as deleted.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/delete-message.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)markMessageWithIdDeletedWithMessageId:).
  static Future<void> markMessageDeleted(String id) async {
    await _channel.invokeMethod('markMessageDeleted', {'id': id});
  }

  /// Marks all active, unread InboxMessages as read.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/mark-all-messages-read.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)markAllMessagesRead).
  static Future<void> markAllMessagesRead() async {
    await _channel.invokeMethod('markAllMessagesRead');
  }

  /// Marks all active InboxMessages as deleted.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages.inbox/-inbox-message-manager/mark-all-messages-deleted.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)markAllMessagesDeleted).
  static Future<void> markAllMessagesDeleted() async {
    await _channel.invokeMethod('markAllMessagesDeleted');
  }

  /// Tracks the opening of an InboxMessage for analytics.
  ///
  /// [id] The inbox message id that was opened.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/track-inbox-open-event.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)trackMessageOpened:).
  static Future<void> trackInboxMessageOpened(String id) async {
    await _channel.invokeMethod('trackInboxMessageOpened', {'id': id});
  }

  // ---------------------------------------------------------------------------
  // Tags
  // ---------------------------------------------------------------------------

  /// Adds a tag to the list of tags in the registration.
  ///
  /// [tag] The tag to be added.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/-editor/add-tag.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)addTag:).
  static Future<void> addTag(String tag) async {
    await _channel.invokeMethod('addTag', {'tag': tag});
  }

  /// Adds multiple tags to the list of tags in the registration.
  ///
  /// [tags] The list of tags to be added.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/-editor/add-tags.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)addTags:).
  static Future<void> addTags(List<String> tags) async {
    await _channel.invokeMethod('addTags', {'tags': tags});
  }

  /// Removes a tag from the list of tags in the registration.
  ///
  /// [tag] The tag to be removed.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/-editor/remove-tag.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)removeTag:).
  static Future<void> removeTag(String tag) async {
    await _channel.invokeMethod('removeTag', {'tag': tag});
  }

  /// Removes multiple tags from the list of tags in the registration.
  ///
  /// [tags] The list of tags to be removed.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/-editor/remove-tags.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)removeTag:).
  static Future<void> removeTags(List<String> tags) async {
    await _channel.invokeMethod('removeTags', {'tags': tags});
  }

  /// Returns the tags currently set on the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/get-tags.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)tags).
  static Future<List<String>?> getTags() async {
    final result = await _channel.invokeMethod('getTags');
    return result != null ? List<String>.from(result as List) : null;
  }

  // ---------------------------------------------------------------------------
  // Attributes & Identity
  // ---------------------------------------------------------------------------

  /// Returns the map of attributes set in the registration.
  ///
  /// Delegates to [SFMCSdkModule.getAttributes] in sfmc_core, which reads the
  /// unified identity that now owns attributes.
  ///
  /// Migration note: this now returns `Map<String, String>` sourced from
  /// [SFMCSdkModule.getAttributes], which coerces any null attribute value to
  /// an empty string (`''`) rather than the literal string `"null"` the
  /// previous implementation could produce. In practice the native side does
  /// not emit null values, but callers that relied on the old `"null"` string
  /// should treat an empty string as "no value" instead.
  @Deprecated('Use SFMCSdkModule.getAttributes from sfmc_core instead.')
  static Future<Map<String, String>?> getAttributes() async {
    return SFMCSdkModule.getAttributes();
  }

  /// Returns the deviceId used by the Marketing Cloud to send push messages
  /// to the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/get-device-id.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)deviceIdentifier).
  static Future<String?> getDeviceId() async {
    return await _channel.invokeMethod<String>('getDeviceId');
  }

  /// Returns the contact key currently set on the device.
  ///
  /// Delegates to [SFMCSdkModule.getProfileId] in sfmc_core, which owns the
  /// unified identity's profile id (the contact key under unified identity).
  @Deprecated('Use SFMCSdkModule.getProfileId from sfmc_core instead.')
  static Future<String?> getContactKey() async {
    return SFMCSdkModule.getProfileId();
  }

  /// Sets the signed string for device/contact authentication.
  ///
  /// The signed string is typically a JWT used to authenticate the device
  /// or contact. This feature must be enabled on the Marketing Cloud account.
  ///
  /// [signedString] The signed string to set. Pass `null` to clear the value.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/-editor/set-signed-string.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setSignedString:).
  static Future<void> setSignedString(String? signedString) async {
    await _channel
        .invokeMethod('setSignedString', {'signedString': signedString});
  }

  /// Returns the signed string currently set on the device.
  ///
  /// The signed string is typically a JWT used to authenticate the device
  /// or contact. This feature must be enabled on the Marketing Cloud account.
  ///
  /// Returns `null` if no signed string has been set.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/get-signed-string.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)signedString).
  static Future<String?> getSignedString() async {
    return await _channel.invokeMethod<String>('getSignedString');
  }

  // ---------------------------------------------------------------------------
  // PI Analytics
  // ---------------------------------------------------------------------------

  /// Enables Predictive Intelligence analytics in the Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/enable-pi-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setPiAnalyticsEnabled:).
  static Future<void> enablePiAnalytics() async {
    await _channel.invokeMethod('enablePiAnalytics');
  }

  /// Disables Predictive Intelligence analytics in the Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/disable-pi-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setPiAnalyticsEnabled:).
  static Future<void> disablePiAnalytics() async {
    await _channel.invokeMethod('disablePiAnalytics');
  }

  /// Checks if Predictive Intelligence analytics is enabled.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/are-pi-analytics-enabled.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)isPiAnalyticsEnabled).
  static Future<bool> isPiAnalyticsEnabled() async {
    final result = await _channel.invokeMethod<bool>('isPiAnalyticsEnabled');
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // Analytics
  // ---------------------------------------------------------------------------

  /// Enables analytics in the Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/enable-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setAnalyticsEnabled:).
  static Future<void> enableAnalytics() async {
    await _channel.invokeMethod('enableAnalytics');
  }

  /// Disables analytics in the Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/disable-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setAnalyticsEnabled:).
  static Future<void> disableAnalytics() async {
    await _channel.invokeMethod('disableAnalytics');
  }

  /// Checks if analytics is enabled in the Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.analytics/-analytics-manager/are-analytics-enabled.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)isAnalyticsEnabled).
  static Future<bool> isAnalyticsEnabled() async {
    final result = await _channel.invokeMethod<bool>('isAnalyticsEnabled');
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // Logging
  // ---------------------------------------------------------------------------

  /// Enables verbose logging within the native Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.logging/-log-level/index.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setDebugLoggingEnabled:).
  static Future<void> enableLogging() async {
    await _channel.invokeMethod('enableLogging');
  }

  /// Disables verbose logging within the native Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.logging/-log-level/index.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setDebugLoggingEnabled:).
  static Future<void> disableLogging() async {
    await _channel.invokeMethod('disableLogging');
  }

  // ---------------------------------------------------------------------------
  // Registration
  // ---------------------------------------------------------------------------

  /// Registers a callback to receive registration change events from the SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/register-for-registration-events.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setRegistrationCallback:).
  static Future<void> setRegistrationCallback() async {
    await _channel.invokeMethod('setRegistrationCallback');
  }

  /// Unregisters the registration change callback.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.registration/-registration-manager/unregister-for-registration-events.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)unsetRegistrationCallback).
  static Future<void> unsetRegistrationCallback() async {
    await _channel.invokeMethod('unsetRegistrationCallback');
  }

  /// A broadcast stream of registration events. Emits maps containing
  /// registration data whenever the registration changes.
  static Stream<Map<String, dynamic>> get registrationEvents {
    _ensureLifecycleObserver();
    _registrationStream ??= _eventChannel
        .receiveBroadcastStream()
        .map((event) => Map<String, dynamic>.from(event as Map));
    return _registrationStream!;
  }

  // ---------------------------------------------------------------------------
  // Inbox Response Listener
  // ---------------------------------------------------------------------------

  /// Registers a listener for inbox message changes.
  ///
  /// [listener] The callback invoked when inbox messages change.
  static Future<void> registerInboxResponseListener(
      InboxResponseListener listener) async {
    _ensureLifecycleObserver();
    _inboxResponseListeners.add(listener);
    if (!_inboxHandlerRegistered) {
      _inboxHandlerRegistered = true;
      await _channel.invokeMethod('registerInboxResponseListener');
      _channel.setMethodCallHandler(_handleMethodCall);
    }
  }

  /// Unregisters a previously registered inbox response listener.
  ///
  /// [listener] The callback to remove.
  static Future<void> unregisterInboxResponseListener(
      InboxResponseListener listener) async {
    _inboxResponseListeners.remove(listener);
    if (_inboxResponseListeners.isEmpty && _inboxHandlerRegistered) {
      _inboxHandlerRegistered = false;
      _channel.setMethodCallHandler(null);
      await _channel.invokeMethod('unregisterInboxResponseListener');
    }
  }

  static Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onInboxMessagesChanged') {
      final raw = call.arguments != null
          ? List<dynamic>.from(call.arguments as List)
          : <dynamic>[];
      final messages = raw
          .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      for (final listener
          in List<InboxResponseListener>.from(_inboxResponseListeners)) {
        listener(messages);
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Location
  // ---------------------------------------------------------------------------

  /// Enables the Location (geofence) feature at runtime. On iOS this flips the
  /// developer override on `MarketingCloudSdk`; on Android it enables geofence
  /// messaging via `RegionMessageManager`.
  ///
  /// Callers are responsible for requesting the required OS location
  /// permissions before calling this method.
  ///
  /// Example:
  /// ```dart
  /// await MarketingCloudSdk.enableLocation();
  /// final enabled = await MarketingCloudSdk.isLocationEnabled();
  /// ```
  ///
  /// Throws a [PlatformException] (code `LOCATION_ERROR`) on Android if the
  /// native region manager fails to enable geofence messaging — for example
  /// when geofencing is unconfigured (Google Play Services or AltBeacon
  /// missing).
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/enable-geofence-messaging.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setLocationEnabled:).
  static Future<void> enableLocation() async {
    await _channel.invokeMethod('enableLocation');
  }

  /// Disables the Location (geofence) feature at runtime. On iOS this flips
  /// the developer override on `MarketingCloudSdk`; on Android it disables
  /// geofence messaging via `RegionMessageManager`.
  ///
  /// Throws a [PlatformException] (code `LOCATION_ERROR`) on Android if the
  /// native region manager fails to disable geofence messaging.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/disable-geofence-messaging.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)setLocationEnabled:).
  static Future<void> disableLocation() async {
    await _channel.invokeMethod('disableLocation');
  }

  /// Reports whether the Location (geofence) feature is enabled.
  ///
  /// Throws a [PlatformException] (code `LOCATION_ERROR`) on Android if the
  /// native region manager fails to read the geofence messaging state.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/is-geofence-messaging-enabled.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)isLocationEnabled).
  static Future<bool> isLocationEnabled() async {
    final result = await _channel.invokeMethod<bool>('isLocationEnabled');
    return result ?? false;
  }

  /// Starts location watching (coordinate tracking) via the Marketing Cloud SDK.
  /// iOS only — no-op on Android (geofence transitions are driven by
  /// [enableLocation] / [disableLocation] on Android).
  ///
  /// See [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)startWatchingLocation).
  static Future<void> startWatchingLocation() async {
    await _channel.invokeMethod('startWatchingLocation');
  }

  /// Stops location watching. iOS only — no-op on Android.
  ///
  /// See [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)stopWatchingLocation).
  static Future<void> stopWatchingLocation() async {
    await _channel.invokeMethod('stopWatchingLocation');
  }

  /// Reports whether the SDK is actively watching location. iOS only —
  /// resolves `false` on Android.
  ///
  /// See [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)watchingLocation).
  static Future<bool> isWatchingLocation() async {
    final result = await _channel.invokeMethod<bool>('isWatchingLocation');
    return result ?? false;
  }

  /// Returns the last known device location as reported by the native SDK.
  /// iOS surfaces the raw `[String: String]` dictionary (typically with
  /// `latitude` and `longitude` keys). Resolves `null` on Android and when
  /// no location has yet been captured.
  ///
  /// Example:
  /// ```dart
  /// final location = await MarketingCloudSdk.getLastKnownLocation();
  /// if (location != null) {
  ///   final lat = location['latitude'];
  ///   final lng = location['longitude'];
  ///   debugPrint('Last known: $lat, $lng');
  /// }
  /// ```
  ///
  /// See [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MarketingCloudSdk/11.0/Classes/MarketingCloudSdk.html#/c:@CM@MarketingCloudSDK@objc(cs)SFMarketingCloudSdk(im)lastKnownLocation).
  static Future<Map<String, String>?> getLastKnownLocation() async {
    final result = await _channel.invokeMethod('getLastKnownLocation');
    if (result is! Map) return null;
    return result.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
  }

  // ---------------------------------------------------------------------------
  // Proximity
  // ---------------------------------------------------------------------------

  /// Enables proximity (beacon) messaging. Android-only capability — no-op on
  /// iOS (the iOS SDK does not expose a proximity API). Requires
  /// `ACCESS_FINE_LOCATION` and `ACCESS_BACKGROUND_LOCATION` on Android.
  ///
  /// Example:
  /// ```dart
  /// await MarketingCloudSdk.enableProximityMessaging();
  /// final enabled = await MarketingCloudSdk.isProximityMessagingEnabled();
  /// ```
  ///
  /// Throws a [PlatformException] (code `PROXIMITY_ERROR`) on Android if the
  /// native region manager fails to enable proximity messaging — for example
  /// when AltBeacon or Google Play Services is unconfigured.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/enable-proximity-messaging.html).
  static Future<void> enableProximityMessaging() async {
    await _channel.invokeMethod('enableProximityMessaging');
  }

  /// Disables proximity (beacon) messaging. Android-only capability — no-op on
  /// iOS.
  ///
  /// Throws a [PlatformException] (code `PROXIMITY_ERROR`) on Android if the
  /// native region manager fails to disable proximity messaging.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/disable-proximity-messaging.html).
  static Future<void> disableProximityMessaging() async {
    await _channel.invokeMethod('disableProximityMessaging');
  }

  /// Reports whether proximity (beacon) messaging is enabled. Android-only
  /// capability — resolves `false` on iOS.
  ///
  /// Throws a [PlatformException] (code `PROXIMITY_ERROR`) on Android if the
  /// native region manager fails to read the proximity messaging state.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sdk/com.salesforce.marketingcloud.messages/-region-message-manager/is-proximity-messaging-enabled.html).
  static Future<bool> isProximityMessagingEnabled() async {
    final result =
        await _channel.invokeMethod<bool>('isProximityMessagingEnabled');
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // Test isolation
  // ---------------------------------------------------------------------------

  /// Resets all cached state between tests: the cached [registrationEvents]
  /// stream, registered inbox-response listeners, the inbox native-handler
  /// registration flag, the channel's method-call handler, and the
  /// detach-guard registration. Without this, state registered by one test
  /// (e.g. an inbox listener or a mocked `setMethodCallHandler`) leaks into
  /// every later test in the same process. Not part of the public API
  /// surface — for test isolation only.
  @visibleForTesting
  static void resetForTesting() {
    _registrationStream = null;
    _inboxResponseListeners.clear();
    _inboxHandlerRegistered = false;
    _channel.setMethodCallHandler(null);
    _detachHandle?.cancel();
    _detachHandle = null;
  }
}
