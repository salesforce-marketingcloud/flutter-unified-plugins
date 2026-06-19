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

public class SfmcCorePlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "sfmc/sfmc_core",
            binaryMessenger: registrar.messenger()
        )
        let instance = SfmcCorePlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "requestSfmcSdk":
            result(nil)

        // Identity
        case "setProfileId":
            handleSetProfileId(call, result: result)
        case "getProfileId":
            handleGetProfileId(result)
        case "setAttribute":
            handleSetAttribute(call, result: result)
        case "clearAttribute":
            handleClearAttribute(call, result: result)
        case "setAttributes":
            handleSetAttributes(call, result: result)
        case "getAttributes":
            handleGetAttributes(result)
        case "clearAllAttributes":
            handleClearAllAttributes(result)
        case "getPartyIdentificationName":
            handleGetPartyIdentificationName(result)
        case "setPartyIdentificationName":
            handleSetPartyIdentificationName(call, result: result)
        case "getPartyIdentificationNumber":
            handleGetPartyIdentificationNumber(result)
        case "setPartyIdentificationNumber":
            handleSetPartyIdentificationNumber(call, result: result)
        case "getPartyIdentificationType":
            handleGetPartyIdentificationType(result)
        case "setPartyIdentificationType":
            handleSetPartyIdentificationType(call, result: result)

        // Events
        case "track":
            handleTrack(call, result: result)
        case "sendImmediate":
            handleSendImmediate(call, result: result)
        case "flush":
            handleFlush(result)

        // Logging
        case "setLogging":
            handleSetLogging(call, result: result)
        case "getSdkState":
            handleGetSdkState(result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Identity

    private func handleGetProfileId(_ result: @escaping FlutterResult) {
        result(SFMCSdk.identity.get()?.profileId)
    }

    private func handleGetAttributes(_ result: @escaping FlutterResult) {
        // Return nil (→ Dart null) when identity is unavailable, matching the other
        // getters and the nullable Dart contract (Future<Map<String, String>?>). Coalescing
        // to [:] would mask an SDK-not-initialized state as "no attributes."
        result(SFMCSdk.identity.get()?.attributes)
    }

    private func handleClearAllAttributes(_ result: @escaping FlutterResult) {
        SFMCSdk.identity.edit(identity: { $0.clearAllAttributes(); return $0 })
        result(nil)
    }

    private func handleGetPartyIdentificationName(_ result: @escaping FlutterResult) {
        result(SFMCSdk.identity.get()?.partyIdentificationName)
    }

    private func handleGetPartyIdentificationNumber(_ result: @escaping FlutterResult) {
        result(SFMCSdk.identity.get()?.partyIdentificationNumber)
    }

    private func handleGetPartyIdentificationType(_ result: @escaping FlutterResult) {
        result(SFMCSdk.identity.get()?.partyIdentificationType)
    }

    private func handleFlush(_ result: @escaping FlutterResult) {
        SFMCSdk.flush()
        result(nil)
    }

    private func handleGetSdkState(_ result: @escaping FlutterResult) {
        // SFMCSdk.state() returns an NSString of JSON. Parse it into a dictionary so the
        // result matches Android (which returns its JSONObject as a Map). The native SDK
        // can emit non-strict JSON (e.g. nested diagnostic blobs with unescaped control
        // characters/quotes in the "details" value) that Foundation's parser rejects; in
        // that case fall back to the raw string rather than returning nothing, mirroring
        // the React Native unified plugin's `resolve(parsed ?: stateJson)` behavior.
        let json = SFMCSdk.state()
        let data = json.data(using: .utf8)
        let parsed = data.flatMap { try? JSONSerialization.jsonObject(with: $0) }
        result(parsed ?? json)
    }

    private func handleSetProfileId(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let profileId = args["profileId"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "profileId required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.profileId = profileId; return $0 })
        result(nil)
    }

    private func handleSetAttribute(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let key = args["key"] as? String,
              let value = args["value"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "key and value required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.addAttribute(key: key, value: value); return $0 })
        result(nil)
    }

    private func handleClearAttribute(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let key = args["key"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "key required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.clearAttribute(key: key); return $0 })
        result(nil)
    }

    private func handleSetAttributes(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let attributes = args["attributes"] as? [String: String] else {
            result(FlutterError(code: "INVALID_ARGS", message: "attributes required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { editor in
            editor.addAttributes(attributes: attributes)
            return editor
        })
        result(nil)
    }

    private func handleSetPartyIdentificationName(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let name = args["name"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "name required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.partyIdentificationName = name; return $0 })
        result(nil)
    }

    private func handleSetPartyIdentificationNumber(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let number = args["number"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "number required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.partyIdentificationNumber = number; return $0 })
        result(nil)
    }

    private func handleSetPartyIdentificationType(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let type = args["type"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "type required", details: nil))
            return
        }
        SFMCSdk.identity.edit(identity: { $0.partyIdentificationType = type; return $0 })
        result(nil)
    }

    // MARK: - Events

    private func handleTrack(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let event = args["event"] as? [String: Any] else {
            result(FlutterError(code: "INVALID_ARGS", message: "event required", details: nil))
            return
        }
        guard let sdkEvent = EventUtility.eventFromDictionary(event) as? Event else {
            // Don't silently drop a malformed event behind result(nil) — the Dart caller
            // would never learn the track was a no-op. Surface it as an error instead.
            result(FlutterError(code: "INVALID_EVENT", message: "Could not parse event payload into a tracked Event", details: nil))
            return
        }
        SFMCSdk.track(event: sdkEvent)
        result(nil)
    }

    private func handleSendImmediate(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let event = args["event"] as? [String: Any] else {
            result(FlutterError(code: "INVALID_ARGS", message: "event required", details: nil))
            return
        }
        guard let sdkEvent = EventUtility.eventFromDictionary(event) as? Event else {
            result(FlutterError(code: "INVALID_EVENT", message: "Could not parse event payload into a tracked Event", details: nil))
            return
        }
        SFMCSdk.sendImmediate(event: sdkEvent)
        result(nil)
    }

    // MARK: - Logging

    private func handleSetLogging(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let level = args["level"] as? String else {
            result(FlutterError(code: "INVALID_ARGS", message: "level required", details: nil))
            return
        }
        let requested: LogLevel
        switch level.uppercased() {
        case "DEBUG": requested = .debug
        case "WARN": requested = .warn
        case "ERROR": requested = .error
        case "NONE": requested = .none
        default: requested = .warn
        }
        // DEBUG-level SDK logging can emit access tokens, device identifiers, and
        // request/response bodies to the device console, which is readable via Xcode or
        // Console.app. Only honor DEBUG in non-release (DEBUG) builds; in release cap it to
        // WARN so production apps can't be coerced into leaking secrets. This mirrors the
        // Android guardrail, which downgrades DEBUG to WARN on non-debuggable host builds.
        let logLevel: LogLevel
        #if DEBUG
        logLevel = requested
        #else
        logLevel = requested == .debug ? .warn : requested
        #endif
        SFMCSdk.setLogger(logLevel: logLevel)
        result(nil)
    }

}
