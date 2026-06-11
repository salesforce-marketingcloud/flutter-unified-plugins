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

import Foundation

internal class InboxUtility {

    private static let utcDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        df.timeZone = TimeZone(abbreviation: "UTC")
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    static func processNotificationMessage(_ nm: [AnyHashable: Any]) -> [String: Any?] {
        var result: [String: Any?] = [:]
        result["id"] = nm["id"] as? String ?? ""
        result["alert"] = nm["alert"] as? String ?? ""
        result["sound"] = nm["sound"] as? String
        result["soundName"] = nm["soundName"] as? String
        result["title"] = nm["title"] as? String
        result["subtitle"] = nm["subtitle"] as? String
        result["type"] = nm["type"] as? String ?? ""
        result["trigger"] = nm["trigger"] as? String ?? ""
        result["url"] = nm["url"] as? String
        result["mediaUrl"] = nm["mediaUrl"] as? String
        result["mediaAltText"] = nm["mediaAltText"] as? String
        result["custom"] = nm["custom"] as? String
        if let customKeys = nm["customKeys"] as? [String: String] {
            result["customKeys"] = customKeys
        }
        if let payload = nm["payload"] as? [String: String] {
            result["payload"] = payload
        }
        return result
    }

    static func processInboxMessages(_ messages: [Any]) -> [[String: Any?]] {
        return messages.compactMap { msg -> [String: Any?]? in
            guard let m = msg as? [AnyHashable: Any] else { return nil }
            var item: [String: Any?] = [:]

            for (key, value) in m {
                guard let k = key as? String else { continue }
                item[k] = value
            }

            for dateKey in ["startDateUtc", "endDateUtc", "sendDateUtc",
                           "lastShownDateUtc", "nextAllowedShowDateUtc"] {
                if let date = m[dateKey] as? Date {
                    item[dateKey] = utcDateFormatter.string(from: date)
                }
            }

            item["read"] = (m["read"] as? Bool) ?? false
            item["deleted"] = ((m["messageDeleted"] as? Bool) ?? false) || ((m["deleted"] as? Bool) ?? false)
            item.removeValue(forKey: "messageDeleted")

            if let keys = m["keys"] as? [[String: Any]], !keys.isEmpty {
                var customKeys: [String: Any] = [:]
                for kv in keys {
                    if let k = kv["key"] as? String, let v = kv["value"] {
                        customKeys[k] = v
                    }
                }
                if !customKeys.isEmpty {
                    item["customKeys"] = customKeys
                }
            }
            item.removeValue(forKey: "keys")

            let mediaUrl = m["media.url"] as? String
            let mediaAlt = m["media.altText"] as? String
            if mediaUrl != nil || mediaAlt != nil {
                var media: [String: Any] = [:]
                if let url = mediaUrl { media["url"] = url }
                if let alt = mediaAlt { media["altText"] = alt }
                item["media"] = media
            }
            item.removeValue(forKey: "media.url")
            item.removeValue(forKey: "media.altText")

            if let customDict = m["custom"] as? [AnyHashable: Any] {
                if let jsonData = try? JSONSerialization.data(withJSONObject: customDict),
                   let jsonString = String(data: jsonData, encoding: .utf8) {
                    item["custom"] = jsonString
                } else {
                    item["custom"] = nil
                }
            } else if let customStr = m["custom"] as? String {
                item["custom"] = customStr
            } else {
                item["custom"] = nil
            }

            if let nm = m["notificationMessage"] as? [AnyHashable: Any] {
                item["notificationMessage"] = processNotificationMessage(nm)
            }

            return item
        }
    }
}
