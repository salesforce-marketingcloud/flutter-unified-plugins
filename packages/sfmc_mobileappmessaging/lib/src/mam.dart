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

/// Flutter bridge for the Salesforce MobileAppMessaging SDK.
class MobileAppMessaging {
  static const MethodChannel _channel =
      MethodChannel('sfmc/mobileappmessaging');
  static const EventChannel _eventChannel = EventChannel('sfmc/mam_events');
  static Stream<Map<String, dynamic>>? _registrationStream;
  static _MamLifecycleObserver? _lifecycleObserver;

  /// Registers a lifecycle observer (once) so the cached registration stream is
  /// released when the app is detached, avoiding leaks and stale listeners
  /// across the Flutter engine lifecycle (e.g. add-to-app re-attach).
  static void _ensureLifecycleObserver() {
    if (_lifecycleObserver != null) return;
    final observer = _MamLifecycleObserver();
    WidgetsBinding.instance.addObserver(observer);
    _lifecycleObserver = observer;
  }

  /// Releases the cached registration stream. Invoked when the app is detached
  /// from the engine.
  static void _disposeLifecycle() {
    _registrationStream = null;
    if (_lifecycleObserver != null) {
      WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
      _lifecycleObserver = null;
    }
  }

  /// Requests the MobileAppMessaging SDK module. Call this before using any
  /// other MobileAppMessaging methods.
  static Future<void> requestSdk() async {
    await _channel.invokeMethod('requestMamSdk');
  }

  /// Returns the deviceId used by Mobile App Messaging to identify the device.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.registration/-registration-manager/get-device-id.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)deviceIdentifier).
  static Future<String?> getDeviceId() async {
    return await _channel.invokeMethod<String>('getDeviceId');
  }

  /// Enables analytics in the Mobile App Messaging SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.analytics/-analytics-manager/enable-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)setAnalyticsEnabled:).
  static Future<void> enableAnalytics() async {
    await _channel.invokeMethod('enableAnalytics');
  }

  /// Disables analytics in the Mobile App Messaging SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.analytics/-analytics-manager/disable-analytics.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)setAnalyticsEnabled:).
  static Future<void> disableAnalytics() async {
    await _channel.invokeMethod('disableAnalytics');
  }

  /// Checks if analytics is enabled in the Mobile App Messaging SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.analytics/-analytics-manager/are-analytics-enabled.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)isAnalyticsEnabled).
  static Future<bool> isAnalyticsEnabled() async {
    final result = await _channel.invokeMethod<bool>('isAnalyticsEnabled');
    return result ?? false;
  }

  /// Registers a callback to receive registration change events from the SDK.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.registration/-registration-manager/register-for-registration-events.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)setRegistrationCallback:).
  static Future<void> setRegistrationCallback() async {
    await _channel.invokeMethod('setRegistrationCallback');
  }

  /// Unregisters the registration change callback.
  ///
  /// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/mobileappmessaging/com.salesforce.marketingcloud.mobileappmessaging.registration/-registration-manager/unregister-for-registration-events.html)
  /// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/MAMSdk/2.0/Classes/MobileAppMessaging.html#/c:@CM@MobileAppMessagingSDK@objc(cs)SFMobileAppMessaging(im)unsetRegistrationCallback).
  static Future<void> unsetRegistrationCallback() async {
    await _channel.invokeMethod('unsetRegistrationCallback');
  }

  /// A broadcast stream of registration events. Emits maps containing
  /// registration data whenever the registration changes.
  static Stream<Map<String, dynamic>> get registrationEvents {
    _ensureLifecycleObserver();
    _registrationStream ??= _eventChannel
        .receiveBroadcastStream()
        .map((event) => Map<String, dynamic>.from(event as Map));
    return _registrationStream!;
  }
}

/// Observes app lifecycle and releases [MobileAppMessaging]'s cached stream
/// when the app is detached from the engine.
class _MamLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      MobileAppMessaging._disposeLifecycle();
    }
  }
}
