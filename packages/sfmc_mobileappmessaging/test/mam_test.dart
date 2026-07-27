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
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sfmc_mobileappmessaging/sfmc_mobileappmessaging.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/mobileappmessaging');
  const eventChannel = EventChannel('sfmc/mam_events');

  tearDown(() {
    MobileAppMessaging.resetForTesting();
  });

  test('requestSdk invokes requestMamSdk with no arguments', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await MobileAppMessaging.requestSdk();

    expect(handle.calls.single.method, 'requestMamSdk');
    expect(handle.calls.single.arguments, isNull);
  });

  group('getDeviceId', () {
    test('returns the channel result', () async {
      final handle =
          mockMethodChannel(channel, handler: (_) async => 'device-1');
      addTearDown(handle.tearDown);

      expect(await MobileAppMessaging.getDeviceId(), 'device-1');
    });

    test('returns null when the channel returns null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await MobileAppMessaging.getDeviceId(), isNull);
    });
  });

  test('enableAnalytics invokes enableAnalytics', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await MobileAppMessaging.enableAnalytics();

    expect(handle.calls.single.method, 'enableAnalytics');
  });

  test('disableAnalytics invokes disableAnalytics', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await MobileAppMessaging.disableAnalytics();

    expect(handle.calls.single.method, 'disableAnalytics');
  });

  group('isAnalyticsEnabled', () {
    test('returns the channel result when true', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => true);
      addTearDown(handle.tearDown);

      expect(await MobileAppMessaging.isAnalyticsEnabled(), isTrue);
    });

    test('defaults to false when the channel returns null', () async {
      final handle = mockMethodChannel(channel, handler: (_) async => null);
      addTearDown(handle.tearDown);

      expect(await MobileAppMessaging.isAnalyticsEnabled(), isFalse);
    });
  });

  test('setRegistrationCallback invokes setRegistrationCallback', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await MobileAppMessaging.setRegistrationCallback();

    expect(handle.calls.single.method, 'setRegistrationCallback');
  });

  test('unsetRegistrationCallback invokes unsetRegistrationCallback', () async {
    final handle = mockMethodChannel(channel, handler: (_) async => null);
    addTearDown(handle.tearDown);

    await MobileAppMessaging.unsetRegistrationCallback();

    expect(handle.calls.single.method, 'unsetRegistrationCallback');
  });

  group('registrationEvents', () {
    test('emits registration maps pushed from the mock stream handler',
        () async {
      late MockStreamHandlerEventSink sink;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(onListen: (args, events) => sink = events),
      );

      final events = <Map<String, dynamic>>[];
      final subscription =
          MobileAppMessaging.registrationEvents.listen(events.add);
      addTearDown(subscription.cancel);
      await Future<void>.delayed(Duration.zero);

      sink.success({'deviceId': 'device-1', 'registered': true});
      await Future<void>.delayed(Duration.zero);

      expect(events, hasLength(1));
      expect(events.single, {'deviceId': 'device-1', 'registered': true});
    });

    test('caches the stream across repeated accesses until reset', () {
      expect(
        MobileAppMessaging.registrationEvents,
        same(MobileAppMessaging.registrationEvents),
      );

      MobileAppMessaging.resetForTesting();

      expect(
        MobileAppMessaging.registrationEvents,
        isA<Stream<Map<String, dynamic>>>(),
      );
    });

    test('is released when the app detaches from the engine', () async {
      final firstStream = MobileAppMessaging.registrationEvents;

      TestWidgetsFlutterBinding.instance
          .handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await Future<void>.delayed(Duration.zero);

      expect(MobileAppMessaging.registrationEvents, isNot(same(firstStream)));
    });
  });
}
