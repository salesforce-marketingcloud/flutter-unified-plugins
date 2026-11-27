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

package com.salesforce.mc.inbox

import com.salesforce.marketingcloud.inboxmodels.InboxMessage
import com.salesforce.marketingcloud.pushmodels.NotificationMessage
import com.salesforce.marketingcloud.pushmodels.rich.RichFeatures
import com.salesforce.marketingcloud.sfmcsdk.components.events.Event
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import io.flutter.plugin.common.StandardMessageCodec
import java.util.Date

/**
 * Uses real SDK model instances through a test-only Java fixture helper.
 * Java can call the public JVM constructors that Kotlin exposes as internal.
 * The models expose `@JvmField` properties, which MockK cannot stub, so mocks are not used here.
 */
class InboxMessageSerializerTest {

    @Test
    fun `messageType is serialized as its index`() {
        assertEquals(0, serialize(inboxMessage(messageType = InboxMessage.InboxMessageType.LEGACY))["messageType"])
        assertEquals(1, serialize(inboxMessage(messageType = InboxMessage.InboxMessageType.ADV))["messageType"])
        assertEquals(2, serialize(inboxMessage(messageType = InboxMessage.InboxMessageType.PCTI))["messageType"])
    }

    @Test
    fun `sourceNameFromProducer maps producers to MCE MAM INBOX`() {
        assertEquals("MCE", InboxMessageSerializer.sourceNameFromProducer(Event.Producer.MCE_MODULE))
        assertEquals("MAM", InboxMessageSerializer.sourceNameFromProducer(Event.Producer.MAM_MODULE))
        assertEquals("INBOX", InboxMessageSerializer.sourceNameFromProducer(Event.Producer.INBOX_FEATURE_MODULE))
    }

    @Test
    fun `message source is serialized with the cross-platform name`() {
        assertEquals("MAM", serialize(inboxMessage(source = Event.Producer.MAM_MODULE))["source"])
    }

    @Test
    fun `dates are serialized as UTC strings`() {
        // 2024-06-15 10:30:00 UTC
        val date = Date(1718447400000L)
        val result = serialize(inboxMessage(sendDateUtc = date, startDateUtc = date, endDateUtc = date))

        assertEquals("2024-06-15 10:30:00", result["sendDateUtc"])
        assertEquals("2024-06-15 10:30:00", result["startDateUtc"])
        assertEquals("2024-06-15 10:30:00", result["endDateUtc"])
    }

    @Test
    fun `required fields are always written`() {
        val result = serialize(inboxMessage(id = "test-id-123", read = true, deleted = false))

        assertEquals("test-id-123", result["id"])
        assertEquals(true, result["read"])
        assertEquals(false, result["deleted"])
    }

    @Test
    fun `null optional fields are omitted`() {
        val result = serialize(inboxMessage(subject = null, inboxMessage = null))

        listOf(
            "subject", "subtitle", "message", "sound", "media", "custom",
            "customKeys", "buttons", "notificationMessage", "startDateUtc",
        ).forEach { assertFalse("$it should be omitted", result.containsKey(it)) }
    }

    @Test
    fun givenEmptyMessageCollections_whenSerialized_thenKeysAndAndroidBadgeAreAbsent() {
        val result = serialize(inboxMessage(customKeys = emptyMap(), buttons = emptyList()))

        assertFalse(result.containsKey("customKeys"))
        assertFalse(result.containsKey("buttons"))
        assertFalse(result.containsKey("countInBadge"))
    }

    @Test
    fun `styled text is flattened to its text`() {
        val result = serialize(
            inboxMessage(
                subject = InboxMessage.InboxStyledText("Subject"),
                subtitle = InboxMessage.InboxStyledText("Subtitle"),
                inboxMessage = InboxMessage.InboxStyledText("Body"),
            )
        )

        assertEquals("Subject", result["subject"])
        assertEquals("Subtitle", result["subtitle"])
        assertEquals("Body", result["message"])
    }

    @Test
    fun `custom and customKeys are passed through`() {
        val result = serialize(inboxMessage(custom = "{\"k\":\"v\"}", customKeys = mapOf("ck" to "cv")))

        assertEquals("{\"k\":\"v\"}", result["custom"])
        assertEquals(mapOf("ck" to "cv"), result["customKeys"])
    }

    @Test
    fun `action omits a null value`() {
        val result = serialize(inboxMessage(action = InboxTestFixtures.action("NONE", null)))

        assertEquals(mapOf("type" to "NONE"), result["action"])
    }

    @Test
    fun `action includes a non-null value`() {
        val result = serialize(inboxMessage(action = InboxTestFixtures.action("WEB_URL", "https://example.com")))

        assertEquals(mapOf("type" to "WEB_URL", "value" to "https://example.com"), result["action"])
    }

    @Test
    fun `media is serialized with optional fields omitted when null`() {
        val full = serialize(
            inboxMessage(media = InboxTestFixtures.media("https://example.com/a.png", "alt", "IMAGE", "image/png"))
        )
        assertEquals(
            mapOf(
                "url" to "https://example.com/a.png",
                "altText" to "alt",
                "mediaType" to "IMAGE",
                "mimeType" to "image/png",
            ),
            full["media"],
        )

        val minimal = serialize(inboxMessage(media = InboxTestFixtures.media("https://example.com/a.png", null, null, null)))
        assertEquals(mapOf("url" to "https://example.com/a.png"), minimal["media"])
    }

    @Test
    fun `buttons are serialized in order with nested action`() {
        val buttons = listOf(
            InboxTestFixtures.button("btn-1", 0, "Open", InboxTestFixtures.action("APP_URL", "myapp://open")),
            InboxTestFixtures.button("btn-2", 1, "Close", InboxTestFixtures.action("NONE", null)),
        )
        val result = serialize(inboxMessage(buttons = buttons))

        @Suppress("UNCHECKED_CAST")
        val list = result["buttons"] as List<Map<String, Any?>>
        assertEquals(2, list.size)
        assertEquals(
            mapOf(
                "id" to "btn-1",
                "index" to 0,
                "text" to "Open",
                "action" to mapOf("type" to "APP_URL", "value" to "myapp://open"),
            ),
            list[0],
        )
        assertEquals(mapOf("type" to "NONE"), list[1]["action"])
    }

    @Test
    fun `notificationMessage is serialized with the cross-platform keys`() {
        val notification = notificationMessage()
        val result = serialize(inboxMessage(notificationMessage = notification))

        @Suppress("UNCHECKED_CAST")
        val map = result["notificationMessage"] as Map<String, Any?>
        assertEquals("notif-123", map["id"])
        assertEquals("Alert text", map["alert"])
        assertEquals("Title", map["title"])
        assertEquals("Subtitle", map["subtitle"])
        assertEquals("https://example.com", map["url"])
        assertEquals("{\"key\":\"value\"}", map["custom"])
        assertEquals(mapOf("ck1" to "cv1"), map["customKeys"])
        assertEquals("chime.mp3", map["soundName"])
        assertEquals("https://example.com/image.png", map["mediaUrl"])
        assertEquals("Image description", map["mediaAltText"])
        assertEquals("req-456", map["requestId"])
        assertEquals("channel-1", map["channelId"])
        assertNull(map["visibility"])
        assertFalse(map.containsKey("richFeatures"))
        assertFalse(map.containsKey("category"))
    }

    @Test
    fun givenNativeRichFeatures_whenSerialized_thenNestedJsonIsFlutterCodecSafe() {
        val richFeatures = requireNotNull(RichFeatures.fromJson("""
            {
              "lic": "https://example.com/icon.png",
              "sic": "inbox_icon",
              "vt": {"t":"0", "it":[{"id":"card", "md":{"ul":"https://example.com/card.png"}}]},
              "btn": [{"id":"open"}]
            }
        """.trimIndent()))
        val notification = InboxTestFixtures.notificationMessage(richFeatures, null)
        val payload = serialize(inboxMessage(notificationMessage = notification))
        val expected = mapOf(
            "lic" to "https://example.com/icon.png",
            "sic" to "inbox_icon",
            "vt" to mapOf("t" to "0", "it" to listOf(
                mapOf("id" to "card", "md" to mapOf("ul" to "https://example.com/card.png"))
            )),
            "btn" to listOf(mapOf("id" to "open")),
        )
        val notificationMap = payload["notificationMessage"] as Map<*, *>
        assertEquals(expected, notificationMap["richFeatures"])
        assertFalse(notificationMap.containsKey("category"))

        val codec = StandardMessageCodec.INSTANCE
        val encoded = requireNotNull(codec.encodeMessage(payload))
        encoded.flip()
        assertEquals(payload, codec.decodeMessage(encoded))
    }

    @Test
    fun givenNotificationCategoryInRawPayload_whenSerialized_thenCategoryIsPreserved() {
        val notification = InboxTestFixtures.notificationMessage(
            null, mapOf("category" to "INBOX_CATEGORY")
        )
        val payload = serialize(inboxMessage(notificationMessage = notification))
        val notificationMap = payload["notificationMessage"] as Map<*, *>

        assertEquals("INBOX_CATEGORY", notificationMap["category"])
        assertFalse(notificationMap.containsKey("richFeatures"))
    }

    @Test
    fun `messagesToList preserves order`() {
        val result = InboxMessageSerializer.messagesToList(
            listOf(inboxMessage(id = "msg-1"), inboxMessage(id = "msg-2"), inboxMessage(id = "msg-3"))
        )

        assertEquals(listOf("msg-1", "msg-2", "msg-3"), result.map { it["id"] })
        assertTrue(InboxMessageSerializer.messagesToList(emptyList()).isEmpty())
    }

    @Test
    fun givenNativeMessageWithNestedFields_whenEncodedForFlutter_thenCodecPreservesPayload() {
        val payload = serialize(inboxMessage(
            notificationMessage = notificationMessage(),
            custom = "{\"enabled\":true}",
            customKeys = mapOf("key" to "value"),
            buttons = listOf(InboxTestFixtures.button(
                "button", 0, "Open", InboxTestFixtures.action("WEB_URL", "https://example.com")
            )),
        ))
        val codec = StandardMessageCodec.INSTANCE
        val encoded = requireNotNull(codec.encodeMessage(payload))
        encoded.flip()
        val decoded = codec.decodeMessage(encoded)

        assertEquals(payload, decoded)
        @Suppress("UNCHECKED_CAST")
        val decodedMap = decoded as Map<String, Any?>
        assertEquals(0, decodedMap["messageType"])
        assertEquals("MCE", decodedMap["source"])
    }

    private fun serialize(message: InboxMessage) = InboxMessageSerializer.messageToMap(message)

    private fun inboxMessage(
        id: String = "msg-1",
        subject: InboxMessage.InboxStyledText? = InboxMessage.InboxStyledText("Subject"),
        subtitle: InboxMessage.InboxStyledText? = null,
        inboxMessage: InboxMessage.InboxStyledText? = InboxMessage.InboxStyledText("Body"),
        sound: String? = null,
        media: InboxMessage.InboxMedia? = null,
        startDateUtc: Date? = null,
        endDateUtc: Date? = null,
        sendDateUtc: Date? = null,
        custom: String? = null,
        customKeys: Map<String, String>? = null,
        notificationMessage: NotificationMessage? = null,
        messageType: InboxMessage.InboxMessageType = InboxMessage.InboxMessageType.LEGACY,
        deleted: Boolean = false,
        source: Event.Producer = Event.Producer.MCE_MODULE,
        action: InboxMessage.InboxAction = InboxTestFixtures.action("NONE", null),
        buttons: List<InboxMessage.InboxButton>? = null,
        audienceType: String = "all",
        read: Boolean = false,
    ): InboxMessage {
        // Positional to match the SDK's primary constructor:
        // (id, requestId, messageHash, subject, sound, media, startDateUtc, endDateUtc, sendDateUtc,
        //  custom, customKeys, subtitle, inboxMessage, notificationMessage, viewCount, messageType,
        //  deleted, source, action, buttons, audienceType, richComponents)
        val message = InboxMessage(
            id, null, null, subject, sound, media, startDateUtc, endDateUtc, sendDateUtc,
            custom, customKeys, subtitle, inboxMessage, notificationMessage, 0, messageType,
            deleted, source, action, buttons, audienceType, null,
        )
        // `read` is not a constructor parameter and its setter is not public.
        InboxMessage::class.java.getDeclaredField("read").apply { isAccessible = true }.setBoolean(message, read)
        return message
    }

    private fun notificationMessage(): NotificationMessage = InboxTestFixtures.notificationMessage()
}
