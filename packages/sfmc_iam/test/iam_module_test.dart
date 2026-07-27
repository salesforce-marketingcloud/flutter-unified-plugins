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
import 'package:flutter_test/flutter_test.dart';
import 'package:sfmc_iam/sfmc_iam.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/iam');
  const eventChannel = EventChannel('sfmc/iam_events');

  tearDown(() {
    IamModule.resetForTesting();
  });

  group('IamModule.requestSdk', () {
    test('invokes requestIamSdk with no arguments', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.requestSdk();

      expect(handle.calls, hasLength(1));
      expect(handle.calls.single.method, 'requestIamSdk');
      expect(handle.calls.single.arguments, isNull);
    });
  });

  group('IamModule.showInAppMessage', () {
    test('invokes showInAppMessage with the id', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.showInAppMessage('msg-123');

      expect(handle.calls.single.method, 'showInAppMessage');
      expect(handle.calls.single.arguments, {'id': 'msg-123'});
    });

    test('asserts on an empty id rather than calling the channel', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await expectLater(
          () => IamModule.showInAppMessage(''), throwsAssertionError);
      expect(handle.calls, isEmpty);
    });
  });

  group('IamModule.setInAppMessageFont / setStatusBarColor', () {
    test('setInAppMessageFont forwards the font name', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setInAppMessageFont('Helvetica');

      expect(handle.calls.single.method, 'setInAppMessageFont');
      expect(handle.calls.single.arguments, {'fontName': 'Helvetica'});
    });

    test('setInAppMessageFont forwards null to revert to system default',
        () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setInAppMessageFont(null);

      expect(handle.calls.single.arguments, {'fontName': null});
    });

    test('setStatusBarColor forwards the packed ARGB value', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setStatusBarColor(0xFF0000FF);

      expect(handle.calls.single.method, 'setStatusBarColor');
      expect(handle.calls.single.arguments, {'color': 0xFF0000FF});
    });
  });

  group('IamModule.setInAppMessageDecisionHandler', () {
    test('registering a handler enables decisions on the channel', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setInAppMessageDecisionHandler((message) => true);

      final enableCall = handle.calls.firstWhere(
        (c) => c.method == 'setInAppMessageDecisionEnabled',
      );
      expect(enableCall.arguments, {'enabled': true});
    });

    test('clearing the handler disables decisions on the channel', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setInAppMessageDecisionHandler((message) => true);
      await IamModule.setInAppMessageDecisionHandler(null);

      final calls = handle.calls
          .where((c) => c.method == 'setInAppMessageDecisionEnabled')
          .toList();
      expect(calls, hasLength(2));
      expect(calls.last.arguments, {'enabled': false});
    });

    test(
        'a registered handler is invoked for onShouldShowInAppMessage and its '
        'decision is returned to native', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      final captured = <InAppMessage>[];
      await IamModule.setInAppMessageDecisionHandler((message) {
        captured.add(message);
        return false;
      });

      final reply = await simulateNativeMethodCall(
        channel,
        'onShouldShowInAppMessage',
        {'id': 'msg-42', 'title': 'Hello'},
      );

      expect(reply, false);
      expect(captured, hasLength(1));
      expect(captured.single.id, 'msg-42');
      expect(captured.single.title, 'Hello');
    });

    test(
        'a native call arriving with no decision handler registered '
        'resolves to null rather than throwing', () async {
      // No handler has ever been registered, so the channel has no
      // method-call handler installed at all (setInAppMessageDecisionHandler
      // was never called). This covers the "channel not wired" side of the
      // documented fail-open contract; the "wired but decisionHandler
      // cleared mid-flight" race described in _handleNativeCall's doc
      // comment is defensive code for a window that isn't reachable through
      // the public API in a single-threaded Dart event loop, so it isn't
      // separately exercised here.
      final reply = await simulateNativeMethodCall(
        channel,
        'onShouldShowInAppMessage',
        {'id': 'msg-1'},
      );
      expect(reply, isNull);
    });

    test('unknown native method returns null rather than throwing', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      await IamModule.setInAppMessageDecisionHandler((message) => true);

      final reply = await simulateNativeMethodCall(channel, 'someOtherMethod');

      expect(reply, isNull);
    });
  });

  group('IamModule.inAppMessageEvents', () {
    test('emits parsed events pushed from the mock stream handler', () async {
      late MockStreamHandlerEventSink sink;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(onListen: (args, events) => sink = events),
      );

      final events = <InAppMessageEvent>[];
      final subscription = IamModule.inAppMessageEvents.listen(events.add);
      addTearDown(subscription.cancel);

      // Allow the broadcast stream's listen to reach the mock handler.
      await Future<void>.delayed(Duration.zero);

      sink.success({
        'type': 'didShow',
        'message': {'id': 'msg-7'},
      });
      await Future<void>.delayed(Duration.zero);

      expect(events, hasLength(1));
      expect(events.single.type, InAppMessageEventType.didShow);
      expect(events.single.message.id, 'msg-7');
    });

    test('caches the stream across repeated accesses until reset', () {
      expect(IamModule.inAppMessageEvents, same(IamModule.inAppMessageEvents));

      IamModule.resetForTesting();

      // A fresh call after reset should not throw and should still be a
      // valid, listenable stream (identity need not match the pre-reset one).
      expect(IamModule.inAppMessageEvents, isA<Stream<InAppMessageEvent>>());
    });
  });
}
