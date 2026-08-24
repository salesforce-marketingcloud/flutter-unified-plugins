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

import XCTest
@testable import sfmc_marketingcloudsdk

final class InboxUtilityTests: XCTestCase {

    // MARK: - processNotificationMessage

    func test_processNotificationMessage_flattensCustomKeysArrayIntoMap() {
        let raw: [AnyHashable: Any] = [
            "id": "n1",
            "customKeys": [
                ["key": "foo", "value": "bar"],
                ["key": "count", "value": 3],
            ],
            "messageType": "push",
        ]

        let result = InboxUtility.processNotificationMessage(raw)

        let customKeys = result["customKeys"] as? [String: Any]
        XCTAssertNotNil(customKeys)
        XCTAssertEqual(customKeys?["foo"] as? String, "bar")
        XCTAssertEqual(customKeys?["count"] as? Int, 3)
    }

    func test_processNotificationMessage_flattensKeysArrayWhenCustomKeysAbsent() {
        let raw: [AnyHashable: Any] = [
            "id": "n1",
            "keys": [["key": "foo", "value": "bar"]],
        ]

        let result = InboxUtility.processNotificationMessage(raw)

        let customKeys = result["customKeys"] as? [String: Any]
        XCTAssertEqual(customKeys?["foo"] as? String, "bar")
        XCTAssertFalse(result.keys.contains("keys"),
                       "raw `keys` should be removed after flattening")
    }

    func test_processNotificationMessage_dropsCustomKeysWhenArrayEmpty() {
        let raw: [AnyHashable: Any] = [
            "id": "n1",
            "customKeys": [[String: Any]](),
        ]

        let result = InboxUtility.processNotificationMessage(raw)

        XCTAssertFalse(result.keys.contains("customKeys"),
                       "customKeys should be dropped when the array is empty")
    }

    func test_processNotificationMessage_leavesFlatCustomKeysMapUntouched() {
        let raw: [AnyHashable: Any] = [
            "id": "n1",
            "customKeys": ["foo": "bar"],
        ]

        let result = InboxUtility.processNotificationMessage(raw)

        XCTAssertEqual(result["customKeys"] as? [String: String], ["foo": "bar"])
    }

    func test_processNotificationMessage_renamesMessageTypeToType() {
        let raw: [AnyHashable: Any] = ["messageType": "push"]

        let result = InboxUtility.processNotificationMessage(raw)

        XCTAssertEqual(result["type"] as? String, "push")
        XCTAssertFalse(result.keys.contains("messageType"),
                       "messageType should be renamed away")
    }

    func test_processNotificationMessage_defaultsTypeToEmptyStringWhenAbsent() {
        let raw: [AnyHashable: Any] = ["id": "n1"]

        let result = InboxUtility.processNotificationMessage(raw)

        XCTAssertEqual(result["type"] as? String, "")
    }

    // MARK: - processInboxMessages

    func test_processInboxMessages_flattensOuterKeysArrayIntoCustomKeys() {
        let raw: [Any] = [[
            "id": "m1",
            "keys": [["key": "foo", "value": "bar"]],
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result.count, 1)
        let customKeys = result[0]["customKeys"] as? [String: Any]
        XCTAssertEqual(customKeys?["foo"] as? String, "bar")
        XCTAssertFalse(result[0].keys.contains("keys"))
    }

    func test_processInboxMessages_flattensNestedNotificationCustomKeys() {
        let raw: [Any] = [[
            "id": "m1",
            "notificationMessage": [
                "id": "n1",
                "customKeys": [["key": "foo", "value": "bar"]],
            ] as [AnyHashable: Any],
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        let nested = result[0]["notificationMessage"] as? [String: Any?]
        XCTAssertNotNil(nested)
        let customKeys = nested?["customKeys"] as? [String: Any]
        XCTAssertEqual(customKeys?["foo"] as? String, "bar")
    }

    func test_processInboxMessages_mergesMessageDeletedAndDeletedFlags() {
        let raw: [Any] = [
            ["id": "m1", "messageDeleted": true, "deleted": false] as [AnyHashable: Any],
            ["id": "m2", "messageDeleted": false, "deleted": true] as [AnyHashable: Any],
            ["id": "m3", "messageDeleted": false, "deleted": false] as [AnyHashable: Any],
        ]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result[0]["deleted"] as? Bool, true)
        XCTAssertEqual(result[1]["deleted"] as? Bool, true)
        XCTAssertEqual(result[2]["deleted"] as? Bool, false)
        for item in result {
            XCTAssertFalse(item.keys.contains("messageDeleted"),
                           "messageDeleted should be removed after merge")
        }
    }

    func test_processInboxMessages_defaultsReadToFalseWhenAbsent() {
        let raw: [Any] = [["id": "m1"] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result[0]["read"] as? Bool, false)
    }

    func test_processInboxMessages_formatsUtcDateFieldsAsIsoLikeStrings() {
        let epoch = Date(timeIntervalSince1970: 0)
        let raw: [Any] = [[
            "id": "m1",
            "sendDateUtc": epoch,
            "startDateUtc": epoch,
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result[0]["sendDateUtc"] as? String, "1970-01-01 00:00:00")
        XCTAssertEqual(result[0]["startDateUtc"] as? String, "1970-01-01 00:00:00")
    }

    func test_processInboxMessages_collapsesDottedMediaKeysIntoNestedMap() {
        let raw: [Any] = [[
            "id": "m1",
            "media.url": "https://example.com/a.png",
            "media.altText": "alt",
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        let media = result[0]["media"] as? [String: Any]
        XCTAssertEqual(media?["url"] as? String, "https://example.com/a.png")
        XCTAssertEqual(media?["altText"] as? String, "alt")
        XCTAssertFalse(result[0].keys.contains("media.url"))
        XCTAssertFalse(result[0].keys.contains("media.altText"))
    }

    func test_processInboxMessages_serializesCustomDictAsJsonString() {
        let raw: [Any] = [[
            "id": "m1",
            "custom": ["k": "v"],
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        guard let jsonString = result[0]["custom"] as? String,
              let data = jsonString.data(using: .utf8),
              let parsed = try? JSONSerialization.jsonObject(with: data)
                as? [String: String] else {
            XCTFail("custom should be a JSON string of the source dict")
            return
        }
        XCTAssertEqual(parsed, ["k": "v"])
    }

    func test_processInboxMessages_passesCustomStringThrough() {
        let raw: [Any] = [[
            "id": "m1",
            "custom": "{\"already\":\"json\"}",
        ] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result[0]["custom"] as? String, "{\"already\":\"json\"}")
    }

    func test_processInboxMessages_skipsNonDictionaryEntries() {
        let raw: [Any] = ["not a dict", 42, ["id": "m1"] as [AnyHashable: Any]]

        let result = InboxUtility.processInboxMessages(raw)

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0]["id"] as? String, "m1")
    }
}
