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
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/marketingcloudsdk');
  const eventChannel = EventChannel('sfmc/mc_events');
  // getAttributes/getContactKey delegate to SFMCSdkModule in sfmc_core.
  const coreChannel = MethodChannel('sfmc/sfmc_core');

  late MockMethodChannelHandle handle;
  Object? mockResult;

  setUp(() {
    mockResult = null;
    handle = mockMethodChannel(channel, handler: (_) async => mockResult);
  });

  tearDown(() {
    handle.tearDown();
    MarketingCloudSdk.resetForTesting();
  });

  test('requestSdk invokes requestMcSdk with no arguments', () async {
    await MarketingCloudSdk.requestSdk();

    expect(handle.calls.single.method, 'requestMcSdk');
    expect(handle.calls.single.arguments, isNull);
  });

  group('Tags', () {
    test('addTag forwards the tag', () async {
      await MarketingCloudSdk.addTag('vip');

      expect(handle.calls.single.arguments, {'tag': 'vip'});
    });

    test('addTags forwards the list', () async {
      await MarketingCloudSdk.addTags(['vip', 'beta']);

      expect(handle.calls.single.arguments, {
        'tags': ['vip', 'beta']
      });
    });

    test('removeTag forwards the tag', () async {
      await MarketingCloudSdk.removeTag('vip');

      expect(handle.calls.single.method, 'removeTag');
      expect(handle.calls.single.arguments, {'tag': 'vip'});
    });

    test('removeTags forwards the list', () async {
      await MarketingCloudSdk.removeTags(['vip', 'beta']);

      expect(handle.calls.single.method, 'removeTags');
      expect(handle.calls.single.arguments, {
        'tags': ['vip', 'beta']
      });
    });

    group('getTags', () {
      test('returns null when the channel returns null', () async {
        expect(await MarketingCloudSdk.getTags(), isNull);
      });

      test('returns the list of tags', () async {
        mockResult = ['vip', 'beta'];

        expect(await MarketingCloudSdk.getTags(), ['vip', 'beta']);
      });
    });
  });

  group('Attributes & Identity', () {
    test('getAttributes delegates to SFMCSdkModule.getAttributes', () async {
      final coreHandle = mockMethodChannel(coreChannel,
          handler: (_) async => <Object?, Object?>{'a': '1'});
      addTearDown(coreHandle.tearDown);

      // ignore: deprecated_member_use_from_same_package
      final attrs = await MarketingCloudSdk.getAttributes();

      expect(attrs, {'a': '1'});
      expect(coreHandle.calls.single.method, 'getAttributes');
      expect(handle.calls, isEmpty);
    });

    test('getDeviceId returns the channel result', () async {
      mockResult = 'device-1';

      expect(await MarketingCloudSdk.getDeviceId(), 'device-1');
      expect(handle.calls.single.method, 'getDeviceId');
    });

    test('getContactKey delegates to SFMCSdkModule.getProfileId', () async {
      final coreHandle =
          mockMethodChannel(coreChannel, handler: (_) async => 'profile-1');
      addTearDown(coreHandle.tearDown);

      // ignore: deprecated_member_use_from_same_package
      final contactKey = await MarketingCloudSdk.getContactKey();

      expect(contactKey, 'profile-1');
      expect(coreHandle.calls.single.method, 'getProfileId');
      expect(handle.calls, isEmpty);
    });

    test('setSignedString forwards a non-null value', () async {
      await MarketingCloudSdk.setSignedString('jwt-token');

      expect(handle.calls.single.arguments, {'signedString': 'jwt-token'});
    });

    test('setSignedString forwards null to clear the value', () async {
      await MarketingCloudSdk.setSignedString(null);

      expect(handle.calls.single.arguments, {'signedString': null});
    });

    test('getSignedString returns the channel result', () async {
      mockResult = 'jwt-token';

      expect(await MarketingCloudSdk.getSignedString(), 'jwt-token');
    });
  });

  group('PI Analytics', () {
    test('enablePiAnalytics invokes enablePiAnalytics', () async {
      await MarketingCloudSdk.enablePiAnalytics();

      expect(handle.calls.single.method, 'enablePiAnalytics');
    });

    test('disablePiAnalytics invokes disablePiAnalytics', () async {
      await MarketingCloudSdk.disablePiAnalytics();

      expect(handle.calls.single.method, 'disablePiAnalytics');
    });

    test('isPiAnalyticsEnabled returns the channel result when true', () async {
      mockResult = true;

      expect(await MarketingCloudSdk.isPiAnalyticsEnabled(), isTrue);
    });

    test('isPiAnalyticsEnabled defaults to false when the channel returns null',
        () async {
      expect(await MarketingCloudSdk.isPiAnalyticsEnabled(), isFalse);
    });
  });

  group('Analytics', () {
    test('enableAnalytics invokes enableAnalytics', () async {
      await MarketingCloudSdk.enableAnalytics();

      expect(handle.calls.single.method, 'enableAnalytics');
    });

    test('disableAnalytics invokes disableAnalytics', () async {
      await MarketingCloudSdk.disableAnalytics();

      expect(handle.calls.single.method, 'disableAnalytics');
    });

    test('isAnalyticsEnabled returns the channel result when true', () async {
      mockResult = true;

      expect(await MarketingCloudSdk.isAnalyticsEnabled(), isTrue);
    });

    test('isAnalyticsEnabled defaults to false when the channel returns null',
        () async {
      expect(await MarketingCloudSdk.isAnalyticsEnabled(), isFalse);
    });
  });

  group('Logging', () {
    test('enableLogging invokes enableLogging', () async {
      await MarketingCloudSdk.enableLogging();

      expect(handle.calls.single.method, 'enableLogging');
    });

    test('disableLogging invokes disableLogging', () async {
      await MarketingCloudSdk.disableLogging();

      expect(handle.calls.single.method, 'disableLogging');
    });
  });

  group('Registration', () {
    test('setRegistrationCallback invokes setRegistrationCallback', () async {
      await MarketingCloudSdk.setRegistrationCallback();

      expect(handle.calls.single.method, 'setRegistrationCallback');
    });

    test('unsetRegistrationCallback invokes unsetRegistrationCallback',
        () async {
      await MarketingCloudSdk.unsetRegistrationCallback();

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
            MarketingCloudSdk.registrationEvents.listen(events.add);
        addTearDown(subscription.cancel);
        await Future<void>.delayed(Duration.zero);

        sink.success({'deviceId': 'device-1', 'registered': true});
        await Future<void>.delayed(Duration.zero);

        expect(events, hasLength(1));
        expect(events.single, {'deviceId': 'device-1', 'registered': true});
      });

      test('caches the stream across repeated accesses until reset', () {
        expect(
          MarketingCloudSdk.registrationEvents,
          same(MarketingCloudSdk.registrationEvents),
        );

        MarketingCloudSdk.resetForTesting();

        expect(
          MarketingCloudSdk.registrationEvents,
          isA<Stream<Map<String, dynamic>>>(),
        );
      });

      test('is released when the app detaches from the engine', () async {
        final firstStream = MarketingCloudSdk.registrationEvents;

        TestWidgetsFlutterBinding.instance
            .handleAppLifecycleStateChanged(AppLifecycleState.detached);
        await Future<void>.delayed(Duration.zero);

        expect(MarketingCloudSdk.registrationEvents, isNot(same(firstStream)));
      });
    });
  });

  group('Location', () {
    test('enableLocation invokes enableLocation', () async {
      await MarketingCloudSdk.enableLocation();

      expect(handle.calls.single.method, 'enableLocation');
    });

    test('disableLocation invokes disableLocation', () async {
      await MarketingCloudSdk.disableLocation();

      expect(handle.calls.single.method, 'disableLocation');
    });

    test('isLocationEnabled returns the channel result when true', () async {
      mockResult = true;

      expect(await MarketingCloudSdk.isLocationEnabled(), isTrue);
    });

    test('isLocationEnabled defaults to false when the channel returns null',
        () async {
      expect(await MarketingCloudSdk.isLocationEnabled(), isFalse);
    });

    test('startWatchingLocation invokes startWatchingLocation', () async {
      await MarketingCloudSdk.startWatchingLocation();

      expect(handle.calls.single.method, 'startWatchingLocation');
    });

    test('stopWatchingLocation invokes stopWatchingLocation', () async {
      await MarketingCloudSdk.stopWatchingLocation();

      expect(handle.calls.single.method, 'stopWatchingLocation');
    });

    test('isWatchingLocation returns the channel result when true', () async {
      mockResult = true;

      expect(await MarketingCloudSdk.isWatchingLocation(), isTrue);
    });

    test('isWatchingLocation defaults to false when the channel returns null',
        () async {
      expect(await MarketingCloudSdk.isWatchingLocation(), isFalse);
    });

    group('getLastKnownLocation', () {
      test('returns null when the channel result is not a Map', () async {
        mockResult = null;

        expect(await MarketingCloudSdk.getLastKnownLocation(), isNull);
      });

      test('coerces keys and values to strings, defaulting null values to ""',
          () async {
        mockResult = <Object?, Object?>{
          'latitude': 37.7749,
          'longitude': -122.4194,
          'accuracy': null,
        };

        final location = await MarketingCloudSdk.getLastKnownLocation();

        expect(location, {
          'latitude': '37.7749',
          'longitude': '-122.4194',
          'accuracy': '',
        });
      });
    });
  });

  group('Proximity', () {
    test('enableProximityMessaging invokes enableProximityMessaging', () async {
      await MarketingCloudSdk.enableProximityMessaging();

      expect(handle.calls.single.method, 'enableProximityMessaging');
    });

    test('disableProximityMessaging invokes disableProximityMessaging',
        () async {
      await MarketingCloudSdk.disableProximityMessaging();

      expect(handle.calls.single.method, 'disableProximityMessaging');
    });

    test('isProximityMessagingEnabled returns the channel result when true',
        () async {
      mockResult = true;

      expect(await MarketingCloudSdk.isProximityMessagingEnabled(), isTrue);
    });

    test(
        'isProximityMessagingEnabled defaults to false when the channel '
        'returns null', () async {
      expect(await MarketingCloudSdk.isProximityMessagingEnabled(), isFalse);
    });
  });
}
