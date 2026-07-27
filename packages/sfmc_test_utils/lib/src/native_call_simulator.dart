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

/// Simulates the *native* side invoking a Dart-registered
/// `setMethodCallHandler` callback on [channel] — i.e. the reverse direction
/// of a normal `invokeMethod` call.
///
/// This is for testing bidirectional bridges such as
/// `MarketingCloudSdk.registerInboxResponseListener` (native pushes
/// `onInboxMessagesChanged`) or `IamModule.setInAppMessageDecisionHandler`
/// (native pushes `onShouldShowInAppMessage` and awaits a Dart-computed
/// reply).
///
/// Encodes [method]/[arguments] with the channel's own [MethodCodec] (so any
/// registered handler decodes it exactly as it would a real platform
/// message — including the `Map<dynamic, dynamic>` type-erasure a real
/// [StandardMethodCodec] round trip produces, even if [arguments] was built
/// as a more specific map type), then feeds it through
/// [TestDefaultBinaryMessengerBinding.handlePlatformMessage].
///
/// Returns the handler's decoded reply, or `null` if no handler is
/// registered on [channel] (mirrors what a real unhandled platform channel
/// message would resolve to).
Future<Object?> simulateNativeMethodCall(
  MethodChannel channel,
  String method, [
  Object? arguments,
]) async {
  final call = MethodCall(method, arguments);
  final ByteData? replyBytes = await TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(call),
    (ByteData? _) {},
  );
  if (replyBytes == null) {
    return null;
  }
  return channel.codec.decodeEnvelope(replyBytes);
}
