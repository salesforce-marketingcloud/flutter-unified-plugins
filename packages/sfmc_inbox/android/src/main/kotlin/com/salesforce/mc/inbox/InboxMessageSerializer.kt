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
import com.salesforce.marketingcloud.sfmcsdk.components.events.Event
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * Serializes [InboxMessage] models from the native SDK into Flutter-compatible maps.
 *
 * Field mapping rules:
 * - Required fields (`id`, `read`, `deleted`) are always written.
 * - Optional fields are written only when the native value is non-null.
 * - Empty message customKeys and buttons are omitted, matching iOS.
 * - [InboxMessage.InboxStyledText] is flattened to its `text` property
 *   (`subject`, `subtitle`, `inboxMessage` → `message`).
 * - Dates are UTC strings in `"yyyy-MM-dd HH:mm:ss"` format.
 * - `messageType` is written as `.index` (integer: LEGACY = 0, ADV = 1, PCTI = 2).
 * - `source` is mapped via [sourceNameFromProducer] (`"MCE"`, `"MAM"`, `"INBOX"`).
 */
internal object InboxMessageSerializer {

    // SimpleDateFormat is NOT thread-safe (it keeps mutable Calendar state during format()).
    // messagesToList() runs on the plugin's worker thread, so a shared instance is not safe if
    // that ever changes or the serializer is called from elsewhere. Create one per call instead.
    private fun formatDate(date: Date?): String? = date?.let {
        SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }.format(it)
    }

    /**
     * Maps the SDK's [Event.Producer] enum to the cross-platform source name exposed to Dart.
     * - `MCE_MODULE` → `"MCE"`
     * - `MAM_MODULE` → `"MAM"`
     * - `INBOX_FEATURE_MODULE` → `"INBOX"`
     * Any other producer is passed through as its enum name.
     * iOS uses the same names in InboxMessageSerializer.swift.
     */
    fun sourceNameFromProducer(source: Event.Producer): String = when (source) {
        Event.Producer.MCE_MODULE -> "MCE"
        Event.Producer.MAM_MODULE -> "MAM"
        Event.Producer.INBOX_FEATURE_MODULE -> "INBOX"
        else -> source.name
    }

    fun messagesToList(messages: List<InboxMessage>): List<Map<String, Any?>> {
        return messages.map { msg -> messageToMap(msg) }
    }

    fun messageToMap(message: InboxMessage): Map<String, Any?> {
        return buildMap {
            put("id", message.id)
            message.subject?.let { put("subject", it.text) }
            message.subtitle?.let { put("subtitle", it.text) }
            message.inboxMessage?.let { put("message", it.text) }
            message.sound?.let { put("sound", it) }
            message.media?.let { put("media", mediaToMap(it)) }
            formatDate(message.startDateUtc)?.let { put("startDateUtc", it) }
            formatDate(message.endDateUtc)?.let { put("endDateUtc", it) }
            formatDate(message.sendDateUtc)?.let { put("sendDateUtc", it) }
            message.custom?.let { put("custom", it) }
            message.customKeys?.takeIf { it.isNotEmpty() }?.let { put("customKeys", it) }
            put("messageType", message.messageType.index)
            put("audienceType", message.audienceType)
            put("action", actionToMap(message.action))
            message.buttons?.takeIf { it.isNotEmpty() }?.let { put("buttons", buttonsToList(it)) }
            put("source", sourceNameFromProducer(message.source))
            put("read", message.read)
            put("deleted", message.deleted)
            message.notificationMessage?.let { put("notificationMessage", notificationMessageToMap(it)) }
        }
    }

    private fun mediaToMap(media: InboxMessage.InboxMedia): Map<String, Any?> {
        return buildMap {
            put("url", media.url)
            media.altText?.let { put("altText", it) }
            media.mediaType?.let { put("mediaType", it) }
            media.mimeType?.let { put("mimeType", it) }
        }
    }

    private fun actionToMap(action: InboxMessage.InboxAction): Map<String, Any?> {
        return buildMap {
            put("type", action.type)
            action.value?.let { put("value", it) }
        }
    }

    private fun buttonsToList(buttons: List<InboxMessage.InboxButton>): List<Map<String, Any?>> {
        return buttons.map { button ->
            buildMap {
                put("id", button.id)
                put("index", button.index)
                put("text", button.text)
                put("action", actionToMap(button.action))
            }
        }
    }

    /**
     * The push notification the message arrived with. Serializes the common subset
     * of fields available on both Android and iOS for platform parity.
     */
    private fun notificationMessageToMap(notification: NotificationMessage): Map<String, Any?> {
        return buildMap {
            // Common fields (both platforms)
            put("id", notification.id)
            put("alert", notification.alert)
            notification.title?.let { put("title", it) }
            notification.subtitle?.let { put("subtitle", it) }
            notification.url?.let { put("url", it) }
            notification.custom?.let { put("custom", it) }
            put("customKeys", notification.customKeys)
            notification.soundName?.let { put("soundName", it) }
            notification.mediaUrl?.let { put("mediaUrl", it) }
            notification.mediaAltText?.let { put("mediaAltText", it) }
            notification.requestId?.let { put("requestId", it) }
            // RichFeatures is an SDK object, not a StandardMessageCodec value.
            // Use its canonical JSON, then recursively convert JSON containers.
            notification.richFeatures?.toJson()?.let {
                put("richFeatures", jsonObjectToMap(JSONObject(it)))
            }
            // Android has no typed category property; preserve it only if supplied.
            notification.payload?.get("category")?.let { put("category", it) }

            // Android-specific fields
            notification.channelId?.let { put("channelId", it) }
            notification.visibility?.let { put("visibility", it.name) }
        }
    }

    private fun jsonObjectToMap(value: JSONObject): Map<String, Any?> {
        val result = mutableMapOf<String, Any?>()
        val keys = value.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            result[key] = jsonValueToCodecValue(value.get(key))
        }
        return result
    }

    private fun jsonValueToCodecValue(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONObject -> jsonObjectToMap(value)
        is JSONArray -> (0 until value.length()).map { jsonValueToCodecValue(value.get(it)) }
        else -> value
    }
}
