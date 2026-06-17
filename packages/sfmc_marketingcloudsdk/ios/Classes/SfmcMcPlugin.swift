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
    private var refreshResult: FlutterResult?
    private var inboxResponseListenerRegistered = false

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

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

        // Inbox
        case "refreshInbox":
            handleRefreshInbox(result)
        case "getAllMessages":
            handleGetAllMessages(result)
        case "getUnreadMessages":
            handleGetUnreadMessages(result)
        case "getReadMessages":
            handleGetReadMessages(result)
        case "getDeletedMessages":
            handleGetDeletedMessages(result)
        case "getMessageCount":
            handleGetMessageCount(result)
        case "getUnreadMessageCount":
            handleGetUnreadMessageCount(result)
        case "getReadMessageCount":
            handleGetReadMessageCount(result)
        case "getDeletedMessageCount":
            handleGetDeletedMessageCount(result)
        case "markMessageRead":
            handleMarkMessageRead(call, result: result)
        case "markMessageDeleted", "deleteMessage":
            handleMarkMessageDeleted(call, result: result)
        case "markAllMessagesRead":
            handleMarkAllMessagesRead(result)
        case "markAllMessagesDeleted", "deleteAllMessages":
            handleMarkAllMessagesDeleted(result)
        case "trackInboxMessageOpened":
            handleTrackInboxMessageOpened(call, result: result)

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
        case "getAttributes":
            handleGetAttributes(result)
        case "getDeviceId":
            handleGetDeviceId(result)
        case "getContactKey":
            handleGetContactKey(result)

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

        // Inbox Response Listener
        case "registerInboxResponseListener":
            handleRegisterInboxResponseListener(result)
        case "unregisterInboxResponseListener":
            handleUnregisterInboxResponseListener(result)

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

    // MARK: - Inbox

    private func handleGetMessageCount(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let count = sdk?.getAllMessagesCount() ?? 0
            DispatchQueue.main.async { result(count) }
        }
    }

    private func handleGetUnreadMessageCount(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let count = sdk?.getUnreadMessagesCount() ?? 0
            DispatchQueue.main.async { result(count) }
        }
    }

    private func handleGetReadMessageCount(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let count = sdk?.getReadMessagesCount() ?? 0
            DispatchQueue.main.async { result(count) }
        }
    }

    private func handleGetDeletedMessageCount(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let count = sdk?.getDeletedMessagesCount() ?? 0
            DispatchQueue.main.async { result(count) }
        }
    }

    private func handleMarkAllMessagesRead(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.markAllMessagesRead()
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleMarkAllMessagesDeleted(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.markAllMessagesDeleted()
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleRefreshInbox(_ result: @escaping FlutterResult) {
        guard refreshResult == nil else {
            result(false)
            return
        }
        // Claim the slot synchronously (this handler runs on the main thread, as does the
        // deferred completion below). If we waited to assign refreshResult inside the async
        // requestSdk callback, a second call arriving in the meantime would pass the guard
        // and overwrite this caller's result — orphaning its Future. Reserving it now means
        // the second call is rejected with `false` by the guard above.
        refreshResult = result
        MarketingCloudSdk.requestSdk { [weak self] sdk in
            let success = sdk?.refreshMessages() ?? false
            DispatchQueue.main.async {
                guard let self = self else { return }
                if success {
                    NotificationCenter.default.addObserver(
                        self,
                        selector: #selector(self.onInboxRefresh(_:)),
                        name: NSNotification.Name("SFMCInboxMessagesRefreshCompleteNotification"),
                        object: nil
                    )
                } else {
                    // Native refresh kick-off failed: release the slot and complete this call.
                    self.refreshResult = nil
                    result(false)
                }
            }
        }
    }

    private func handleGetAllMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getAllMessages() as? [Any] ?? []
            let processed = InboxUtility.processInboxMessages(messages)
            DispatchQueue.main.async { result(processed) }
        }
    }

    private func handleGetUnreadMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getUnreadMessages() as? [Any] ?? []
            let processed = InboxUtility.processInboxMessages(messages)
            DispatchQueue.main.async { result(processed) }
        }
    }

    private func handleGetReadMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getReadMessages() as? [Any] ?? []
            let processed = InboxUtility.processInboxMessages(messages)
            DispatchQueue.main.async { result(processed) }
        }
    }

    private func handleGetDeletedMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getDeletedMessages() as? [Any] ?? []
            let processed = InboxUtility.processInboxMessages(messages)
            DispatchQueue.main.async { result(processed) }
        }
    }

    private func handleMarkMessageRead(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let messageId = args["id"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "id required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.markMessageWithIdRead(messageId: messageId)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleMarkMessageDeleted(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let messageId = args["id"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "id required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            sdk?.markMessageWithIdDeleted(messageId: messageId)
            DispatchQueue.main.async { result(nil) }
        }
    }

    private func handleTrackInboxMessageOpened(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let messageId = args["id"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "id required", details: nil))
            return
        }
        MarketingCloudSdk.requestSdk { sdk in
            if let messages = sdk?.getAllMessages() as? [[String: Any]],
               let msg = messages.first(where: { ($0["id"] as? String) == messageId }) {
                sdk?.trackMessageOpened(msg)
            }
            DispatchQueue.main.async { result(nil) }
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

    private func handleGetAttributes(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let attrs = sdk?.attributes() ?? [:]
            DispatchQueue.main.async { result(attrs) }
        }
    }

    private func handleGetDeviceId(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let deviceId = sdk?.deviceIdentifier()
            DispatchQueue.main.async { result(deviceId) }
        }
    }

    private func handleGetContactKey(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let key = sdk?.contactKey()
            DispatchQueue.main.async { result(key) }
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
            let enabled = sdk?.isPiAnalyticsEnabled() ?? false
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
            let enabled = sdk?.isAnalyticsEnabled() ?? false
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
                let payload = self?.normalizeRegistration(registration) ?? [:]
                DispatchQueue.main.async { self?.eventSink?(payload) }
            }
            DispatchQueue.main.async { result(nil) }
        }
    }

    /// Maps the iOS SDK's registration dictionary onto the exact shape Android emits
    /// (`deviceId`, `systemToken`, `contactKey`, `pushEnabled`, `tags`, `attributes`) so
    /// Dart listeners on `registrationEvents` receive an identical map on both platforms.
    /// The native dictionary's keys are not public API and have varied in case/spelling
    /// across SDK versions, so we match them case-insensitively and normalize value types.
    /// All six keys are always present (NSNull when the SDK provides no value), mirroring
    /// Android's explicit `mapOf`.
    private func normalizeRegistration(_ obj: Any?) -> [String: Any] {
        let raw = (obj as? [AnyHashable: Any]) ?? [:]

        func rawValue(_ candidates: [String]) -> Any? {
            for (key, value) in raw {
                guard let k = key as? String else { continue }
                if candidates.contains(where: { $0.caseInsensitiveCompare(k) == .orderedSame }) {
                    return value is NSNull ? nil : value
                }
            }
            return nil
        }

        func string(_ candidates: [String]) -> Any {
            return (rawValue(candidates) as? String) ?? NSNull()
        }

        // Tags may arrive as an NSSet or NSArray depending on SDK version.
        let tags: [String]
        let rawTags = rawValue(["tags"])
        if let set = rawTags as? Set<AnyHashable> {
            tags = set.compactMap { $0 as? String }
        } else if let array = rawTags as? [Any] {
            tags = array.compactMap { $0 as? String }
        } else {
            tags = []
        }

        var attributes: [String: Any] = [:]
        if let attrs = rawValue(["attributes"]) as? [AnyHashable: Any] {
            for (k, v) in attrs where !(v is NSNull) {
                if let ks = k as? String { attributes[ks] = v }
            }
        }

        let pushEnabled = (rawValue(["push_Enabled"]) as? NSNumber)?.boolValue ?? false

        return [
            "deviceId": string(["deviceId", "deviceID"]),
            "systemToken": string(["systemToken", "device_Token"]),
            "contactKey": string(["contactKey", "subscriberKey"]),
            "pushEnabled": pushEnabled,
            "tags": tags,
            "attributes": attributes,
        ]
    }

    // MARK: - Inbox Response Listener

    private func handleRegisterInboxResponseListener(_ result: @escaping FlutterResult) {
        guard !inboxResponseListenerRegistered else {
            result(nil)
            return
        }
        inboxResponseListenerRegistered = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onInboxResponse(_:)),
            name: NSNotification.Name("SFMCInboxMessagesMessageResponseSucceededNotification"),
            object: nil
        )
        result(nil)
    }

    private func handleUnregisterInboxResponseListener(_ result: @escaping FlutterResult) {
        guard inboxResponseListenerRegistered else {
            result(nil)
            return
        }
        inboxResponseListenerRegistered = false
        NotificationCenter.default.removeObserver(
            self,
            name: NSNotification.Name("SFMCInboxMessagesMessageResponseSucceededNotification"),
            object: nil
        )
        result(nil)
    }

    // MARK: - Notification Handlers

    @objc private func onInboxRefresh(_ notification: Notification) {
        NotificationCenter.default.removeObserver(
            self,
            name: NSNotification.Name("SFMCInboxMessagesRefreshCompleteNotification"),
            object: nil
        )
        refreshResult?(true)
        refreshResult = nil
    }

    @objc private func onInboxResponse(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let payload = userInfo["responsePayload"] as? [String: Any] else {
            DispatchQueue.main.async { [weak self] in
                self?.channel?.invokeMethod("onInboxMessagesChanged", arguments: [Any]())
            }
            return
        }
        let messages = InboxUtility.processInboxMessages([payload])
        DispatchQueue.main.async { [weak self] in
            self?.channel?.invokeMethod("onInboxMessagesChanged", arguments: messages)
        }
    }
}
