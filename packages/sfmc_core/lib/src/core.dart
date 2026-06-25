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

import '../src/events.dart';

/// Log levels for the native Marketing Cloud SDK.
enum LogLevel {
  debug,
  warn,
  error,
  none,
}

/// Flutter bridge for SFMC Core SDK — identity, attributes, events, logging.
class SFMCSdkModule {
  static const MethodChannel _channel = MethodChannel('sfmc/sfmc_core');

  /// Requests the SFMC Core SDK. Call this before using any other methods.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk/-s-f-m-c-sdk/request-sdk.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html).
  static Future<void> requestSdk() async {
    await _channel.invokeMethod('requestSfmcSdk');
  }

  /// Sets the profile identifier for the device's user.
  ///
  /// [profileId] The value to be set as the profile id of the device's user.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity-editor/profile-id.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(py)profileId).
  static Future<void> setProfileId(String profileId) async {
    await _channel.invokeMethod('setProfileId', {'profileId': profileId});
  }

  /// Returns the profile identifier currently set on the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/profile-id.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityInfo.html#/c:@M@SFMCSDK@objc(pl)SFIdentityInfo(py)profileId).
  static Future<String?> getProfileId() async {
    return await _channel.invokeMethod<String>('getProfileId');
  }

  /// Sets the value of an attribute in the identity.
  ///
  /// [key] The name of the attribute to be set.
  /// [value] The value of the attribute to be set.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-attributes-editor/put.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(im)addAttributeWithKey:value:).
  static Future<void> setAttribute(String key, String value) async {
    await _channel.invokeMethod('setAttribute', {'key': key, 'value': value});
  }

  /// Clears the value of an attribute in the identity.
  ///
  /// [key] The name of the attribute whose value should be cleared.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-attributes-editor/clear.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(im)clearAttributeWithKey:).
  static Future<void> clearAttribute(String key) async {
    await _channel.invokeMethod('clearAttribute', {'key': key});
  }

  /// Sets multiple attributes in the identity at once.
  ///
  /// [attributes] A map of key-value pairs to set.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-attributes-editor/set.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(im)addAttributesWithAttributes:).
  static Future<void> setAttributes(Map<String, String> attributes) async {
    await _channel.invokeMethod('setAttributes', {'attributes': attributes});
  }

  /// Returns the map of attributes set in the identity.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/attributes.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityInfo.html#/c:@M@SFMCSDK@objc(pl)SFIdentityInfo(py)attributes).
  static Future<Map<String, String>?> getAttributes() async {
    final result = await _channel.invokeMethod('getAttributes');
    if (result == null) return null;
    final raw = result as Map;
    return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
  }

  /// Clears all attributes from the identity.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/-builder/clear-attributes.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(im)clearAllAttributes).
  static Future<void> clearAllAttributes() async {
    await _channel.invokeMethod('clearAllAttributes');
  }

  /// Returns the party identification name currently set on the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/party-identification-name.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityInfo.html#/c:@M@SFMCSDK@objc(pl)SFIdentityInfo(py)partyIdentificationName).
  static Future<String?> getPartyIdentificationName() async {
    return await _channel.invokeMethod<String>('getPartyIdentificationName');
  }

  /// Sets the party identification name for the device's user.
  ///
  /// [name] The display name or full name of the user.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity-editor/party-identification-name.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(py)partyIdentificationName).
  static Future<void> setPartyIdentificationName(String name) async {
    await _channel.invokeMethod('setPartyIdentificationName', {'name': name});
  }

  /// Returns the party identification number currently set on the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/party-identification-number.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityInfo.html#/c:@M@SFMCSDK@objc(pl)SFIdentityInfo(py)partyIdentificationNumber).
  static Future<String?> getPartyIdentificationNumber() async {
    return await _channel.invokeMethod<String>('getPartyIdentificationNumber');
  }

  /// Sets the party identification number for the device's user.
  ///
  /// [number] A unique identifier number for the user.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity-editor/party-identification-number.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(py)partyIdentificationNumber).
  static Future<void> setPartyIdentificationNumber(String number) async {
    await _channel
        .invokeMethod('setPartyIdentificationNumber', {'number': number});
  }

  /// Returns the party identification type currently set on the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity/party-identification-type.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityInfo.html#/c:@M@SFMCSDK@objc(pl)SFIdentityInfo(py)partyIdentificationType).
  static Future<String?> getPartyIdentificationType() async {
    return await _channel.invokeMethod<String>('getPartyIdentificationType');
  }

  /// Sets the party identification type for the device's user.
  ///
  /// [type] The category or classification for the user.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.identity/-identity-editor/party-identification-type.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Protocols/IdentityModifier.html#/c:@M@SFMCSDK@objc(pl)SFIdentityModifier(py)partyIdentificationType).
  static Future<void> setPartyIdentificationType(String type) async {
    await _channel.invokeMethod('setPartyIdentificationType', {'type': type});
  }

  /// Tracks an event, which could result in actions such as an In-App Message
  /// being displayed.
  ///
  /// [event] An [SFMCEvent] instance (e.g., [CustomEvent], [CartEvent]).
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk/-s-f-m-c-sdk/-companion/track.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html#/c:@CM@SFMCSDK@objc(cs)SFMCSdk(cm)trackWithEvent:).
  static Future<void> track(SFMCEvent event) async {
    await _channel.invokeMethod('track', {'event': event.toMap()});
  }

  /// Tracks an event and sends it immediately without waiting for the next
  /// batch cycle.
  ///
  /// [event] An [SFMCEvent] instance (e.g., [CustomEvent], [CartEvent]).
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk/-s-f-m-c-sdk/-companion/send-immediate.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html#/c:@CM@SFMCSDK@objc(cs)SFMCSdk(cm)sendImmediateWithEvent:).
  static Future<void> sendImmediate(SFMCEvent event) async {
    await _channel.invokeMethod('sendImmediate', {'event': event.toMap()});
  }

  /// Flushes all queued events to the Marketing Cloud servers immediately.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk/-s-f-m-c-sdk/-companion/flush.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html#/c:@CM@SFMCSDK@objc(cs)SFMCSdk(cm)flush).
  static Future<void> flush() async {
    await _channel.invokeMethod('flush');
  }

  /// Sets the log level for the native Marketing Cloud SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.logging/-log-level/index.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html#/c:@M@SFMCSDK@objc(cs)SFMCSdk(cm)setLoggerWithLogLevel:logOutputter:).
  static Future<void> setLogging(LogLevel level) async {
    await _channel
        .invokeMethod('setLogging', {'level': level.name.toUpperCase()});
  }

  /// Returns the current SDK state for diagnostics. This is normally a
  /// `Map<dynamic, dynamic>` of the SDK's JSON state, but the native SDK can
  /// emit non-strict JSON that fails to parse, in which case the raw JSON
  /// `String` is returned instead. Callers should handle both (see the example
  /// app's Debug tab). Mirrors the React Native unified plugin's contract.
  ///
  /// The return type is intentionally `dynamic` to cover both shapes. Parse it
  /// defensively, e.g.:
  ///
  /// ```dart
  /// final state = await SFMCSdkModule.getSdkState();
  /// final Map<String, dynamic> json = switch (state) {
  ///   final Map map => Map<String, dynamic>.from(map),
  ///   final String s => jsonDecode(s) as Map<String, dynamic>,
  ///   _ => <String, dynamic>{},
  /// };
  /// ```
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk/-s-f-m-c-sdk/get-sdk-state.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/SFMCSdk.html#/c:@M@SFMCSDK@objc(cs)SFMCSdk(cm)state).
  static Future<dynamic> getSdkState() async {
    return await _channel.invokeMethod('getSdkState');
  }
}
