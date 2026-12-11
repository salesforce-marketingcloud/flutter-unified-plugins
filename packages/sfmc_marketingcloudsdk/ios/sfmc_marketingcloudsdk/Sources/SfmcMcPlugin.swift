// Copyright 2026 Salesforce, Inc.
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
//    this list of conditions and the following disclaimer.
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
// 3. Neither the name of Salesforce nor the names of its contributors may be
//    used to endorse or promote products derived from this software without
//    specific prior written permission.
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

import Flutter
import UIKit
import MarketingCloudSDK

public class SfmcMcPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?
    private var channel: FlutterMethodChannel?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "sfmc/marketingcloudsdk",
            binaryMessenger: registrar.messenger()
        )
        let eventChannel = FlutterEventChannel(
            name: "sfmc/mc_events",
            binaryMessenger: registrar.messenger()
        )
        let instance = SfmcMcPlugin()
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)
        eventChannel.setStreamHandler(instance)
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestMcSdk":
            handleRequestSdk(result)

        // Tags
        case "addTag":
            handleAddTag(call, result: result)
        case "addTags":
            handleAddTags(call, result: result)
        case "removeTag":
            handleRemoveTag(call, result: result)
        case "removeTags":
            handleRemoveTags(call, result: result)
        case "getTags":
            handleGetTags(result)

        // Attributes & Identity
        // getAttributes/getContactKey are owned by sfmc_core (unified
        // identity); the Dart deprecated wrappers delegate there.
        case "getDeviceId":
            handleGetDeviceId(result)
        case "setSignedString":
            handleSetSignedString(call, result: result)
        case "getSignedString":
            handleGetSignedString(result)

        // PI Analytics
        case "enablePiAnalytics":
            handleSetPiAnalyticsEnabled(true, result: result)
        case "disablePiAnalytics":
            handleSetPiAnalyticsEnabled(false, result: result)
        case "isPiAnalyticsEnabled":
            handleIsPiAnalyticsEnabled(result)

        // Analytics
        case "enableAnalytics":
            handleSetAnalyticsEnabled(true, result: result)
        case "disableAnalytics":
            handleSetAnalyticsEnabled(false, result: result)
        case "isAnalyticsEnabled":
            handleIsAnalyticsEnabled(result)

        // Logging
        case "enableLogging":
            handleSetLoggingEnabled(true, result: result)
        case "disableLogging":
            handleSetLoggingEnabled(false, result: result)

        // Registration
        case "setRegistrationCallback":
            handleSetRegistrationCallback(result)
        case "unsetRegistrationCallback":
            handleUnsetRegistrationCallback(result)

        // Location
        case "enableLocation":
            handleSetLocationEnabled(true, result: result)
        case "disableLocation":
            handleSetLocationEnabled(false, result: result)
        case "isLocationEnabled":
            handleIsLocationEnabled(result)
        case "startWatchingLocation":
            handleStartWatchingLocation(result)
        case "stopWatchingLocation":
            handleStopWatchingLocation(result)
        case "isWatchingLocation":
            handleIsWatchingLocation(result)
        case "getLastKnownLocation":
            handleGetLastKnownLocation(result)

        // Proximity — stubs on iOS (Android-only capability)
        case "enableProximityMessaging", "disableProximityMessaging":
            result(nil)
        case "isProximityMessagingEnabled":
            result(false)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - SDK Init

    private func handleRequestSdk(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.addTag("Flutter")
            DispatchQueue.main.async { result(nil) }
        }
    }

    /// Dispatches an `SDK_NOT_READY` FlutterError to main. Used by getters that
    /// cannot supply a sensible fallback when the native SDK is nil.
    private static func sdkNotReady(_ result: @escaping FlutterResult) {
        DispatchQueue.main.async {
            result(FlutterError(
                code: "SDK_NOT_READY",
                message: "MarketingCloud SDK is not initialized",
                details: nil))
        }
    }

    // MARK: - Tags

    private func handleAddTag(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let tag = args["tag"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "tag required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.addTag(tag)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleAddTags(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let tags = args["tags"] as? [String] else {
            result(FlutterError(code: "INVALID_ARGS", message: "tags required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.addTags(tags)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleRemoveTag(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let tag = args["tag"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "tag required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.removeTag(tag)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleRemoveTags(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let tags = args["tags"] as? [String] else {
            result(FlutterError(code: "INVALID_ARGS", message: "tags required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            for tag in tags { _ = sdk?.removeTag(tag) }
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleGetTags(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let tags: [String]
            if let sdkTags = sdk?.tags() {
                tags = Array(sdkTags).compactMap { $0 as? String }
            } else {
                tags = [String]()
            }
            DispatchQueue.main.async { result(tags) }
        }
    }

    // MARK: - Attributes & Identity

    private func handleGetDeviceId(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let deviceId = sdk?.deviceIdentifier()
            DispatchQueue.main.async { result(deviceId) }
        }
    }

    private func handleSetSignedString(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        // signedString may legitimately be nil (clears the stored token), so it is
        // extracted optionally rather than guarded — matching the Android bridge.
        let args = call.arguments as? [String: Any]
        let signedString = args?["signedString"] as? String
        MarketingCloudSdk.requestSdk { sdk in
            // The native setter returns a BOOL; discard it so this matches the Dart
            // `Future<void>` contract and the Android handler, which also return null.
            _ = sdk?.setSignedString(signedString)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleGetSignedString(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let signedString = sdk?.signedString()
            DispatchQueue.main.async { result(signedString) }
        }
    }

    // MARK: - PI Analytics

    private func handleSetPiAnalyticsEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.setPiAnalyticsEnabled(enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsPiAnalyticsEnabled(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            guard let sdk = sdk else { return Self.sdkNotReady(result) }
            let enabled = sdk.isPiAnalyticsEnabled()
            DispatchQueue.main.async { result(enabled) }
        }
    }

    // MARK: - Analytics

    private func handleSetAnalyticsEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.setAnalyticsEnabled(enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsAnalyticsEnabled(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            guard let sdk = sdk else { return Self.sdkNotReady(result) }
            let enabled = sdk.isAnalyticsEnabled()
            DispatchQueue.main.async { result(enabled) }
        }
    }

    // MARK: - Logging

    private func handleSetLoggingEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.setDebugLoggingEnabled(enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    // MARK: - Registration

    private func handleUnsetRegistrationCallback(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.unsetRegistrationCallback()
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleSetRegistrationCallback(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { [weak self] sdk in
            sdk?.setRegistrationCallback { registration in
                let payload = self?.sanitizeForChannel(registration)
                DispatchQueue.main.async { self?.eventSink?(payload) }
            }
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func sanitizeForChannel(_ obj: Any?) -> [String: Any] {
        guard let dict = obj as? [AnyHashable: Any] else { return [:] }
        var result: [String: Any] = [:]
        for (key, value) in dict {
            guard let k = key as? String else { continue }
            if let nested = value as? [AnyHashable: Any] {
                result[k] = sanitizeForChannel(nested)
            } else if let array = value as? [Any] {
                result[k] = array.map { item in
                    (item as? [AnyHashable: Any]).map { sanitizeForChannel($0) } ?? item
                }
            } else {
                result[k] = value
            }
        }
        return result
    }

    // MARK: - Location
    // Developer override on SFMarketingCloudSdk. Watch is a distinct API from the
    // enablement flag — keep them separate on the JS surface.

    private func handleSetLocationEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.setLocationEnabled(enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsLocationEnabled(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            guard let sdk = sdk else { return Self.sdkNotReady(result) }
            let enabled = sdk.isLocationEnabled()
            DispatchQueue.main.async { result(enabled) }
        }
    }

    private func handleStartWatchingLocation(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.startWatchingLocation()
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleStopWatchingLocation(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.stopWatchingLocation()
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsWatchingLocation(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            guard let sdk = sdk else { return Self.sdkNotReady(result) }
            let watching = sdk.watchingLocation()
            DispatchQueue.main.async { result(watching) }
        }
    }

    private func handleGetLastKnownLocation(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let location = sdk?.lastKnownLocation()
            // Normalize empty → nil so Dart consumers have one "no location"
            // contract (nil), matching the Android stub.
            let normalized = (location?.isEmpty ?? true) ? nil : location
            DispatchQueue.main.async { result(normalized) }
        }
    }

}
