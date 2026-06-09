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
            MarketingCloudSdk.requestSdk { sdk in
                sdk?.addTag("Flutter")
                result(nil)
            }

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
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.getAllMessagesCount() ?? 0) }
        case "getUnreadMessageCount":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.getUnreadMessagesCount() ?? 0) }
        case "getReadMessageCount":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.getReadMessagesCount() ?? 0) }
        case "getDeletedMessageCount":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.getDeletedMessagesCount() ?? 0) }
        case "markMessageRead":
            handleMarkMessageRead(call, result: result)
        case "markMessageDeleted", "deleteMessage":
            handleMarkMessageDeleted(call, result: result)
        case "markAllMessagesRead":
            MarketingCloudSdk.requestSdk { sdk in sdk?.markAllMessagesRead(); result(nil) }
        case "markAllMessagesDeleted", "deleteAllMessages":
            MarketingCloudSdk.requestSdk { sdk in sdk?.markAllMessagesDeleted(); result(nil) }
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
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.attributes() ?? [:]) }
        case "getDeviceId":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.deviceIdentifier()) }
        case "getContactKey":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.contactKey()) }

        // PI Analytics
        case "enablePiAnalytics":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setPiAnalyticsEnabled(true); result(nil) }
        case "disablePiAnalytics":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setPiAnalyticsEnabled(false); result(nil) }
        case "isPiAnalyticsEnabled":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.isPiAnalyticsEnabled() ?? false) }

        // Analytics
        case "enableAnalytics":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setAnalyticsEnabled(true); result(nil) }
        case "disableAnalytics":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setAnalyticsEnabled(false); result(nil) }
        case "isAnalyticsEnabled":
            MarketingCloudSdk.requestSdk { sdk in result(sdk?.isAnalyticsEnabled() ?? false) }

        // Logging
        case "enableLogging":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setDebugLoggingEnabled(true); result(nil) }
        case "disableLogging":
            MarketingCloudSdk.requestSdk { sdk in sdk?.setDebugLoggingEnabled(false); result(nil) }

        // Registration
        case "setRegistrationCallback":
            handleSetRegistrationCallback(result)
        case "unsetRegistrationCallback":
            MarketingCloudSdk.requestSdk { sdk in sdk?.unsetRegistrationCallback(); result(nil) }

        // Inbox Response Listener
        case "registerInboxResponseListener":
            handleRegisterInboxResponseListener(result)
        case "unregisterInboxResponseListener":
            handleUnregisterInboxResponseListener(result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Inbox

    private func handleRefreshInbox(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { [weak self] sdk in
            let success = sdk?.refreshMessages() ?? false
            if success {
                self?.refreshResult = result
                NotificationCenter.default.addObserver(
                    self as Any,
                    selector: #selector(self?.onInboxRefresh(_:)),
                    name: NSNotification.Name("SFMCInboxMessagesRefreshCompleteNotification"),
                    object: nil
                )
            } else {
                result(false)
            }
        }
    }

    private func handleGetAllMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getAllMessages() as? [Any] ?? []
            result(InboxUtility.processInboxMessages(messages))
        }
    }

    private func handleGetUnreadMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getUnreadMessages() as? [Any] ?? []
            result(InboxUtility.processInboxMessages(messages))
        }
    }

    private func handleGetReadMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getReadMessages() as? [Any] ?? []
            result(InboxUtility.processInboxMessages(messages))
        }
    }

    private func handleGetDeletedMessages(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            let messages = sdk?.getDeletedMessages() as? [Any] ?? []
            result(InboxUtility.processInboxMessages(messages))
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
            result(nil)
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
            result(nil)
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
            result(nil)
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
            result(nil)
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
            result(nil)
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
            result(nil)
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
            result(nil)
        }
    }

    private func handleGetTags(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { sdk in
            if let tags = sdk?.tags() {
                result(Array(tags).compactMap { $0 as? String })
            } else {
                result([String]())
            }
        }
    }

    // MARK: - Registration

    private func handleSetRegistrationCallback(_ result: @escaping FlutterResult) {
        MarketingCloudSdk.requestSdk { [weak self] sdk in
            sdk?.setRegistrationCallback { registration in
                self?.eventSink?(registration)
            }
            result(nil)
        }
    }

    // MARK: - Inbox Response Listener

    private func handleRegisterInboxResponseListener(_ result: @escaping FlutterResult) {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onInboxResponse(_:)),
            name: NSNotification.Name("SFMCInboxMessagesMessageResponseSucceededNotification"),
            object: nil
        )
        result(nil)
    }

    private func handleUnregisterInboxResponseListener(_ result: @escaping FlutterResult) {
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
            channel?.invokeMethod("onInboxMessagesChanged", arguments: [Any]())
            return
        }
        let messages = InboxUtility.processInboxMessages([payload])
        channel?.invokeMethod("onInboxMessagesChanged", arguments: messages)
    }
}
