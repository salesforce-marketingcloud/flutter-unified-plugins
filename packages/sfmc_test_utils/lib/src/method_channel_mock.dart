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

/// Records a single `invokeMethod` call made through a mocked [MethodChannel]:
/// the method name and the raw arguments (pre-codec-round-trip) passed by the
/// caller.
class RecordedMethodCall {
  const RecordedMethodCall(this.method, this.arguments);

  /// The method name passed to `invokeMethod`.
  final String method;

  /// The raw arguments object passed to `invokeMethod`. Note this is
  /// captured *before* it round-trips through [StandardMethodCodec], so maps
  /// here are whatever type the caller built (e.g. `Map<String, String>`),
  /// not the `Map<dynamic, dynamic>` a real platform reply would produce. Use
  /// [MockMethodChannel.mockMethodCallHandlerCodec] semantics or decode
  /// through the channel's codec if you need to assert on the wire shape.
  final Object? arguments;

  @override
  String toString() => 'RecordedMethodCall($method, $arguments)';
}

/// Installs a mock handler on [channel] via
/// [TestDefaultBinaryMessenger.setMockMethodCallHandler], records every call
/// received, and returns whatever [handler] returns (or `null` if omitted).
///
/// Returns a [MockMethodChannelHandle] which exposes the recorded calls and a
/// [MockMethodChannelHandle.tearDown] method that must be called (typically
/// from `tearDown()`) to remove the mock handler — otherwise it leaks across
/// tests since `MethodChannel` handlers are process-global test state.
MockMethodChannelHandle mockMethodChannel(
  MethodChannel channel, {
  Future<Object?> Function(MethodCall call)? handler,
}) {
  final calls = <RecordedMethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall call) async {
    calls.add(RecordedMethodCall(call.method, call.arguments));
    if (handler != null) {
      return handler(call);
    }
    return null;
  });
  return MockMethodChannelHandle._(channel, calls);
}

/// Handle returned by [mockMethodChannel]. Holds the list of calls recorded
/// so far and knows how to remove its own mock handler.
class MockMethodChannelHandle {
  MockMethodChannelHandle._(this._channel, this.calls);

  final MethodChannel _channel;

  /// Every call received since this handle was created, in call order.
  final List<RecordedMethodCall> calls;

  /// Removes the mock handler from the channel. Call this in `tearDown()`.
  void tearDown() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  }
}
