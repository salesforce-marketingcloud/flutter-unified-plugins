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

import XCTest
import Flutter
@testable import sfmc_inbox
import SFMCSDK
import InboxFeatureSDK

// MARK: - Mocks

private class MockInboxText: NSObject, InboxText {
    @objc var text: String
    init(_ text: String) { self.text = text }
}

private class MockInboxAction: NSObject, InboxAction {
    @objc var type: String
    @objc var value: String?
    init(type: String, value: String? = nil) {
        self.type = type
        self.value = value
    }
}

private class MockInboxMedia: NSObject, InboxMedia {
    @objc var url: String = ""
    @objc var altText: String?
    @objc var type: String?
    @objc var mimeType: String?
}

private class MockInboxButton: NSObject, InboxButton {
    @objc var id: String = ""
    @objc var index: Int = 0
    @objc var text: String = ""
    @objc var action: any InboxAction = MockInboxAction(type: "NONE")
}

private class MockInboxMessage: NSObject, InboxMessage {
    @objc var messageId: String
    @objc var messageType: InboxMessageType = .legacy
    @objc var source: String? = "engagement"
    @objc var audienceType: String = "all"
    @objc var subject: (any InboxText)?
    @objc var subtitle: (any InboxText)?
    @objc var message: (any InboxText)?
    @objc var action: any InboxAction = MockInboxAction(type: "NONE")
    @objc var custom: String?
    @objc var customKeys: [String: Any]?
    @objc var sound: String?
    @objc var media: (any InboxMedia)?
    @objc var buttons: [any InboxButton]?
    @objc var notificationMessage: [String: Any]?
    @objc var read: Bool
    @objc var deleted: Bool
    @objc var countInBadge: Bool = true
    @objc var startDate: Date?
    @objc var endDate: Date?
    @objc var sendDate: Date?

    init(id: String, read: Bool = false, deleted: Bool = false) {
        self.messageId = id
        self.read = read
        self.deleted = deleted
    }
}

class InboxMessageSerializerTests: XCTestCase {

    /// Flattens the `Any??` returned by subscripting `[String: Any?]`.
    private func value(_ dict: [String: Any?], _ key: String) -> Any? {
        return dict[key] ?? nil
    }

    private func serialize(_ message: MockInboxMessage) -> [String: Any?] {
        return InboxMessageSerializer.messageToMap(message)
    }

    private func notification(_ message: MockInboxMessage) -> [String: Any]? {
        return value(serialize(message), "notificationMessage") as? [String: Any]
    }

    // MARK: - Date Formatting Tests

    func testFormatDate_returnsUTCFormat() {
        // 2024-06-15 10:30:00 UTC
        let date = Date(timeIntervalSince1970: 1718447400)
        let result = InboxMessageSerializer.formatDate(date)
        XCTAssertEqual(result, "2024-06-15 10:30:00")
    }

    func testFormatDate_handlesMidnight() {
        // Midnight UTC on Jan 1, 2024
        let date = Date(timeIntervalSince1970: 1704067200)
        let result = InboxMessageSerializer.formatDate(date)
        XCTAssertEqual(result, "2024-01-01 00:00:00")
    }

    // MARK: - Source Name Tests

    func testSourceNameFromProducer_engagement_returnsMce() {
        let result = InboxMessageSerializer.sourceNameFromProducer(.engagement)
        XCTAssertEqual(result, "MCE")
    }

    func testSourceNameFromProducer_mobileAppMessaging_returnsMam() {
        let result = InboxMessageSerializer.sourceNameFromProducer(.mobileAppMessaging)
        XCTAssertEqual(result, "MAM")
    }

    func testSourceNameFromProducer_inboxFeature_returnsInbox() {
        let result = InboxMessageSerializer.sourceNameFromProducer(.inboxFeature)
        XCTAssertEqual(result, "INBOX")
    }

    // MARK: - Required Fields

    func testMessageToMap_withRequiredFields_containsIdReadDeleted() {
        let result = serialize(MockInboxMessage(id: "msg-123", read: true, deleted: false))

        XCTAssertEqual(value(result, "id") as? String, "msg-123")
        XCTAssertEqual(value(result, "read") as? Bool, true)
        XCTAssertEqual(value(result, "deleted") as? Bool, false)
    }

    // MARK: - Text Fields

    func testMessageToMap_withTextFields_extractsTextFromInboxText() {
        let message = MockInboxMessage(id: "msg-1")
        message.subject = MockInboxText("Test Subject")
        message.subtitle = MockInboxText("Test Subtitle")
        message.message = MockInboxText("Test Message Body")

        let result = serialize(message)

        XCTAssertEqual(value(result, "subject") as? String, "Test Subject")
        XCTAssertEqual(value(result, "subtitle") as? String, "Test Subtitle")
        XCTAssertEqual(value(result, "message") as? String, "Test Message Body")
    }

    // MARK: - Null/Optional Fields

    func testMessageToMap_withNullOptionalFields_omitsNullFields() {
        let result = serialize(MockInboxMessage(id: "msg-1"))

        XCTAssertNil(value(result, "subject"))
        XCTAssertNil(value(result, "subtitle"))
        XCTAssertNil(value(result, "message"))
        XCTAssertNil(value(result, "media"))
        XCTAssertNil(value(result, "buttons"))
        XCTAssertNil(value(result, "custom"))
    }

    // MARK: - MessageType Serialization

    func testMessageToMap_withLegacyType_serializesAsZero() {
        let message = MockInboxMessage(id: "msg-1")
        message.messageType = .legacy

        XCTAssertEqual(value(serialize(message), "messageType") as? Int, 0)
    }

    func testMessageToMap_withAdvancedType_serializesAsOne() {
        let message = MockInboxMessage(id: "msg-1")
        message.messageType = .advanced

        XCTAssertEqual(value(serialize(message), "messageType") as? Int, 1)
    }

    func testMessageToMap_withPctiType_serializesAsTwo() {
        let message = MockInboxMessage(id: "msg-1")
        message.messageType = .pcti

        XCTAssertEqual(value(serialize(message), "messageType") as? Int, 2)
    }

    // MARK: - Source Serialization (ModuleName → Dart source name)

    func testMessageToMap_withEngagementSource_serializesAsMce() {
        let message = MockInboxMessage(id: "msg-1")
        message.source = "engagement"

        XCTAssertEqual(value(serialize(message), "source") as? String, "MCE")
    }

    func testMessageToMap_withMobileAppMessagingSource_serializesAsMam() {
        let message = MockInboxMessage(id: "msg-1")
        message.source = "mobileAppMessaging"

        XCTAssertEqual(value(serialize(message), "source") as? String, "MAM")
    }

    func testMessageToMap_withInboxFeatureSource_serializesAsInbox() {
        let message = MockInboxMessage(id: "msg-1")
        message.source = "inboxFeature"

        XCTAssertEqual(value(serialize(message), "source") as? String, "INBOX")
    }

    func testMessageToMap_withNilSource_serializesAsUnknown() {
        let message = MockInboxMessage(id: "msg-1")
        message.source = nil

        XCTAssertEqual(value(serialize(message), "source") as? String, "UNKNOWN")
    }

    func testMessageToMap_withUnknownSource_passesThroughUnchanged() {
        let message = MockInboxMessage(id: "msg-1")
        message.source = "some_future_module"

        XCTAssertEqual(value(serialize(message), "source") as? String, "some_future_module")
    }

    // MARK: - Dates

    func testMessageToMap_withDates_formatsAsUtcStrings() {
        let message = MockInboxMessage(id: "msg-1")
        // 2024-06-15 10:30:00 UTC
        let date = Date(timeIntervalSince1970: 1718447400)
        message.startDate = date
        message.endDate = date
        message.sendDate = date

        let result = serialize(message)

        XCTAssertEqual(value(result, "startDateUtc") as? String, "2024-06-15 10:30:00")
        XCTAssertEqual(value(result, "endDateUtc") as? String, "2024-06-15 10:30:00")
        XCTAssertEqual(value(result, "sendDateUtc") as? String, "2024-06-15 10:30:00")
    }

    // MARK: - Media

    func testMessageToMap_withMedia_serializesMediaFields() {
        let message = MockInboxMessage(id: "msg-1")
        let media = MockInboxMedia()
        media.url = "https://example.com/image.png"
        media.altText = "Example image"
        media.type = "IMAGE"
        media.mimeType = "image/png"
        message.media = media

        let mediaDict = value(serialize(message), "media") as? [String: Any?]

        XCTAssertNotNil(mediaDict)
        XCTAssertEqual(mediaDict.flatMap { value($0, "url") } as? String, "https://example.com/image.png")
        XCTAssertEqual(mediaDict.flatMap { value($0, "altText") } as? String, "Example image")
        XCTAssertEqual(mediaDict.flatMap { value($0, "mediaType") } as? String, "IMAGE")
        XCTAssertEqual(mediaDict.flatMap { value($0, "mimeType") } as? String, "image/png")
    }

    // MARK: - Buttons

    func testMessageToMap_withButtons_serializesButtonArray() {
        let message = MockInboxMessage(id: "msg-1")
        let button = MockInboxButton()
        button.id = "btn-1"
        button.index = 0
        button.text = "Click Me"
        button.action = MockInboxAction(type: "WEB_URL", value: "https://example.com")
        message.buttons = [button]

        let buttons = value(serialize(message), "buttons") as? [[String: Any?]]

        XCTAssertEqual(buttons?.count, 1)
        guard let buttonDict = buttons?.first else { return XCTFail("missing button") }
        XCTAssertEqual(value(buttonDict, "id") as? String, "btn-1")
        XCTAssertEqual(value(buttonDict, "index") as? Int, 0)
        XCTAssertEqual(value(buttonDict, "text") as? String, "Click Me")
        let action = value(buttonDict, "action") as? [String: Any?]
        XCTAssertEqual(action.flatMap { value($0, "type") } as? String, "WEB_URL")
        XCTAssertEqual(action.flatMap { value($0, "value") } as? String, "https://example.com")
    }

    // MARK: - NotificationMessage

    func testMessageToMap_withNotificationMessage_normalizesCommonKeys() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = [
            "id": "notif-123",
            "alert": "You have a new message",
            "title": "New Message",
            "subtitle": "From Marketing Cloud",
            "url": "https://example.com/open",
            "custom": "{\"key\":\"value\"}"
        ]

        let notif = notification(message)

        XCTAssertNotNil(notif)
        XCTAssertEqual(notif?["id"] as? String, "notif-123")
        XCTAssertEqual(notif?["alert"] as? String, "You have a new message")
        XCTAssertEqual(notif?["title"] as? String, "New Message")
        XCTAssertEqual(notif?["subtitle"] as? String, "From Marketing Cloud")
        XCTAssertEqual(notif?["url"] as? String, "https://example.com/open")
        XCTAssertEqual(notif?["custom"] as? String, "{\"key\":\"value\"}")
    }

    func testMessageToMap_withNotificationMessageKeys_renamesKeysToCustomKeys() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = ["id": "notif-1", "keys": ["key1": "value1", "key2": "value2"]]

        let notif = notification(message)

        XCTAssertNil(notif?["keys"])
        let customKeys = notif?["customKeys"] as? [String: String]
        XCTAssertEqual(customKeys?["key1"], "value1")
        XCTAssertEqual(customKeys?["key2"], "value2")
    }

    func testMessageToMap_withNotificationMessageIosKeys_normalizesAndPassesThrough() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = [
            "id": "notif-1",
            "requestId": "req-456",
            "category": "INBOX_CATEGORY",
            "sound": "notification.wav",
            "mediaUrl": "https://example.com/image.png",
            "mediaAltText": "Promo image"
        ]

        let notif = notification(message)

        XCTAssertEqual(notif?["requestId"] as? String, "req-456")
        XCTAssertEqual(notif?["category"] as? String, "INBOX_CATEGORY")
        XCTAssertNil(notif?["sound"])
        XCTAssertEqual(notif?["soundName"] as? String, "notification.wav")
        XCTAssertEqual(notif?["mediaUrl"] as? String, "https://example.com/image.png")
        XCTAssertEqual(notif?["mediaAltText"] as? String, "Promo image")
    }

    func testMessageToMap_withNotificationMessageRichFeatures_renamesRfToRichFeatures() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = ["id": "notif-1", "_rf": ["internal": "data"]]

        let notif = notification(message)

        XCTAssertNil(notif?["_rf"])
        XCTAssertEqual((notif?["richFeatures"] as? [String: String])?["internal"], "data")
    }

    func testMessageToMap_withNilNotificationMessage_omitsKey() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = nil

        XCTAssertNil(value(serialize(message), "notificationMessage"))
    }

    func testMessageToMap_withNotificationMessageNullValues_omitsNullValues() {
        let message = MockInboxMessage(id: "msg-1")
        message.notificationMessage = ["id": "notif-1", "title": NSNull(), "alert": "Test alert"]

        let notif = notification(message)

        XCTAssertNotNil(notif)
        XCTAssertNil(notif?["title"])
        XCTAssertEqual(notif?["alert"] as? String, "Test alert")
    }

    func testGivenNestedNativeMessageWhenEncodedThenFlutterCodecPreservesPayloadTypes() {
        let message = MockInboxMessage(id: "codec-message")
        message.source = "mobileAppMessaging"
        message.subject = MockInboxText("Subject")
        message.action = MockInboxAction(type: "WEB_URL", value: "https://example.com")
        message.notificationMessage = [
            "id": "notification",
            "alert": "Alert",
            "keys": ["flag": true, "count": 2],
            "sound": "default",
            "_rf": ["items": ["image", NSNull(), 1] as [Any]]
        ]
        let codec = FlutterStandardMessageCodec.sharedInstance()
        guard let encoded = codec.encode(serialize(message)),
              let decoded = codec.decode(encoded) as? [String: Any] else {
            XCTFail("Native message must round-trip through FlutterStandardMessageCodec")
            return
        }
        XCTAssertEqual(decoded["messageType"] as? Int, 0)
        XCTAssertEqual(decoded["source"] as? String, "MAM")
        XCTAssertEqual(decoded["audienceType"] as? String, "all")
        XCTAssertEqual((decoded["action"] as? [String: Any])?["type"] as? String, "WEB_URL")
        let notification = decoded["notificationMessage"] as? [String: Any]
        XCTAssertEqual(notification?["soundName"] as? String, "default")
        XCTAssertEqual((notification?["customKeys"] as? [String: Any])?["flag"] as? Bool, true)
        XCTAssertNotNil(notification?["richFeatures"])
    }

    // MARK: - Array Serialization

    func testProcessInboxMessages_withMultipleMessages_preservesOrder() {
        let messages = [MockInboxMessage(id: "msg-1"), MockInboxMessage(id: "msg-2"), MockInboxMessage(id: "msg-3")]

        let result = InboxMessageSerializer.processInboxMessages(messages)

        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result.map { value($0, "id") as? String }, ["msg-1", "msg-2", "msg-3"])
    }

    func testProcessInboxMessages_withEmptyList_returnsEmptyArray() {
        XCTAssertTrue(InboxMessageSerializer.processInboxMessages([]).isEmpty)
    }
}
