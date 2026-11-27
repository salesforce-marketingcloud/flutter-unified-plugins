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
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:sfmc_inbox/sfmc_inbox.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/inbox');
  const eventChannel = EventChannel('sfmc/inbox_events');
  const refreshEventChannel = EventChannel('sfmc/inbox_refresh_events');

  late InboxApi api;

  setUp(() async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);
    api = await InboxModule.requestSdk();
  });

  tearDown(() {
    InboxModule.resetForTesting();
  });

  test('requestSdk invokes requestInboxSdk', () async {
    InboxModule.resetForTesting();
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await InboxModule.requestSdk();

    expect(handle.calls.any((c) => c.method == 'requestInboxSdk'), isTrue);
  });

  group('refreshInbox', () {
    test('returns true on success', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'refreshInbox') return true;
        return null;
      });
      addTearDown(handle.tearDown);

      expect(await api.refreshInbox(), isTrue);
    });

    test('returns false on null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await api.refreshInbox(), isFalse);
    });
  });

  group('getAllMessages', () {
    test('returns parsed messages', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'getAllMessages') {
          return [
            {
              'id': 'msg-1',
              'subject': 'Test Subject',
              'message': 'Test body',
              'read': false,
              'deleted': false,
            }
          ];
        }
        return null;
      });
      addTearDown(handle.tearDown);

      final messages = await api.getAllMessages();

      expect(messages.length, 1);
      expect(messages.first.id, 'msg-1');
      expect(messages.first.subject, 'Test Subject');
      expect(messages.first.read, isFalse);
    });

    test('returns empty list on null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await api.getAllMessages(), isEmpty);
    });
  });

  group('getUnreadMessages', () {
    test('returns parsed messages', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'getUnreadMessages') {
          return [
            {'id': 'msg-unread', 'read': false, 'deleted': false}
          ];
        }
        return null;
      });
      addTearDown(handle.tearDown);

      final messages = await api.getUnreadMessages();
      expect(messages.length, 1);
      expect(messages.first.id, 'msg-unread');
    });
  });

  group('message counts', () {
    test('getMessageCount returns count', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'getMessageCount') return 5;
        return null;
      });
      addTearDown(handle.tearDown);

      expect(await api.getMessageCount(), 5);
    });

    test('getUnreadMessageCount returns count', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'getUnreadMessageCount') return 3;
        return null;
      });
      addTearDown(handle.tearDown);

      expect(await api.getUnreadMessageCount(), 3);
    });

    test('defaults to 0 on null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await api.getMessageCount(), 0);
    });
  });

  group('mark operations', () {
    test('markMessageRead invokes with id', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.markMessageRead('msg-123');

      expect(
        handle.calls.any((c) =>
            c.method == 'markMessageRead' &&
            (c.arguments as Map?)?['id'] == 'msg-123'),
        isTrue,
      );
    });

    test('markMessageDeleted invokes with id', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.markMessageDeleted('msg-456');

      expect(
        handle.calls.any((c) =>
            c.method == 'markMessageDeleted' &&
            (c.arguments as Map?)?['id'] == 'msg-456'),
        isTrue,
      );
    });

    test('markAllMessagesRead invokes method', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.markAllMessagesRead();

      expect(
        handle.calls.any((c) => c.method == 'markAllMessagesRead'),
        isTrue,
      );
    });

    test('markAllMessagesDeleted invokes method', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.markAllMessagesDeleted();

      expect(
        handle.calls.any((c) => c.method == 'markAllMessagesDeleted'),
        isTrue,
      );
    });
  });

  group('tracking', () {
    test('trackInboxMessageOpened invokes with message id', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      final msg = InboxMessage(id: 'track-1');
      await api.trackInboxMessageOpened(msg);

      expect(
        handle.calls.any((c) =>
            c.method == 'trackInboxMessageOpened' &&
            (c.arguments as Map?)?['id'] == 'track-1'),
        isTrue,
      );
    });

    test('trackMessageInteraction invokes with id and interaction', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      final msg = InboxMessage(id: 'track-2');
      final interaction = InboxMessageInteraction(
        type: InboxInteractionType.button,
        buttonId: 'btn-1',
      );
      await api.trackMessageInteraction(msg, interaction);

      final call = handle.calls.firstWhere(
        (c) => c.method == 'trackMessageInteraction',
      );
      final args = call.arguments as Map;
      expect(args['id'], 'track-2');
      expect((args['interaction'] as Map)['type'], 'button');
      expect((args['interaction'] as Map)['buttonId'], 'btn-1');
    });
  });

  group('inbox enabled', () {
    test('setInboxEnabled invokes with enabled flag', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.setInboxEnabled(true);

      expect(
        handle.calls.any((c) =>
            c.method == 'setInboxEnabled' &&
            (c.arguments as Map?)?['enabled'] == true),
        isTrue,
      );
    });

    test('isInboxEnabled returns true', () async {
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (call.method == 'isInboxEnabled') return true;
        return null;
      });
      addTearDown(handle.tearDown);

      expect(await api.isInboxEnabled(), isTrue);
    });

    test('isInboxEnabled defaults to false on null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await api.isInboxEnabled(), isFalse);
    });
  });

  group('listener registration', () {
    test('registerInboxResponseListener invokes method', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.registerInboxResponseListener();

      expect(
        handle.calls.any((c) => c.method == 'registerInboxResponseListener'),
        isTrue,
      );
    });

    test('unregisterInboxResponseListener invokes method', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await api.unregisterInboxResponseListener();

      expect(
        handle.calls.any((c) => c.method == 'unregisterInboxResponseListener'),
        isTrue,
      );
    });
  });

  group('requestSdk', () {
    test('concurrent calls share one native request', () async {
      InboxModule.resetForTesting();
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      final results = await Future.wait(
          [InboxModule.requestSdk(), InboxModule.requestSdk()]);

      expect(identical(results[0], results[1]), isTrue);
      expect(
        handle.calls.where((c) => c.method == 'requestInboxSdk'),
        hasLength(1),
      );
    });

    test('returns the cached instance without calling native again', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      final again = await InboxModule.requestSdk();

      expect(identical(again, api), isTrue);
      expect(handle.calls, isEmpty);
    });

    test('a failed request is not cached and the next call retries', () async {
      InboxModule.resetForTesting();
      var fail = true;
      final handle = mockMethodChannel(channel, handler: (call) async {
        if (fail) {
          throw PlatformException(code: 'E_INBOX_UNAVAILABLE');
        }
        return null;
      });
      addTearDown(handle.tearDown);

      await expectLater(
        InboxModule.requestSdk(),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'E_INBOX_UNAVAILABLE')),
      );

      fail = false;
      await InboxModule.requestSdk();
      expect(
        handle.calls.where((c) => c.method == 'requestInboxSdk'),
        hasLength(2),
      );
    });

    test('engine detach clears the cached instance', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      TestWidgetsFlutterBinding.instance
          .handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await Future<void>.delayed(Duration.zero);

      final fresh = await InboxModule.requestSdk();
      expect(identical(fresh, api), isFalse);
      expect(
        handle.calls.where((c) => c.method == 'requestInboxSdk'),
        hasLength(1),
      );
    });
  });

  group('delegation', () {
    const msg = InboxMessage(id: 'm-1');
    const cta = InboxMessageInteraction(type: InboxInteractionType.cta);
    final cases =
        <(String, Future<Object?> Function(InboxApi), String, Object?)>[
      ('refreshInbox', (a) => a.refreshInbox(), 'refreshInbox', null),
      ('getAllMessages', (a) => a.getAllMessages(), 'getAllMessages', null),
      (
        'getUnreadMessages',
        (a) => a.getUnreadMessages(),
        'getUnreadMessages',
        null
      ),
      ('getReadMessages', (a) => a.getReadMessages(), 'getReadMessages', null),
      (
        'getDeletedMessages',
        (a) => a.getDeletedMessages(),
        'getDeletedMessages',
        null
      ),
      ('getMessageCount', (a) => a.getMessageCount(), 'getMessageCount', null),
      (
        'getUnreadMessageCount',
        (a) => a.getUnreadMessageCount(),
        'getUnreadMessageCount',
        null
      ),
      (
        'getReadMessageCount',
        (a) => a.getReadMessageCount(),
        'getReadMessageCount',
        null
      ),
      (
        'getDeletedMessageCount',
        (a) => a.getDeletedMessageCount(),
        'getDeletedMessageCount',
        null
      ),
      (
        'markMessageRead',
        (a) => a.markMessageRead('m-1'),
        'markMessageRead',
        {'id': 'm-1'}
      ),
      (
        'markMessageReadWithMessage',
        (a) => a.markMessageReadWithMessage(msg),
        'markMessageRead',
        {'id': 'm-1'}
      ),
      (
        'markMessageDeleted',
        (a) => a.markMessageDeleted('m-1'),
        'markMessageDeleted',
        {'id': 'm-1'}
      ),
      (
        'markMessageDeletedWithMessage',
        (a) => a.markMessageDeletedWithMessage(msg),
        'markMessageDeleted',
        {'id': 'm-1'}
      ),
      (
        'markAllMessagesRead',
        (a) => a.markAllMessagesRead(),
        'markAllMessagesRead',
        null
      ),
      (
        'markAllMessagesDeleted',
        (a) => a.markAllMessagesDeleted(),
        'markAllMessagesDeleted',
        null
      ),
      (
        'trackInboxMessageOpened',
        (a) => a.trackInboxMessageOpened(msg),
        'trackInboxMessageOpened',
        {'id': 'm-1'}
      ),
      (
        'trackMessageInteraction',
        (a) => a.trackMessageInteraction(msg, cta),
        'trackMessageInteraction',
        {'id': 'm-1', 'interaction': cta.toMap()}
      ),
      (
        'registerInboxResponseListener',
        (a) => a.registerInboxResponseListener(),
        'registerInboxResponseListener',
        null
      ),
      (
        'unregisterInboxResponseListener',
        (a) => a.unregisterInboxResponseListener(),
        'unregisterInboxResponseListener',
        null
      ),
      (
        'setInboxEnabled',
        (a) => a.setInboxEnabled(false),
        'setInboxEnabled',
        {'enabled': false}
      ),
      ('isInboxEnabled', (a) => a.isInboxEnabled(), 'isInboxEnabled', null),
    ];

    for (final (name, invoke, method, args) in cases) {
      test('$name calls native $method', () async {
        final handle = mockMethodChannel(channel, handler: (_) async => null);
        addTearDown(handle.tearDown);

        await invoke(api);

        expect(handle.calls, hasLength(1));
        expect(handle.calls.single.method, method);
        expect(handle.calls.single.arguments, args);
      });
    }

    test('native errors propagate as PlatformException', () async {
      final handle = mockMethodChannel(channel, handler: (_) async {
        throw PlatformException(code: 'E_INBOX_UNAVAILABLE');
      });
      addTearDown(handle.tearDown);

      await expectLater(
        api.getAllMessages(),
        throwsA(isA<PlatformException>()
            .having((e) => e.code, 'code', 'E_INBOX_UNAVAILABLE')),
      );
    });
  });

  group('event stream', () {
    test('events stream emits typed inbox events', () async {
      late MockStreamHandlerEventSink sink;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(onListen: (args, events) => sink = events),
      );

      final events = <InboxResponseEvent>[];
      final subscription = InboxModule.events.listen(events.add);
      addTearDown(subscription.cancel);
      await Future<void>.delayed(Duration.zero);

      sink.success({
        'messages': [
          {'id': 'event-msg', 'source': 'MCE'}
        ],
        'source': 'MCE',
      });
      await Future<void>.delayed(Duration.zero);

      expect(events.length, 1);
      expect(events.first.source, InboxMessageSource.mce);
      expect(events.first.messages.single.id, 'event-msg');
    });

    test('events stream is shared across subscribers', () {
      expect(identical(InboxModule.events, InboxModule.events), isTrue);
    });

    test('refreshEvents stream emits typed refresh events', () async {
      late MockStreamHandlerEventSink sink;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        refreshEventChannel,
        MockStreamHandler.inline(onListen: (args, events) => sink = events),
      );

      final events = <InboxRefreshEvent>[];
      final subscription = InboxModule.refreshEvents.listen(events.add);
      addTearDown(subscription.cancel);
      await Future<void>.delayed(Duration.zero);

      sink.success({'success': true, 'source': 'MAM'});
      sink.success({'success': false, 'source': 'INBOX'});
      await Future<void>.delayed(Duration.zero);

      expect(events.map((e) => (e.success, e.source)), [
        (true, InboxMessageSource.mam),
        (false, InboxMessageSource.inbox),
      ]);
    });
  });
}
