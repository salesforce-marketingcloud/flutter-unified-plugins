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
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';

void main() {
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

  group('NotificationMessage', () {
    test('fromMap parses all fields including nested maps', () {
      final message = NotificationMessage.fromMap({
        'id': 'n1',
        'title': 'Title',
        'subtitle': 'Subtitle',
        'alert': 'Alert',
        'sound': 'default',
        'soundName': 'chime.aiff',
        'url': 'https://example.com',
        'type': 'push',
        'trigger': 'immediate',
        'custom': '{"k":"v"}',
        'customKeys': {'k': 'v'},
        'mediaUrl': 'https://example.com/img.png',
        'mediaAltText': 'alt',
        'payload': {'raw': true},
        'region': 'us-east',
        'richFeatures': 'carousel',
      });

      expect(message.id, 'n1');
      expect(message.title, 'Title');
      expect(message.customKeys, {'k': 'v'});
      expect(message.payload, {'raw': true});
      expect(message.region, 'us-east');
      expect(message.richFeatures, 'carousel');
    });

    test('fromMap defaults nested maps to null when absent', () {
      final message = NotificationMessage.fromMap({'id': 'n2'});

      expect(message.customKeys, isNull);
      expect(message.payload, isNull);
    });

    test('toMap round-trips through fromMap', () {
      const message = NotificationMessage(
        id: 'n1',
        title: 'Title',
        customKeys: {'k': 'v'},
        payload: {'raw': true},
      );

      final roundTripped = NotificationMessage.fromMap(message.toMap());

      expect(roundTripped.id, 'n1');
      expect(roundTripped.title, 'Title');
      expect(roundTripped.customKeys, {'k': 'v'});
      expect(roundTripped.payload, {'raw': true});
    });
  });

  group('InboxMessage', () {
    test('fromMap parses all fields including nested media and notification',
        () {
      final message = InboxMessage.fromMap({
        'id': 'm1',
        'subject': 'Subject',
        'title': 'Title',
        'subtitle': 'Subtitle',
        'alert': 'Alert',
        'sound': 'default',
        'url': 'https://example.com',
        'read': true,
        'deleted': false,
        'sendDateUtc': '2026-01-01T00:00:00Z',
        'startDateUtc': '2026-01-01T00:00:00Z',
        'endDateUtc': '2026-12-31T00:00:00Z',
        'custom': '{"k":"v"}',
        'customKeys': {'k': 'v'},
        'messageType': 1,
        'inboxMessage': 'inbox body',
        'inboxSubtitle': 'inbox subtitle',
        'media': {'url': 'https://example.com/a.png'},
        'notificationMessage': {'id': 'n1'},
      });

      expect(message.id, 'm1');
      expect(message.read, isTrue);
      expect(message.deleted, isFalse);
      expect(message.media?.url, 'https://example.com/a.png');
      expect(message.notificationMessage?.id, 'n1');
      expect(message.customKeys, {'k': 'v'});
      expect(message.messageType, 1);
    });

    test('fromMap defaults read/deleted to false and nested objects to null',
        () {
      final message = InboxMessage.fromMap({'id': 'm2'});

      expect(message.read, isFalse);
      expect(message.deleted, isFalse);
      expect(message.media, isNull);
      expect(message.notificationMessage, isNull);
      expect(message.customKeys, isNull);
    });

    test('toMap round-trips through fromMap, including nested objects', () {
      const message = InboxMessage(
        id: 'm1',
        subject: 'Subject',
        read: true,
        deleted: false,
        media: InboxMedia(url: 'https://example.com/a.png'),
        notificationMessage: NotificationMessage(id: 'n1'),
      );

      final roundTripped = InboxMessage.fromMap(message.toMap());

      expect(roundTripped.id, 'm1');
      expect(roundTripped.subject, 'Subject');
      expect(roundTripped.read, isTrue);
      expect(roundTripped.media?.url, 'https://example.com/a.png');
      expect(roundTripped.notificationMessage?.id, 'n1');
    });

    test('toMap emits null for absent optional nested objects', () {
      const message = InboxMessage(id: 'm2');

      final map = message.toMap();

      expect(map['media'], isNull);
      expect(map['notificationMessage'], isNull);
    });
  });
}
