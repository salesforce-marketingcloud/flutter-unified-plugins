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
import 'package:sfmc_push/sfmc_push.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/push');
  const eventChannel = EventChannel('sfmc/push_events');

  tearDown(() {
    PushModule.resetForTesting();
  });

  test('requestSdk invokes requestPushSdk with no arguments', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await PushModule.requestSdk();

    expect(handle.calls.single.method, 'requestPushSdk');
    expect(handle.calls.single.arguments, isNull);
  });

  test('enablePush invokes enablePush', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await PushModule.enablePush();

    expect(handle.calls.single.method, 'enablePush');
  });

  test('disablePush invokes disablePush', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await PushModule.disablePush();

    expect(handle.calls.single.method, 'disablePush');
  });

  group('isPushEnabled', () {
    test('returns the channel result when true', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => true);
      addTearDown(handle.tearDown);

      expect(await PushModule.isPushEnabled(), isTrue);
    });

    test('defaults to false when the channel returns null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await PushModule.isPushEnabled(), isFalse);
    });
  });

  group('getPushToken', () {
    test('returns the channel result', () async {
      final handle =
          mockMethodChannel(channel, handler: (_) async => 'token-123');
      addTearDown(handle.tearDown);

      expect(await PushModule.getPushToken(), 'token-123');
    });

    test('returns null when the channel returns null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await PushModule.getPushToken(), isNull);
    });
  });

  group('pushTokenStream', () {
    test('emits token updates pushed from the mock stream handler', () async {
      late MockStreamHandlerEventSink sink;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(onListen: (args, events) => sink = events),
      );

      final tokens = <String?>[];
      final subscription = PushModule.pushTokenStream.listen(tokens.add);
      addTearDown(subscription.cancel);
      await Future<void>.delayed(Duration.zero);

      sink.success('new-token');
      await Future<void>.delayed(Duration.zero);

      expect(tokens, ['new-token']);
    });

    test('caches the stream across repeated accesses until reset', () {
      expect(PushModule.pushTokenStream, same(PushModule.pushTokenStream));

      PushModule.resetForTesting();

      expect(PushModule.pushTokenStream, isA<Stream<String?>>());
    });
  });
}
