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
import MobileAppMessagingSDK

public class SfmcMamPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "sfmc/mobileappmessaging",
            binaryMessenger: registrar.messenger()
        )
        let eventChannel = FlutterEventChannel(
            name: "sfmc/mam_events",
            binaryMessenger: registrar.messenger()
        )
        let instance = SfmcMamPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        eventChannel.setStreamHandler(instance)
    }

    // MARK: - Stream Handler

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    // MARK: - Method Channel

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestMamSdk":
            MobileAppMessaging.requestSdk { _ in DispatchQueue.main.async { result(nil) } }
        case "getDeviceId":
            handleGetDeviceId(result)
        case "enableAnalytics":
            handleSetAnalyticsEnabled(true, result: result)
        case "disableAnalytics":
            handleSetAnalyticsEnabled(false, result: result)
        case "isAnalyticsEnabled":
            handleIsAnalyticsEnabled(result)
        case "setRegistrationCallback":
            handleSetRegistrationCallback(result)
        case "unsetRegistrationCallback":
            handleUnsetRegistrationCallback(result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Device Identity

    private func handleGetDeviceId(_ result: @escaping FlutterResult) {
        MobileAppMessaging.requestSdk { mam in
            let deviceId = mam?.deviceIdentifier()
            DispatchQueue.main.async { result(deviceId) }
        }
    }

    // MARK: - Analytics

    private func handleSetAnalyticsEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        MobileAppMessaging.requestSdk { mam in
            mam?.setAnalyticsEnabled(enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsAnalyticsEnabled(_ result: @escaping FlutterResult) {
        MobileAppMessaging.requestSdk { mam in
            guard let mam = mam else { return Self.sdkNotReady(result) }
            let enabled = mam.isAnalyticsEnabled()
            DispatchQueue.main.async { result(enabled) }
        }
    }

    /// Dispatches an `SDK_NOT_READY` FlutterError to main. Used by getters that
    /// cannot supply a sensible fallback when the native SDK is nil.
    private static func sdkNotReady(_ result: @escaping FlutterResult) {
        DispatchQueue.main.async {
            result(FlutterError(
                code: "SDK_NOT_READY",
                message: "MobileAppMessaging SDK is not initialized",
                details: nil))
        }
    }

    // MARK: - Registration

    private func handleSetRegistrationCallback(_ result: @escaping FlutterResult) {
        MobileAppMessaging.requestSdk { [weak self] mam in
            mam?.setRegistrationCallback { registration in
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

    private func handleUnsetRegistrationCallback(_ result: @escaping FlutterResult) {
        MobileAppMessaging.requestSdk { mam in
            mam?.unsetRegistrationCallback()
            DispatchQueue.main.async { result(nil) }
        }
    }
}
