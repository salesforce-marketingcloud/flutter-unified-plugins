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

/// Callback type for inbox response changes.
///
/// Receives a list of [InboxMessage] when inbox content changes.
typedef InboxResponseListener = void Function(List<InboxMessage> messages);

/// Represents an inbox message from the MarketingCloudSDK.
class InboxMessage {
  /// The unique message identifier.
  final String? id;

  /// The message subject line.
  final String? subject;

  /// The message title.
  final String? title;

  /// The message subtitle.
  final String? subtitle;

  /// The alert/body text.
  final String? alert;

  /// The notification sound name.
  final String? sound;

  /// The URL associated with the message.
  final String? url;

  /// Whether the message has been read.
  final bool read;

  /// Whether the message has been deleted.
  final bool deleted;

  /// The send date in UTC string format.
  final String? sendDateUtc;

  /// The start date in UTC string format.
  final String? startDateUtc;

  /// The end date in UTC string format.
  final String? endDateUtc;

  /// Custom JSON payload associated with the message.
  final String? custom;

  /// Custom key-value pairs associated with the message.
  final Map<String, dynamic>? customKeys;

  /// Message type identifier.
  final int? messageType;

  /// Inbox-specific message body.
  final String? inboxMessage;

  /// Inbox-specific subtitle.
  final String? inboxSubtitle;

  /// Media attached to the message.
  final InboxMedia? media;

  /// Associated notification message data.
  final NotificationMessage? notificationMessage;

  const InboxMessage({
    this.id,
    this.subject,
    this.title,
    this.subtitle,
    this.alert,
    this.sound,
    this.url,
    this.read = false,
    this.deleted = false,
    this.sendDateUtc,
    this.startDateUtc,
    this.endDateUtc,
    this.custom,
    this.customKeys,
    this.messageType,
    this.inboxMessage,
    this.inboxSubtitle,
    this.media,
    this.notificationMessage,
  });

  /// Creates an [InboxMessage] from a platform channel map.
  factory InboxMessage.fromMap(Map<String, dynamic> map) {
    return InboxMessage(
      id: map['id'] as String?,
      subject: map['subject'] as String?,
      title: map['title'] as String?,
      subtitle: map['subtitle'] as String?,
      alert: map['alert'] as String?,
      sound: map['sound'] as String?,
      url: map['url'] as String?,
      read: map['read'] as bool? ?? false,
      deleted: map['deleted'] as bool? ?? false,
      sendDateUtc: map['sendDateUtc'] as String?,
      startDateUtc: map['startDateUtc'] as String?,
      endDateUtc: map['endDateUtc'] as String?,
      custom: map['custom'] as String?,
      customKeys: map['customKeys'] != null
          ? Map<String, dynamic>.from(map['customKeys'] as Map)
          : null,
      messageType: map['messageType'] as int?,
      inboxMessage: map['inboxMessage'] as String?,
      inboxSubtitle: map['inboxSubtitle'] as String?,
      media: map['media'] != null
          ? InboxMedia.fromMap(Map<String, dynamic>.from(map['media'] as Map))
          : null,
      notificationMessage: map['notificationMessage'] != null
          ? NotificationMessage.fromMap(
              Map<String, dynamic>.from(map['notificationMessage'] as Map))
          : null,
    );
  }

  /// Converts this message to a map suitable for platform channel transport.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'subject': subject,
      'title': title,
      'subtitle': subtitle,
      'alert': alert,
      'sound': sound,
      'url': url,
      'read': read,
      'deleted': deleted,
      'sendDateUtc': sendDateUtc,
      'startDateUtc': startDateUtc,
      'endDateUtc': endDateUtc,
      'custom': custom,
      'customKeys': customKeys,
      'messageType': messageType,
      'inboxMessage': inboxMessage,
      'inboxSubtitle': inboxSubtitle,
      'media': media?.toMap(),
      'notificationMessage': notificationMessage?.toMap(),
    };
  }
}

/// Represents media attached to an inbox message.
class InboxMedia {
  /// The media URL.
  final String? url;

  /// The media alt text.
  final String? altText;

  const InboxMedia({
    this.url,
    this.altText,
  });

  /// Creates an [InboxMedia] from a platform channel map.
  factory InboxMedia.fromMap(Map<String, dynamic> map) {
    return InboxMedia(
      url: map['url'] as String?,
      altText: map['altText'] as String?,
    );
  }

  /// Converts this media to a map suitable for platform channel transport.
  Map<String, dynamic> toMap() {
    return {
      'url': url,
      'altText': altText,
    };
  }
}

/// Represents a push notification message.
class NotificationMessage {
  /// The notification identifier.
  final String? id;

  /// The notification title.
  final String? title;

  /// The notification subtitle.
  final String? subtitle;

  /// The notification alert/body text.
  final String? alert;

  /// The notification sound name.
  final String? sound;

  /// The sound file name.
  final String? soundName;

  /// The URL associated with the notification.
  final String? url;

  /// The notification type.
  final String? type;

  /// The notification trigger.
  final String? trigger;

  /// Custom JSON payload associated with the notification.
  final String? custom;

  /// Custom key-value pairs associated with the notification.
  final Map<String, dynamic>? customKeys;

  /// The media URL.
  final String? mediaUrl;

  /// The media alt text.
  final String? mediaAltText;

  /// The notification payload.
  final Map<String, dynamic>? payload;

  /// The region information.
  final String? region;

  /// Rich features information.
  final String? richFeatures;

  const NotificationMessage({
    this.id,
    this.title,
    this.subtitle,
    this.alert,
    this.sound,
    this.soundName,
    this.url,
    this.type,
    this.trigger,
    this.custom,
    this.customKeys,
    this.mediaUrl,
    this.mediaAltText,
    this.payload,
    this.region,
    this.richFeatures,
  });

  /// Creates a [NotificationMessage] from a platform channel map.
  factory NotificationMessage.fromMap(Map<String, dynamic> map) {
    return NotificationMessage(
      id: map['id'] as String?,
      title: map['title'] as String?,
      subtitle: map['subtitle'] as String?,
      alert: map['alert'] as String?,
      sound: map['sound'] as String?,
      soundName: map['soundName'] as String?,
      url: map['url'] as String?,
      type: map['type'] as String?,
      trigger: map['trigger'] as String?,
      custom: map['custom'] as String?,
      customKeys: map['customKeys'] != null
          ? Map<String, dynamic>.from(map['customKeys'] as Map)
          : null,
      mediaUrl: map['mediaUrl'] as String?,
      mediaAltText: map['mediaAltText'] as String?,
      payload: map['payload'] != null
          ? Map<String, dynamic>.from(map['payload'] as Map)
          : null,
      region: map['region'] as String?,
      richFeatures: map['richFeatures'] as String?,
    );
  }

  /// Converts this notification to a map suitable for platform channel transport.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'alert': alert,
      'sound': sound,
      'soundName': soundName,
      'url': url,
      'type': type,
      'trigger': trigger,
      'custom': custom,
      'customKeys': customKeys,
      'mediaUrl': mediaUrl,
      'mediaAltText': mediaAltText,
      'payload': payload,
      'region': region,
      'richFeatures': richFeatures,
    };
  }
}
