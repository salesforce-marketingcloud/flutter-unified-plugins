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
import 'package:sfmc_iam/sfmc_iam.dart';

void main() {
  group('InAppMessageMedia.fromMap', () {
    test('parses all fields', () {
      final media = InAppMessageMedia.fromMap({
        'url': 'https://example.com/img.png',
        'altText': 'a picture',
        'aspectRatio': '16:9',
      });

      expect(media.url, 'https://example.com/img.png');
      expect(media.altText, 'a picture');
      expect(media.aspectRatio, '16:9');
    });

    test('defaults missing fields to null', () {
      final media = InAppMessageMedia.fromMap(const {});

      expect(media.url, isNull);
      expect(media.altText, isNull);
      expect(media.aspectRatio, isNull);
    });
  });

  group('InAppMessageButton.fromMap', () {
    test('parses all fields, coercing numeric index', () {
      final button = InAppMessageButton.fromMap({
        'id': 'btn-1',
        'index': 2,
        'text': 'Tap me',
        'action': 'https://example.com',
        'backgroundColor': '#FF0000',
      });

      expect(button.id, 'btn-1');
      expect(button.index, 2);
      expect(button.text, 'Tap me');
      expect(button.action, 'https://example.com');
      expect(button.backgroundColor, '#FF0000');
    });

    test('coerces a double-typed index (StandardMethodCodec num) to int', () {
      final button = InAppMessageButton.fromMap({'index': 3.0});

      expect(button.index, 3);
    });

    test('defaults missing fields to null', () {
      final button = InAppMessageButton.fromMap(const {});

      expect(button.id, isNull);
      expect(button.index, isNull);
      expect(button.text, isNull);
    });
  });

  group('InAppMessage.fromMap', () {
    test('parses a full message including nested media, buttons, and dates',
        () {
      final startMillis = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
      final endMillis = DateTime.utc(2026, 12, 31).millisecondsSinceEpoch;

      final message = InAppMessage.fromMap({
        'id': 'msg-1',
        'type': 'modal',
        'title': 'Hello',
        'body': 'World',
        'media': {'url': 'https://example.com/a.png'},
        'backgroundColor': '#FFFFFF',
        'windowColor': '#000000',
        'startDateUtc': startMillis,
        'endDateUtc': endMillis,
        'buttons': [
          {'id': 'b1', 'index': 0, 'text': 'OK'},
          {'id': 'b2', 'index': 1, 'text': 'Cancel'},
        ],
      });

      expect(message.id, 'msg-1');
      expect(message.type, 'modal');
      expect(message.title, 'Hello');
      expect(message.body, 'World');
      expect(message.media?.url, 'https://example.com/a.png');
      expect(message.backgroundColor, '#FFFFFF');
      expect(message.windowColor, '#000000');
      expect(message.startDateUtc, DateTime.utc(2026, 1, 1));
      expect(message.endDateUtc, DateTime.utc(2026, 12, 31));
      expect(message.buttons, hasLength(2));
      expect(message.buttons[0].text, 'OK');
      expect(message.buttons[1].text, 'Cancel');
    });

    test('defaults id to empty string when missing', () {
      final message = InAppMessage.fromMap(const {});

      expect(message.id, '');
      expect(message.media, isNull);
      expect(message.buttons, isEmpty);
      expect(message.startDateUtc, isNull);
      expect(message.endDateUtc, isNull);
    });

    test('ignores non-Map entries in the buttons list', () {
      final message = InAppMessage.fromMap({
        'id': 'msg-2',
        'buttons': [
          'not-a-map',
          {'id': 'b1'}
        ],
      });

      expect(message.buttons, hasLength(1));
      expect(message.buttons.single.id, 'b1');
    });

    test('treats a non-Map buttons value as no buttons', () {
      final message = InAppMessage.fromMap({'id': 'msg-3', 'buttons': 'oops'});

      expect(message.buttons, isEmpty);
    });

    test('treats a non-int date value as null rather than throwing', () {
      final message = InAppMessage.fromMap({
        'id': 'msg-4',
        'startDateUtc': 'not-a-number',
      });

      expect(message.startDateUtc, isNull);
    });
  });

  group('InAppMessageEvent.fromMap', () {
    test('parses each known event type', () {
      for (final type in InAppMessageEventType.values) {
        final event = InAppMessageEvent.fromMap({
          'type': type.name,
          'message': {'id': 'm1'},
        });

        expect(event.type, type);
        expect(event.message.id, 'm1');
      }
    });

    test('falls back to shouldShow for an unknown type string', () {
      final event = InAppMessageEvent.fromMap({
        'type': 'somethingNew',
        'message': {'id': 'm2'},
      });

      expect(event.type, InAppMessageEventType.shouldShow);
    });

    test('builds an empty message when the message field is not a Map', () {
      final event = InAppMessageEvent.fromMap({'type': 'didShow'});

      expect(event.type, InAppMessageEventType.didShow);
      expect(event.message.id, '');
    });
  });
}
