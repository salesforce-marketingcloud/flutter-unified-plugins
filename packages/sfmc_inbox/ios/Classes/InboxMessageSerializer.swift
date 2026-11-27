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

import Foundation
import SFMCSDK
import InboxFeatureSDK

/**
 * Serializes InboxMessage models from the native SDK into Flutter-compatible dictionaries.
 *
 * Field mapping rules:
 * - Required fields (`id`, `read`, `deleted`) are always written.
 * - Optional fields are written only when the native value is non-null.
 * - InboxText is flattened to its `text` property.
 * - Dates are UTC strings in `"yyyy-MM-dd HH:mm:ss"` format.
 * - `messageType` is written as the Int raw value (legacy = 0, advanced = 1, pcti = 2),
 *   matching Android `InboxMessageType.index`.
 * - `source` is normalized to "MCE", "MAM" or "INBOX".
 */
@objc internal class InboxMessageSerializer: NSObject {

    private static let utcDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        df.timeZone = TimeZone(abbreviation: "UTC")
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    @objc static func formatDate(_ date: Date) -> String {
        return utcDateFormatter.string(from: date)
    }

    /// Converts the SDK's MessageProducer enum to the cross-platform source name ("MCE", "MAM", "INBOX").
    @objc static func sourceNameFromProducer(_ source: MessageProducer) -> String {
        switch source {
        case .engagement:
            return "MCE"
        case .mobileAppMessaging:
            return "MAM"
        case .inboxFeature:
            return "INBOX"
        @unknown default:
            // Pass unknown producers through, matching Android's `source.name` fallback.
            return source.rawValue
        }
    }

    /// Normalizes the iOS module name string to the cross-platform source name exposed to Dart.
    ///
    /// iOS ModuleName (passed as string in msg.source):
    /// - "engagement" → "MCE" (Marketing Cloud Engagement)
    /// - "mobileAppMessaging" → "MAM" (Mobile App Messaging)
    /// - "inboxFeature" → "INBOX" (Inbox Feature)
    private static func sourceNameFromModuleName(_ moduleName: String?) -> String {
        guard let moduleName = moduleName else { return "UNKNOWN" }
        let lowercased = moduleName.lowercased()
        switch lowercased {
        case "engagement":
            return "MCE"
        case "mobileappmessaging":
            return "MAM"
        case "inboxfeature":
            return "INBOX"
        default:
            return moduleName
        }
    }

    /// Normalizes the iOS notificationMessage dictionary to match Android's NotificationMessage structure.
    ///
    /// iOS SDK passes a dictionary with keys: id, requestId, alert, title, subtitle, category, sound,
    /// url, mediaUrl, mediaAltText, custom, keys, _rf
    ///
    /// Android NotificationMessage has: id, alert, title, subtitle, url, custom, customKeys, soundName,
    /// mediaUrl, mediaAltText, requestId, channelId, visibility
    ///
    /// This mapper normalizes keys for platform parity:
    /// - Common keys passed through: id, alert, title, subtitle, url, custom, mediaUrl, mediaAltText, requestId
    /// - "keys" → "customKeys" (Android uses customKeys)
    /// - "sound" → "soundName" (Android uses soundName for the sound file name)
    /// - "_rf" → "richFeatures" (Android uses richFeatures)
    /// - iOS-specific: category (no Android equivalent)
    private static func notificationMessageToDict(_ notificationMessage: Any?) -> [String: Any]? {
        guard let payload = notificationMessage as? [String: Any] else { return nil }

        var result: [String: Any] = [:]

        // Common keys (both platforms) - pass through unchanged
        if let id = payload["id"], !(id is NSNull) { result["id"] = id }
        if let alert = payload["alert"], !(alert is NSNull) { result["alert"] = alert }
        if let title = payload["title"], !(title is NSNull) { result["title"] = title }
        if let subtitle = payload["subtitle"], !(subtitle is NSNull) { result["subtitle"] = subtitle }
        if let url = payload["url"], !(url is NSNull) { result["url"] = url }
        if let custom = payload["custom"], !(custom is NSNull) { result["custom"] = custom }
        if let mediaUrl = payload["mediaUrl"], !(mediaUrl is NSNull) { result["mediaUrl"] = mediaUrl }
        if let mediaAltText = payload["mediaAltText"], !(mediaAltText is NSNull) { result["mediaAltText"] = mediaAltText }
        if let requestId = payload["requestId"], !(requestId is NSNull) { result["requestId"] = requestId }

        // Renamed keys for Android parity
        if let keys = payload["keys"], !(keys is NSNull) { result["customKeys"] = keys }
        if let sound = payload["sound"], !(sound is NSNull) { result["soundName"] = sound }
        if let rf = payload["_rf"], !(rf is NSNull) { result["richFeatures"] = rf }

        // iOS-specific keys (no Android equivalent)
        if let category = payload["category"], !(category is NSNull) { result["category"] = category }

        return result.isEmpty ? nil : result
    }

    /// Process an array of InboxMessage protocol objects into Flutter-compatible dictionaries.
    static func processInboxMessages(_ messages: [any InboxMessage]) -> [[String: Any?]] {
        return messages.map { msg -> [String: Any?] in
            messageToMap(msg)
        }
    }

    static func messageToMap(_ msg: any InboxMessage) -> [String: Any?] {
        var item: [String: Any?] = [:]

        // Core message fields from InboxMessage protocol
        item["id"] = msg.messageId
        item["subject"] = msg.subject?.text
        item["subtitle"] = msg.subtitle?.text
        item["message"] = msg.message?.text
        item["sound"] = msg.sound
        item["read"] = msg.read
        item["deleted"] = msg.deleted
        item["messageType"] = msg.messageType.rawValue
        item["source"] = sourceNameFromModuleName(msg.source)
        item["audienceType"] = msg.audienceType
        item["countInBadge"] = msg.countInBadge

        // Date fields - formatted string for Dart String type
        if let date = msg.sendDate {
            item["sendDateUtc"] = InboxMessageSerializer.formatDate(date)
        }
        if let date = msg.startDate {
            item["startDateUtc"] = InboxMessageSerializer.formatDate(date)
        }
        if let date = msg.endDate {
            item["endDateUtc"] = InboxMessageSerializer.formatDate(date)
        }

        // Custom data
        if let custom = msg.custom {
            item["custom"] = custom
        }

        // Custom keys
        if let keys = msg.customKeys, !keys.isEmpty {
            item["customKeys"] = keys
        }

        // Action
        item["action"] = actionToMap(msg.action)

        // Media
        if let media = msg.media {
            item["media"] = mediaToMap(media)
        }

        // Buttons
        if let buttons = msg.buttons, !buttons.isEmpty {
            item["buttons"] = buttons.map { btn -> [String: Any?] in
                var btnDict: [String: Any?] = [
                    "id": btn.id,
                    "index": btn.index,
                    "text": btn.text
                ]
                btnDict["action"] = actionToMap(btn.action)
                return btnDict
            }
        }

        // Notification message (normalized for platform parity)
        if let normalized = notificationMessageToDict(msg.notificationMessage) {
            item["notificationMessage"] = normalized
        }

        return item
    }

    private static func actionToMap(_ action: any InboxAction) -> [String: Any?] {
        var actionDict: [String: Any?] = ["type": action.type]
        if let value = action.value { actionDict["value"] = value }
        return actionDict
    }

    private static func mediaToMap(_ media: any InboxMedia) -> [String: Any?] {
        var mediaDict: [String: Any?] = ["url": media.url]
        if let alt = media.altText { mediaDict["altText"] = alt }
        if let type = media.type { mediaDict["mediaType"] = type }
        if let mimeType = media.mimeType { mediaDict["mimeType"] = mimeType }
        return mediaDict
    }
}
