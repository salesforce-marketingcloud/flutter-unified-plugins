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

/// Type of inbox message, passed through as the native integer value
/// (iOS `InboxMessageType` raw value / Android `InboxMessageType.index`).
///
/// ```dart
/// if (message.messageType == InboxMessageType.pcti) { ... }
/// ```
class InboxMessageType {
  InboxMessageType._();

  /// Legacy inbox message containing a CloudPage URL.
  static const int legacy = 0;

  /// Advanced inbox message (may or may not contain a URL).
  static const int advanced = 1;

  /// Push-Copy-To-Inbox message.
  static const int pcti = 2;
}

/// Action associated with an inbox message or button.
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxmodelsmodule/com.salesforce.marketingcloud.inboxmodels/-inbox-message/-inbox-action/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/12.0/Protocols/InboxAction.html)
class InboxAction {
  /// Action type string (e.g., "WEB_URL", "APP_URL").
  final String type;

  /// Action value (e.g., URL for WEB_URL action).
  final String? value;

  const InboxAction({required this.type, this.value});

  factory InboxAction.fromMap(Map<String, dynamic> map) {
    return InboxAction(
      type: map['type'] as String? ?? '',
      value: map['value'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type,
        if (value != null) 'value': value,
      };
}

/// Media attachment for an inbox message.
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxmodelsmodule/com.salesforce.marketingcloud.inboxmodels/-inbox-message/-inbox-media/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/12.0/Protocols/InboxMedia.html)
class InboxMedia {
  /// URL of the media asset.
  final String? url;

  /// Alternate text describing the media.
  final String? altText;

  /// Media type string (e.g., "IMAGE", "VIDEO").
  final String? mediaType;

  /// MIME type of the media (e.g., "image/png").
  final String? mimeType;

  const InboxMedia({this.url, this.altText, this.mediaType, this.mimeType});

  factory InboxMedia.fromMap(Map<String, dynamic> map) {
    return InboxMedia(
      url: map['url'] as String?,
      altText: map['altText'] as String?,
      mediaType: map['mediaType'] as String?,
      mimeType: map['mimeType'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        if (url != null) 'url': url,
        if (altText != null) 'altText': altText,
        if (mediaType != null) 'mediaType': mediaType,
        if (mimeType != null) 'mimeType': mimeType,
      };
}

/// Button associated with an inbox message.
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxmodelsmodule/com.salesforce.marketingcloud.inboxmodels/-inbox-message/-inbox-button/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/12.0/Protocols/InboxButton.html)
class InboxButton {
  /// Unique identifier for the button. Always sent by native.
  final String id;

  /// Index of the button in the message.
  final int index;

  /// Text displayed on the button.
  final String text;

  /// Action performed when the button is tapped. Always sent by native.
  final InboxAction action;

  const InboxButton({
    required this.id,
    required this.index,
    required this.text,
    required this.action,
  });

  factory InboxButton.fromMap(Map<String, dynamic> map) {
    return InboxButton(
      id: map['id'] as String,
      index: map['index'] as int? ?? 0,
      text: map['text'] as String? ?? '',
      action:
          InboxAction.fromMap(Map<String, dynamic>.from(map['action'] as Map)),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'index': index,
        'text': text,
        'action': action.toMap(),
      };
}

/// Represents an inbox message from the Salesforce Marketing Cloud SDK.
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxmodelsmodule/com.salesforce.marketingcloud.inboxmodels/-inbox-message/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/12.0/Protocols/InboxMessage.html)
class InboxMessage {
  /// Unique message identifier. Always sent by native.
  final String id;

  /// Message type as the native integer value. Compare against [InboxMessageType]:
  /// - `0` ([InboxMessageType.legacy]) - Legacy message format
  /// - `1` ([InboxMessageType.advanced]) - Advanced message with rich content support
  /// - `2` ([InboxMessageType.pcti]) - Push-Copy-To-Inbox message
  final int? messageType;

  /// Source module that produced the message, normalized across platforms.
  ///
  /// Possible values:
  /// - `"MCE"` - Marketing Cloud Engagement module
  /// - `"MAM"` - Mobile App Messaging module
  /// - `"INBOX"` - Inbox Feature module
  final String? source;

  /// Audience type string.
  final String? audienceType;

  /// Subject text.
  final String? subject;

  /// Subtitle text.
  final String? subtitle;

  /// Body message text.
  final String? message;

  /// Primary action for the message.
  final InboxAction? action;

  /// Custom JSON payload string.
  final String? custom;

  /// Custom key-value pairs.
  final Map<String, dynamic>? customKeys;

  /// Sound name for notification.
  final String? sound;

  /// Media attachment.
  final InboxMedia? media;

  /// Buttons associated with the message.
  final List<InboxButton>? buttons;

  /// Raw notification message payload.
  final Map<String, dynamic>? notificationMessage;

  /// Whether the message has been read.
  final bool read;

  /// Whether the message has been deleted.
  final bool deleted;

  /// Whether the message should count in the app badge.
  ///
  /// **iOS only.** The Android SDK has no equivalent field, so this is always
  /// `null` on Android.
  final bool? countInBadge;

  /// When the message becomes active (formatted date string).
  final String? startDateUtc;

  /// When the message expires (formatted date string).
  final String? endDateUtc;

  /// When the message was sent (formatted date string).
  final String? sendDateUtc;

  const InboxMessage({
    required this.id,
    this.messageType,
    this.source,
    this.audienceType,
    this.subject,
    this.subtitle,
    this.message,
    this.action,
    this.custom,
    this.customKeys,
    this.sound,
    this.media,
    this.buttons,
    this.notificationMessage,
    this.read = false,
    this.deleted = false,
    this.countInBadge,
    this.startDateUtc,
    this.endDateUtc,
    this.sendDateUtc,
  });

  factory InboxMessage.fromMap(Map<String, dynamic> map) {
    return InboxMessage(
      id: map['id'] as String,
      messageType: (map['messageType'] as num?)?.toInt(),
      source: map['source'] as String?,
      audienceType: map['audienceType'] as String?,
      subject: map['subject'] as String?,
      subtitle: map['subtitle'] as String?,
      message: map['message'] as String?,
      action: map['action'] != null
          ? InboxAction.fromMap(Map<String, dynamic>.from(map['action'] as Map))
          : null,
      custom: map['custom'] as String?,
      customKeys: map['customKeys'] != null
          ? Map<String, dynamic>.from(map['customKeys'] as Map)
          : null,
      sound: map['sound'] as String?,
      media: map['media'] != null
          ? InboxMedia.fromMap(Map<String, dynamic>.from(map['media'] as Map))
          : null,
      buttons: map['buttons'] != null
          ? (map['buttons'] as List)
              .map((e) =>
                  InboxButton.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList()
          : null,
      notificationMessage: map['notificationMessage'] != null
          ? Map<String, dynamic>.from(map['notificationMessage'] as Map)
          : null,
      read: map['read'] as bool? ?? false,
      deleted: map['deleted'] as bool? ?? false,
      countInBadge: map['countInBadge'] as bool?,
      startDateUtc: map['startDateUtc'] as String?,
      endDateUtc: map['endDateUtc'] as String?,
      sendDateUtc: map['sendDateUtc'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        if (messageType != null) 'messageType': messageType,
        if (source != null) 'source': source,
        if (audienceType != null) 'audienceType': audienceType,
        if (subject != null) 'subject': subject,
        if (subtitle != null) 'subtitle': subtitle,
        if (message != null) 'message': message,
        if (action != null) 'action': action!.toMap(),
        if (custom != null) 'custom': custom,
        if (customKeys != null) 'customKeys': customKeys,
        if (sound != null) 'sound': sound,
        if (media != null) 'media': media!.toMap(),
        if (buttons != null) 'buttons': buttons!.map((b) => b.toMap()).toList(),
        if (notificationMessage != null)
          'notificationMessage': notificationMessage,
        'read': read,
        'deleted': deleted,
        if (countInBadge != null) 'countInBadge': countInBadge,
        if (startDateUtc != null) 'startDateUtc': startDateUtc,
        if (endDateUtc != null) 'endDateUtc': endDateUtc,
        if (sendDateUtc != null) 'sendDateUtc': sendDateUtc,
      };
}

/// Interaction type for tracking message taps.
enum InboxInteractionType {
  /// Call-to-action tap (main message action).
  cta,

  /// Button tap.
  button,
}

/// Represents a user interaction with an inbox message (for tracking).
///
/// See also:
/// - [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/12.0/inboxmodelsmodule/com.salesforce.marketingcloud.inboxmodels/-inbox-message-interaction/index.html)
/// - [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/12.0/Structs/InboxMessageInteraction.html)
class InboxMessageInteraction {
  /// Type of interaction - cta for main action, button for a specific button.
  final InboxInteractionType type;

  /// Button identifier when type is button.
  final String? buttonId;

  const InboxMessageInteraction({required this.type, this.buttonId});

  Map<String, dynamic> toMap() => {
        'type': type == InboxInteractionType.button ? 'button' : 'cta',
        if (buttonId != null) 'buttonId': buttonId,
      };
}

/// Source module that triggered an inbox event: `"MCE"`, `"MAM"` or `"INBOX"`.
///
/// Unknown native producers are passed through unchanged.
class InboxMessageSource {
  InboxMessageSource._();

  /// Marketing Cloud Engagement.
  static const String mce = 'MCE';

  /// Mobile App Messaging.
  static const String mam = 'MAM';

  /// The Inbox feature module itself (for example, a refused refresh).
  static const String inbox = 'INBOX';
}

/// Event emitted on [InboxModule.events] when inbox messages change.
class InboxResponseEvent {
  /// The batch the native SDK delivered for [source]. It may be partial or
  /// empty and is not the merged inbox; call [InboxApi.getAllMessages] for
  /// the full list.
  final List<InboxMessage> messages;

  /// Source module that triggered the update. See [InboxMessageSource].
  final String source;

  const InboxResponseEvent({required this.messages, required this.source});

  factory InboxResponseEvent.fromMap(Map<String, dynamic> map) {
    return InboxResponseEvent(
      messages: ((map['messages'] as List?) ?? const [])
          .map((e) => InboxMessage.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      source: map['source'] as String? ?? '',
    );
  }
}

/// Event emitted on [InboxModule.refreshEvents] for each refresh outcome.
///
/// Emitted on Android and iOS. The native SDK reports one outcome per
/// operational producer (`MCE` / `MAM`), or a single `(false, "INBOX")` when the
/// refresh is refused. Outcomes carry no messages.
///
/// ```dart
/// InboxModule.refreshEvents.listen((event) {
///   if (!event.success) print('refresh failed for ${event.source}');
/// });
/// ```
class InboxRefreshEvent {
  /// Whether the refresh from [source] succeeded.
  final bool success;

  /// Source module that reported the outcome. See [InboxMessageSource].
  final String source;

  const InboxRefreshEvent({required this.success, required this.source});

  factory InboxRefreshEvent.fromMap(Map<String, dynamic> map) {
    return InboxRefreshEvent(
      success: map['success'] as bool? ?? false,
      source: map['source'] as String? ?? '',
    );
  }
}
