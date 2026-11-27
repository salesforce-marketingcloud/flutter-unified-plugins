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

import Flutter
import UIKit
// clang-format off
// SFMCSDK must be imported first — InboxFeatureSDK-Swift.h references SFMCModule from it
import SFMCSDK
import InboxFeatureSDK
// clang-format on

/// Flutter plugin exposing the Inbox feature SDK to Dart.
///
/// Mirrors the React Native `SFMCInboxModule`:
/// - Every call goes through `InboxFeature.requestSdk`, so calls made while the feature is
///   still initializing wait for it. A nil feature fails with `E_INBOX_INIT_FAILED`
///   (`requestInboxSdk`) or `E_INBOX_UNAVAILABLE` (everything else).
/// - `requestSdk` queues callbacks until the module is operational. If the Inbox feature is
///   not configured, or its initialization fails, the callback is never delivered and the
///   Dart Future does not complete. The SDK exposes no public status to detect this.
/// - SDK reads run on `workQueue` because the counts and message lists read CoreData
///   synchronously. Every `FlutterResult` and event-sink call runs on the main thread.
/// - Every refresh outcome, one per operational producer or a single `(false, INBOX)` on
///   refusal, is emitted on `sfmc/inbox_refresh_events`, matching Android.
public class SfmcInboxPlugin: NSObject, FlutterPlugin, FlutterStreamHandler, InboxResponseDelegate {
    private static let errorInitFailed = "E_INBOX_INIT_FAILED"
    private static let errorUnavailable = "E_INBOX_UNAVAILABLE"
    private static let errorInvalidArgs = "INVALID_ARGS"

    private var eventSink: FlutterEventSink?
    private let refreshStreamHandler = RefreshStreamHandler()
    private var channel: FlutterMethodChannel?
    private var eventChannel: FlutterEventChannel?
    private var refreshEventChannel: FlutterEventChannel?
    private let workQueue = DispatchQueue(label: "com.salesforce.mc.inbox.flutter.work")

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = SfmcInboxPlugin()
        let channel = FlutterMethodChannel(
            name: "sfmc/inbox",
            binaryMessenger: registrar.messenger()
        )
        let eventChannel = FlutterEventChannel(
            name: "sfmc/inbox_events",
            binaryMessenger: registrar.messenger()
        )
        let refreshEventChannel = FlutterEventChannel(
            name: "sfmc/inbox_refresh_events",
            binaryMessenger: registrar.messenger()
        )
        instance.channel = channel
        instance.eventChannel = eventChannel
        instance.refreshEventChannel = refreshEventChannel
        registrar.addMethodCallDelegate(instance, channel: channel)
        eventChannel.setStreamHandler(instance)
        refreshEventChannel.setStreamHandler(instance.refreshStreamHandler)
        registrar.publish(instance)
    }

    /// Best-effort cleanup if Dart never called unregisterInboxResponseListener before
    /// the engine was destroyed. The SDK holds delegates strongly, so without this the
    /// plugin (and a stale event sink) would outlive the engine.
    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        channel?.setMethodCallHandler(nil)
        eventChannel?.setStreamHandler(nil)
        refreshEventChannel?.setStreamHandler(nil)
        eventSink = nil
        refreshStreamHandler.sink = nil
        InboxFeature.requestSdk { [self] inbox in
            inbox?.unregisterInboxResponseDelegate(self)
        }
    }

    // MARK: - FlutterStreamHandler

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }

    // MARK: - InboxResponseDelegate

    public func inboxMessagesDidChange(_ messages: [any InboxMessage], source: MessageProducer) {
        let processed = InboxMessageSerializer.processInboxMessages(messages)
        let sourceName = InboxMessageSerializer.sourceNameFromProducer(source)
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(["messages": processed, "source": sourceName])
        }
    }

    // MARK: - FlutterPlugin

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestInboxSdk":
            handleRequestSdk(result)
        case "refreshInbox":
            handleRefreshInbox(result)
        case "getAllMessages":
            resolveFromWork(result) { InboxMessageSerializer.processInboxMessages($0.getAllMessages()) }
        case "getUnreadMessages":
            resolveFromWork(result) { InboxMessageSerializer.processInboxMessages($0.getUnreadMessages()) }
        case "getReadMessages":
            resolveFromWork(result) { InboxMessageSerializer.processInboxMessages($0.getReadMessages()) }
        case "getDeletedMessages":
            resolveFromWork(result) { InboxMessageSerializer.processInboxMessages($0.getDeletedMessages()) }
        case "getMessageCount":
            resolveFromWork(result) { $0.getAllMessagesCount() }
        case "getUnreadMessageCount":
            resolveFromWork(result) { $0.getUnreadMessagesCount() }
        case "getReadMessageCount":
            resolveFromWork(result) { $0.getReadMessagesCount() }
        case "getDeletedMessageCount":
            resolveFromWork(result) { $0.getDeletedMessagesCount() }
        case "markMessageRead":
            guard let messageId = stringArg(call, "id", result) else { return }
            resolveFromWork(result) { _ = $0.markMessageRead(id: messageId); return nil }
        case "markMessageDeleted":
            guard let messageId = stringArg(call, "id", result) else { return }
            resolveFromWork(result) { _ = $0.markMessageDeleted(id: messageId); return nil }
        case "markAllMessagesRead":
            resolveFromWork(result) { _ = $0.markAllMessagesRead(); return nil }
        case "markAllMessagesDeleted":
            resolveFromWork(result) { _ = $0.markAllMessagesDeleted(); return nil }
        case "trackInboxMessageOpened":
            handleTrackMessageOpened(call, result)
        case "trackMessageInteraction":
            handleTrackMessageInteraction(call, result)
        case "registerInboxResponseListener":
            withInbox(result) { [self] inbox in
                inbox.registerInboxResponseDelegate(self)
                DispatchQueue.main.async { result(nil) }
            }
        case "unregisterInboxResponseListener":
            withInbox(result) { [self] inbox in
                inbox.unregisterInboxResponseDelegate(self)
                DispatchQueue.main.async { result(nil) }
            }
        case "setInboxEnabled":
            guard let args = call.arguments as? [String: Any],
                  let enabled = args["enabled"] as? Bool else {
                result(FlutterError(code: Self.errorInvalidArgs, message: "enabled is required", details: nil))
                return
            }
            resolveFromWork(result) { $0.setInboxEnabled(enabled); return nil }
        case "isInboxEnabled":
            resolveFromWork(result) { $0.isInboxEnabled() }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - SDK Init

    private func handleRequestSdk(_ result: @escaping FlutterResult) {
        InboxFeature.requestSdk { inbox in
            DispatchQueue.main.async {
                if inbox != nil {
                    result(nil)
                } else {
                    result(FlutterError(code: Self.errorInitFailed,
                                        message: "Inbox feature is not available", details: nil))
                }
            }
        }
    }

    // MARK: - Refresh

    /// Completes with the FIRST refresh outcome and emits every outcome on
    /// `sfmc/inbox_refresh_events`. The SDK rejects a refresh started while another is in
    /// flight with `(false, .inboxFeature)`, so that caller gets `false`.
    private func handleRefreshInbox(_ result: @escaping FlutterResult) {
        withInbox(result) { [refreshStreamHandler] inbox in
            var resolved = false
            inbox.refreshMessages { success, source in
                let sourceName = InboxMessageSerializer.sourceNameFromProducer(source)
                DispatchQueue.main.async {
                    refreshStreamHandler.sink?(["success": success, "source": sourceName])
                    guard !resolved else { return }
                    resolved = true
                    result(success)
                }
            }
        }
    }

    // MARK: - Tracking

    /// Records an open analytic. This does NOT mark the message read.
    private func handleTrackMessageOpened(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        guard let messageId = stringArg(call, "id", result) else { return }
        resolveFromWork(result) { inbox in
            if let msg = inbox.getAllMessages().first(where: { $0.messageId == messageId }) {
                inbox.trackMessageOpenEvent(msg)
            } else {
                NSLog("SfmcInboxPlugin: trackInboxMessageOpened: no inbox message with id '\(messageId)'; skipping")
            }
            return nil
        }
    }

    private func handleTrackMessageInteraction(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let messageId = args["id"] as? String,
              let interaction = args["interaction"] as? [String: Any] else {
            result(FlutterError(code: Self.errorInvalidArgs, message: "id and interaction required", details: nil))
            return
        }
        let buttonId = interaction["buttonId"] as? String
        let interactionType: InboxInteractionType
        switch interaction["type"] as? String {
        case "cta":
            interactionType = .cta
        case "button":
            guard let buttonId = buttonId, !buttonId.isEmpty else {
                result(FlutterError(code: Self.errorInvalidArgs,
                                    message: "buttonId is required for button interaction", details: nil))
                return
            }
            interactionType = .button
        default:
            result(FlutterError(code: Self.errorInvalidArgs,
                                message: "interaction type must be 'cta' or 'button'", details: nil))
            return
        }

        resolveFromWork(result) { inbox in
            if let msg = inbox.getAllMessages().first(where: { $0.messageId == messageId }) {
                let inboxInteraction = InboxMessageInteraction(type: interactionType, id: buttonId)
                inbox.trackMessageInteractionEvent(msg, interaction: inboxInteraction)
            } else {
                NSLog("SfmcInboxPlugin: trackMessageInteraction: no inbox message with id '\(messageId)'; skipping")
            }
            return nil
        }
    }

    // MARK: - Helpers

    /// Runs [action] once the feature is ready. A nil feature fails with `E_INBOX_UNAVAILABLE`.
    private func withInbox(_ result: @escaping FlutterResult, _ action: @escaping (any InboxFeatureApi) -> Void) {
        InboxFeature.requestSdk { inbox in
            guard let inbox = inbox else {
                DispatchQueue.main.async {
                    result(FlutterError(code: Self.errorUnavailable,
                                        message: "Inbox feature is not available", details: nil))
                }
                return
            }
            action(inbox)
        }
    }

    /// Runs [work] on `workQueue` (off the platform thread) and completes [result] on main.
    private func resolveFromWork(_ result: @escaping FlutterResult, _ work: @escaping (any InboxFeatureApi) -> Any?) {
        withInbox(result) { [workQueue] inbox in
            workQueue.async {
                let value = work(inbox)
                DispatchQueue.main.async { result(value) }
            }
        }
    }

    private func stringArg(_ call: FlutterMethodCall, _ key: String, _ result: FlutterResult) -> String? {
        guard let args = call.arguments as? [String: Any], let value = args[key] as? String else {
            result(FlutterError(code: Self.errorInvalidArgs, message: "\(key) is required", details: nil))
            return nil
        }
        return value
    }
}

/// Stream handler for `sfmc/inbox_refresh_events`. `sink` is only touched on main.
private final class RefreshStreamHandler: NSObject, FlutterStreamHandler {
    var sink: FlutterEventSink?

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        return nil
    }
}
