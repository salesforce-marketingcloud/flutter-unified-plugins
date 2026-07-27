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
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc_test_utils/smoke');

  group('mockMethodChannel', () {
    late MockMethodChannelHandle mock;

    tearDown(() => mock.tearDown());

    test('records calls and returns the handler result', () async {
      mock = mockMethodChannel(
        channel,
        handler: (call) async => call.method == 'echo' ? call.arguments : null,
      );

      final result = await channel.invokeMethod('echo', {'a': 1});

      expect(result, {'a': 1});
      expect(mock.calls, hasLength(1));
      expect(mock.calls.single.method, 'echo');
      expect(mock.calls.single.arguments, {'a': 1});
    });

    test('returns null with no handler and still records the call', () async {
      mock = mockMethodChannel(channel);

      final result = await channel.invokeMethod('noop');

      expect(result, isNull);
      expect(mock.calls.single.method, 'noop');
    });

    test('tearDown removes the mock handler', () async {
      mock = mockMethodChannel(channel, handler: (_) async => 'still here');
      mock.tearDown();

      // No handler installed after tearDown -> invokeMethod throws a
      // MissingPluginException, matching real unmocked-channel behavior.
      expect(() => channel.invokeMethod('anything'),
          throwsA(isA<MissingPluginException>()));
    });
  });

  group('simulateNativeMethodCall', () {
    test('invokes a Dart-registered setMethodCallHandler and returns its reply',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      channel.setMethodCallHandler((call) async {
        if (call.method == 'ping') return 'pong:${call.arguments}';
        return null;
      });
      addTearDown(() => channel.setMethodCallHandler(null));

      final reply = await simulateNativeMethodCall(channel, 'ping', 'x');

      expect(reply, 'pong:x');
    });

    test('resolves null when no handler is registered', () async {
      channel.setMethodCallHandler(null);

      final reply = await simulateNativeMethodCall(channel, 'unhandled');

      expect(reply, isNull);
    });
  });
}
