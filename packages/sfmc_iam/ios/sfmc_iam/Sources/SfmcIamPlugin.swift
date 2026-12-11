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
import SFMCSDK
import InAppMessagingFeatureSDK

public class SfmcIamPlugin: NSObject, FlutterPlugin, InAppMessageEventDelegate {

    private let eventStreamHandler = IamEventStreamHandler()

    // Retained so the plugin can invoke Dart (onShouldShowInAppMessage) when an
    // app-supplied decision handler is registered.
    private var channel: FlutterMethodChannel?

    // When the app registers a decision handler, shouldShow can no longer answer
    // immediately — it must ask Dart. Since the callback is synchronous and Dart
    // replies asynchronously, we defer: return false now, ask Dart, and re-show
    // via showInAppMessage if approved. approvedMessageIds records ids approved
    // for exactly one re-show so the re-show pass returns true once and does not
    // loop.
    private var decisionEnabled = false
    private var approvedMessageIds = Set<String>()
    private let stateLock = NSLock()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "sfmc/iam",
            binaryMessenger: registrar.messenger()
        )
        let instance = SfmcIamPlugin()
        instance.channel = channel
        registrar.addMethodCallDelegate(instance, channel: channel)

        let eventChannel = FlutterEventChannel(
            name: "sfmc/iam_events",
            binaryMessenger: registrar.messenger()
        )
        eventChannel.setStreamHandler(instance.eventStreamHandler)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestIamSdk":
            InAppMessagingFeature.requestSdk { api in
                // Register the lifecycle delegate once the module is ready so the
                // shouldShow/didShow/didClose events flow over the event channel.
                //
                // Note: The delegate is registered inside the requestSdk callback
                // to ensure it's set when the SDK is initialized. This completion
                // signals to Dart that both the SDK and event stream are ready.
                // Missing early events (if the SDK was already initialized) is
                // acceptable because IAM events are idempotent observation points.
                api?.setEventDelegate(self)
                DispatchQueue.main.async { result(nil) }
            }
        case "showInAppMessage":
            handleShowInAppMessage(call, result: result)
        case "setInAppMessageDecisionEnabled":
            handleSetDecisionEnabled(call, result: result)
        case "setInAppMessageFont":
            handleSetInAppMessageFont(call, result: result)
        case "setStatusBarColor":
            // iOS does not expose a public status-bar setter for in-app
            // messages; the call is a no-op to keep the channel cross-platform.
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - In-App Messaging

    private func handleShowInAppMessage(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let messageId = args["id"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "id required", details: nil))
            return
        }
        InAppMessagingFeature.requestSdk { api in
            api?.showInAppMessage(messageId: messageId)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleSetDecisionEnabled(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        let enabled = args?["enabled"] as? Bool ?? false
        stateLock.lock()
        decisionEnabled = enabled
        if !enabled { approvedMessageIds.removeAll() }
        stateLock.unlock()
        result(nil)
    }

    // Asks Dart whether the message should be shown. The full message is sent
    // so the app can decide on more than the id. On approval, marks the id for
    // a one-time re-show and asks the SDK to present it again.
    private func askDartShouldShow(_ message: InAppMessageDetails) {
        let messageId = message.id
        let payload = SfmcIamPlugin.serializeMessage(message)
        DispatchQueue.main.async { [weak self] in
            self?.channel?.invokeMethod("onShouldShowInAppMessage", arguments: payload) { response in
                guard let strongSelf = self, (response as? Bool) == true else { return }
                strongSelf.stateLock.lock()
                // Re-check decisionEnabled under lock so a concurrent
                // setInAppMessageDecisionEnabled(false) can't leave a stale id
                // in approvedMessageIds after the set was cleared.
                let shouldReshow = strongSelf.decisionEnabled
                if shouldReshow { strongSelf.approvedMessageIds.insert(messageId) }
                strongSelf.stateLock.unlock()
                guard shouldReshow else { return }
                InAppMessagingFeature.requestSdk { api in
                    api?.showInAppMessage(messageId: messageId)
                }
            }
        }
    }

    private func handleSetInAppMessageFont(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        let fontName = args?["fontName"] as? String
        InAppMessagingFeature.requestSdk { api in
            _ = api?.setInAppMessageFont(name: fontName)
            DispatchQueue.main.async { result(nil) }
        }
    }

    // MARK: - InAppMessageEventDelegate

    public func shouldShow(inAppMessage message: InAppMessageDetails) -> Bool {
        eventStreamHandler.send(type: "shouldShow", message: message)
        stateLock.lock()
        let deciding = decisionEnabled
        // Re-show pass for a message Dart already approved: allow once.
        let preApproved = approvedMessageIds.remove(message.id) != nil
        stateLock.unlock()

        if deciding {
            if preApproved { return true }
            // First pass: defer and ask the app to decide.
            askDartShouldShow(message)
            return false
        }
        // No decision handler registered: allow all messages by default.
        return true
    }

    public func didShow(inAppMessage message: InAppMessageDetails) {
        eventStreamHandler.send(type: "didShow", message: message)
    }

    public func didClose(inAppMessage message: InAppMessageDetails, action: InAppMessageCloseAction) {
        eventStreamHandler.send(type: "didClose", message: message)
    }

    // Maps the SDK's InAppMessageType (an Int-backed enum bridged from ObjC)
    // to a stable Dart-facing string. String(describing:) on an @objc enum is
    // non-deterministic across SDK versions, so switch explicitly and fall
    // back to "unknown" for values we don't recognize.
    private static func serializeType(_ type: InAppMessageType) -> String {
        switch type {
        case .bannerTop: return "bannerTop"
        case .bannerBottom: return "bannerBottom"
        case .fullImageFill: return "fullImageFill"
        case .full: return "full"
        case .modal: return "modal"
        case .pushPrimer: return "pushPrimer"
        default: return "unknown"
        }
    }

    // Flattens the native InAppMessageDetails into the cross-platform map
    // consumed by the Dart InAppMessage model. Only the fields the Dart layer
    // reads are included; everything is optional so partially-populated
    // messages serialize cleanly. Dates are sent as epoch millis (UTC).
    static func serializeMessage(_ message: InAppMessageDetails) -> [String: Any?] {
        var media: [String: Any?]?
        if let m = message.media {
            media = [
                "url": m.url,
                "altText": m.altText,
                "aspectRatio": m.aspectRatio,
            ]
        }
        let buttons: [[String: Any?]] = (message.buttons ?? []).map { button in
            [
                "id": button.id,
                "index": button.index,
                "text": button.text,
                "action": button.action,
                "backgroundColor": button.backgroundColor,
            ]
        }
        return [
            "id": message.id,
            "type": SfmcIamPlugin.serializeType(message.type),
            "title": message.title?.text,
            "body": message.body?.text,
            "media": media,
            "backgroundColor": message.backgroundColor,
            "windowColor": message.windowColor,
            "startDateUtc": message.startDateUtc.map { Int($0.timeIntervalSince1970 * 1000) },
            "endDateUtc": message.endDateUtc.map { Int($0.timeIntervalSince1970 * 1000) },
            "buttons": buttons,
        ]
    }
}

class IamEventStreamHandler: NSObject, FlutterStreamHandler {
    // All access to `sink` is confined to the main thread, which is what
    // serializes it — there is no separate lock. Flutter invokes onListen and
    // onCancel on the platform (main) thread on iOS, and send() only reads the
    // field inside a DispatchQueue.main.async block. Reading the sink on the
    // main thread means a concurrent onCancel can never null it out mid-read,
    // so the FlutterEventSink is never invoked after it has been invalidated.
    // Do not read or mutate `sink` off the main thread.
    private var sink: FlutterEventSink?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }

    func send(type: String, message: InAppMessageDetails) {
        let payload = SfmcIamPlugin.serializeMessage(message)
        // Serialize off the main thread if needed, but read `sink` and deliver
        // the event on the main thread so the read is serialized with
        // onListen/onCancel.
        DispatchQueue.main.async { [weak self] in
            self?.sink?(["type": type, "message": payload])
        }
    }
}
