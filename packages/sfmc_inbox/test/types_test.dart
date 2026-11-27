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

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:sfmc_inbox/sfmc_inbox.dart';

/// Payloads mirror what the native serializers send
/// (InboxMessageSerializer.kt / InboxMessageSerializer.swift).
const _nativePayload = <String, dynamic>{
  'id': 'm1',
  'subject': 'Subject',
  'subtitle': 'Subtitle',
  'message': 'Body',
  'sound': 'default',
  'read': true,
  'deleted': false,
  'messageType': 1,
  'source': 'MCE',
  'audienceType': 'ALL',
  'countInBadge': true,
  'sendDateUtc': '2026-01-01 00:00:00',
  'startDateUtc': '2026-01-01 00:00:00',
  'endDateUtc': '2026-12-31 00:00:00',
  'custom': '{"k":"v"}',
  'customKeys': {'k': 'v'},
  'action': {'type': 'url', 'value': 'https://example.com'},
  'media': {
    'url': 'https://example.com/a.png',
    'altText': 'alt',
    'mediaType': 'image',
    'mimeType': 'image/png',
  },
  'buttons': [
    {
      'id': 'b1',
      'index': 0,
      'text': 'Open',
      'action': {'type': 'url', 'value': 'https://example.com/b'},
    },
    {
      'id': 'b2',
      'index': 1,
      'text': 'Close',
      'action': {'type': 'dismiss'}
    },
  ],
  'notificationMessage': {'id': 'n1', 'alert': 'Alert', 'customKeys': {}},
};

void main() {
  group('InboxAction', () {
    test('fromMap parses fields and omits a missing value', () {
      final action = InboxAction.fromMap({'type': 'dismiss'});

      expect(action.type, 'dismiss');
      expect(action.value, isNull);
      expect(action.toMap().containsKey('value'), isFalse);
    });
  });

  group('InboxMedia', () {
    test('fromMap parses fields', () {
      final media = InboxMedia.fromMap(
          {'url': 'https://example.com/a.png', 'altText': 'alt'});

      expect(media.url, 'https://example.com/a.png');
      expect(media.altText, 'alt');
    });

    test('toMap round-trips through fromMap', () {
      const media =
          InboxMedia(url: 'https://example.com/a.png', altText: 'alt');

      final roundTripped = InboxMedia.fromMap(media.toMap());

      expect(roundTripped.url, media.url);
      expect(roundTripped.altText, media.altText);
    });
  });

  group('InboxButton', () {
    test('fromMap parses fields including nested action', () {
      final button = InboxButton.fromMap({
        'id': 'b1',
        'index': 2,
        'text': 'Open',
        'action': {'type': 'url', 'value': 'https://example.com'},
      });

      expect(button.id, 'b1');
      expect(button.index, 2);
      expect(button.text, 'Open');
      expect(button.action.value, 'https://example.com');
    });
  });

  group('InboxMessage', () {
    test('fromMap parses a full native payload', () {
      final message = InboxMessage.fromMap(_nativePayload);

      expect(message.id, 'm1');
      expect(message.subject, 'Subject');
      expect(message.message, 'Body');
      expect(message.read, isTrue);
      expect(message.deleted, isFalse);
      expect(message.messageType, InboxMessageType.advanced);
      expect(message.source, 'MCE');
      expect(message.countInBadge, isTrue);
      expect(message.customKeys, {'k': 'v'});
      expect(message.action?.type, 'url');
      expect(message.media?.mimeType, 'image/png');
      expect(message.buttons, hasLength(2));
      expect(message.buttons![1].action.value, isNull);
      expect(message.notificationMessage?['id'], 'n1');
    });

    test('fromMap accepts nested maps typed Map<Object?, Object?>', () {
      // The StandardMessageCodec decodes nested maps as Map<Object?, Object?>.
      final message = InboxMessage.fromMap({
        'id': 'm1',
        'customKeys': <Object?, Object?>{'k': 'v'},
        'media': <Object?, Object?>{'url': 'u'},
        'buttons': [
          <Object?, Object?>{
            'id': 'b',
            'index': 0,
            'text': 't',
            'action': <Object?, Object?>{'type': 'NONE'},
          }
        ],
        'notificationMessage': <Object?, Object?>{'id': 'n1'},
      });

      expect(message.customKeys, {'k': 'v'});
      expect(message.media?.url, 'u');
      expect(message.buttons?.single.text, 't');
      expect(message.notificationMessage?['id'], 'n1');
    });

    test('fromMap defaults read/deleted to false and nested objects to null',
        () {
      final message = InboxMessage.fromMap({'id': 'm2'});

      expect(message.read, isFalse);
      expect(message.deleted, isFalse);
      expect(message.media, isNull);
      expect(message.buttons, isNull);
      expect(message.notificationMessage, isNull);
      expect(message.customKeys, isNull);
    });

    test('toMap round-trips a full native payload', () {
      final roundTripped =
          InboxMessage.fromMap(InboxMessage.fromMap(_nativePayload).toMap());

      expect(roundTripped.toMap(), _nativePayload);
    });

    test('toMap omits absent optional fields', () {
      const message = InboxMessage(id: 'm2');

      expect(message.toMap(), {'id': 'm2', 'read': false, 'deleted': false});
    });
  });

  group('platform payload codec compatibility', () {
    const codec = StandardMessageCodec();

    test(
        'GIVEN an Android-shaped payload WHEN decoded THEN nested fields survive',
        () {
      final androidPayload = Map<String, dynamic>.from(_nativePayload)
        ..remove('countInBadge');
      androidPayload['notificationMessage'] = {
        'id': 'n1',
        'alert': 'Alert',
        'customKeys': <String, String>{},
        'channelId': 'inbox',
        'visibility': 'PRIVATE',
        'category': 'INBOX',
        'richFeatures': {'lic': 'https://example.com/icon.png'},
      };
      final decoded =
          codec.decodeMessage(codec.encodeMessage(androidPayload)) as Map;
      final message = InboxMessage.fromMap(Map<String, dynamic>.from(decoded));

      expect(message.messageType, isA<int>());
      expect(message.source, 'MCE');
      expect(message.countInBadge, isNull);
      expect(message.notificationMessage?['customKeys'], isEmpty);
      expect(message.notificationMessage?['channelId'], 'inbox');
      expect(message.notificationMessage?['category'], 'INBOX');
      expect(message.notificationMessage?['richFeatures'],
          {'lic': 'https://example.com/icon.png'});
      expect(message.action?.value, 'https://example.com');
    });

    test(
        'GIVEN iOS extensions WHEN decoded THEN JSON custom values remain codec-safe',
        () {
      final iosPayload = Map<String, dynamic>.from(_nativePayload);
      iosPayload['notificationMessage'] = {
        'id': 'n1',
        'alert': 'Alert',
        'category': 'INBOX',
        'customKeys': {'flag': true, 'count': 2},
        'richFeatures': {
          'items': <Object?>['image', null, 1]
        },
      };
      final decoded =
          codec.decodeMessage(codec.encodeMessage(iosPayload)) as Map;
      final message = InboxMessage.fromMap(Map<String, dynamic>.from(decoded));

      expect(message.messageType, isA<int>());
      expect(message.source, 'MCE');
      expect(message.countInBadge, isTrue);
      expect(message.notificationMessage?['customKeys'],
          {'flag': true, 'count': 2});
      expect(message.notificationMessage?['richFeatures'], {
        'items': ['image', null, 1]
      });
    });
  });

  group('InboxResponseEvent', () {
    test('fromMap parses messages and a String source', () {
      final event = InboxResponseEvent.fromMap({
        'messages': [_nativePayload],
        'source': 'MAM',
      });

      expect(event.source, InboxMessageSource.mam);
      expect(event.messages.single.id, 'm1');
    });

    test('fromMap tolerates missing messages', () {
      final event = InboxResponseEvent.fromMap({'source': 'INBOX'});

      expect(event.messages, isEmpty);
    });
  });

  group('InboxRefreshEvent', () {
    test('fromMap parses success and source', () {
      final event =
          InboxRefreshEvent.fromMap({'success': true, 'source': 'MCE'});

      expect(event.success, isTrue);
      expect(event.source, InboxMessageSource.mce);
    });
  });
}
