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
import PushFeatureSDK

public class SfmcPushPlugin: NSObject, FlutterPlugin, FlutterApplicationLifeCycleDelegate {

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "sfmc/push",
            binaryMessenger: registrar.messenger()
        )
        let instance = SfmcPushPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.addApplicationDelegate(instance)
    }

    // MARK: - Application Lifecycle

    public func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) -> Bool {
        PushFeature.requestSdk { pushFeature in
            pushFeature?.setNotificationUserInfo(userInfo)
        }
        completionHandler(.newData)
        return true
    }

    // MARK: - Method Channel

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestPushSdk":
            handleRequestSdk(result)
        case "enablePush":
            handleSetPushEnabled(true, result: result)
        case "disablePush":
            handleSetPushEnabled(false, result: result)
        case "isPushEnabled":
            handleIsPushEnabled(result)
        case "getPushToken":
            handleGetPushToken(result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Push

    private func handleRequestSdk(_ result: @escaping FlutterResult) {
        PushFeature.requestSdk { _ in
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleSetPushEnabled(_ enabled: Bool, result: @escaping FlutterResult) {
        PushFeature.requestSdk { api in
            api?.setPushEnabled(pushEnabled: enabled)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleIsPushEnabled(_ result: @escaping FlutterResult) {
        PushFeature.requestSdk { api in
            guard let api = api else { return Self.sdkNotReady(result) }
            let enabled = api.isPushEnabled()
            DispatchQueue.main.async { result(enabled) }
        }
    }

    /// Dispatches an `SDK_NOT_READY` FlutterError to main. Used by getters that
    /// cannot supply a sensible fallback when the native SDK is nil.
    private static func sdkNotReady(_ result: @escaping FlutterResult) {
        DispatchQueue.main.async {
            result(FlutterError(
                code: "SDK_NOT_READY",
                message: "Push SDK is not initialized",
                details: nil))
        }
    }

    private func handleGetPushToken(_ result: @escaping FlutterResult) {
        PushFeature.requestSdk { api in
            let token = api?.deviceToken()
            DispatchQueue.main.async { result(token) }
        }
    }
}
