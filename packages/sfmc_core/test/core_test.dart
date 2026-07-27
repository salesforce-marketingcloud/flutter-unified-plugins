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
import 'package:sfmc_core/sfmc_core.dart';
import 'package:sfmc_test_utils/sfmc_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('sfmc/sfmc_core');

  late MockMethodChannelHandle handle;
  Object? mockResult;

  setUp(() {
    mockResult = null;
    handle = mockMethodChannel(channel, handler: (_) async => mockResult);
  });

  tearDown(() {
    handle.tearDown();
  });

  test('requestSdk invokes requestSfmcSdk with no arguments', () async {
    await SFMCSdkModule.requestSdk();

    expect(handle.calls.single.method, 'requestSfmcSdk');
    expect(handle.calls.single.arguments, isNull);
  });

  test('setProfileId forwards the profileId', () async {
    await SFMCSdkModule.setProfileId('user-1');

    expect(handle.calls.single.method, 'setProfileId');
    expect(handle.calls.single.arguments, {'profileId': 'user-1'});
  });

  test('getProfileId returns the channel result', () async {
    mockResult = 'user-1';

    expect(await SFMCSdkModule.getProfileId(), 'user-1');
    expect(handle.calls.single.method, 'getProfileId');
  });

  test('setAttribute forwards key and value', () async {
    await SFMCSdkModule.setAttribute('favColor', 'blue');

    expect(handle.calls.single.arguments, {'key': 'favColor', 'value': 'blue'});
  });

  test('clearAttribute forwards the key', () async {
    await SFMCSdkModule.clearAttribute('favColor');

    expect(handle.calls.single.method, 'clearAttribute');
    expect(handle.calls.single.arguments, {'key': 'favColor'});
  });

  test('setAttributes forwards the full map', () async {
    await SFMCSdkModule.setAttributes({'a': '1', 'b': '2'});

    expect(handle.calls.single.arguments, {
      'attributes': {'a': '1', 'b': '2'}
    });
  });

  group('getAttributes', () {
    test('returns null when the channel returns null', () async {
      mockResult = null;

      expect(await SFMCSdkModule.getAttributes(), isNull);
    });

    test('coerces keys and values to strings', () async {
      mockResult = <Object?, Object?>{'a': 1, 'b': 'two', 'c': null};

      final attrs = await SFMCSdkModule.getAttributes();

      expect(attrs, {'a': '1', 'b': 'two', 'c': ''});
    });
  });

  test('clearAllAttributes invokes with no arguments', () async {
    await SFMCSdkModule.clearAllAttributes();

    expect(handle.calls.single.method, 'clearAllAttributes');
    expect(handle.calls.single.arguments, isNull);
  });

  test('getPartyIdentificationName returns the channel result', () async {
    mockResult = 'Jane Doe';

    expect(await SFMCSdkModule.getPartyIdentificationName(), 'Jane Doe');
  });

  test('setPartyIdentificationName forwards the name', () async {
    await SFMCSdkModule.setPartyIdentificationName('Jane Doe');

    expect(handle.calls.single.arguments, {'name': 'Jane Doe'});
  });

  test('getPartyIdentificationNumber returns the channel result', () async {
    mockResult = '12345';

    expect(await SFMCSdkModule.getPartyIdentificationNumber(), '12345');
  });

  test('setPartyIdentificationNumber forwards the number', () async {
    await SFMCSdkModule.setPartyIdentificationNumber('12345');

    expect(handle.calls.single.arguments, {'number': '12345'});
  });

  test('getPartyIdentificationType returns the channel result', () async {
    mockResult = 'employee';

    expect(await SFMCSdkModule.getPartyIdentificationType(), 'employee');
  });

  test('setPartyIdentificationType forwards the type', () async {
    await SFMCSdkModule.setPartyIdentificationType('employee');

    expect(handle.calls.single.arguments, {'type': 'employee'});
  });

  group('track / sendImmediate', () {
    test('track serializes the event via toMap', () async {
      await SFMCSdkModule.track(CustomEvent(name: 'viewed'));

      expect(handle.calls.single.method, 'track');
      expect(handle.calls.single.arguments, {
        'event': {'objType': 'CustomEvent', 'name': 'viewed'}
      });
    });

    test('sendImmediate serializes the event via toMap', () async {
      await SFMCSdkModule.sendImmediate(SystemEvent(name: 'crash'));

      expect(handle.calls.single.method, 'sendImmediate');
      expect(handle.calls.single.arguments, {
        'event': {'objType': 'SystemEvent', 'name': 'crash'}
      });
    });
  });

  test('flush invokes with no arguments', () async {
    await SFMCSdkModule.flush();

    expect(handle.calls.single.method, 'flush');
    expect(handle.calls.single.arguments, isNull);
  });

  group('setLogging', () {
    test('sends the uppercased level name for every LogLevel', () async {
      for (final level in LogLevel.values) {
        await SFMCSdkModule.setLogging(level);
      }

      expect(handle.calls.map((c) => c.arguments), [
        {'level': 'DEBUG'},
        {'level': 'WARN'},
        {'level': 'ERROR'},
        {'level': 'NONE'},
      ]);
    });
  });

  group('getSdkState', () {
    test('returns a Map result as-is', () async {
      mockResult = {'sdkVersion': '11.0'};

      expect(await SFMCSdkModule.getSdkState(), {'sdkVersion': '11.0'});
    });

    test('returns a String result as-is when native emits non-strict JSON',
        () async {
      mockResult = '{not strictly valid json}';

      expect(await SFMCSdkModule.getSdkState(), '{not strictly valid json}');
    });
  });
}
