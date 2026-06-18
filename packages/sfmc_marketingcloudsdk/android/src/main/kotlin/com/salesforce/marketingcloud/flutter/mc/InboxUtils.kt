/*
 * Copyright 2026 Salesforce, Inc.
 *
 * Redistribution and use in source and binary forms, with or without modification,
 * are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice, this
 *    list of conditions and the following disclaimer.
 *
 * 2. Redistributions in binary form must reproduce the above copyright notice,
 *    this list of conditions and the following disclaimer in the documentation
 *    and/or other materials provided with the distribution.
 *
 * 3. Neither the name of the copyright holder nor the names of its contributors
 *    may be used to endorse or promote products derived from this software without
 *    specific prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
 * ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 * WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
 * IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
 * INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
 * BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
 * DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
 * LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
 * OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
 * ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */
package com.salesforce.marketingcloud.flutter.mc

import com.salesforce.marketingcloud.messages.inbox.InboxMessage
import com.salesforce.marketingcloud.notifications.NotificationMessage
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

internal object InboxUtils {

    // SimpleDateFormat is NOT thread-safe (it keeps mutable Calendar state during format()).
    // messagesToList() runs inside requestSdk{} callbacks on the SDK's background thread pool,
    // so concurrent inbox calls could corrupt a shared instance. Create one per call instead.
    fun formatDate(date: Date?): String? = date?.let {
        SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }.format(it)
    }

    fun mediaToMap(media: InboxMessage.Media?): Map<String, Any?>? {
        if (media == null) return null
        return mapOf(
            "altText" to media.altText,
            "url" to media.url
        )
    }

    fun notificationMessageToMap(nm: NotificationMessage?): Map<String, Any?>? {
        if (nm == null) return null
        return mapOf(
            "id" to nm.id,
            "alert" to nm.alert,
            "title" to nm.title,
            "subtitle" to nm.subtitle,
            "custom" to nm.custom,
            "customKeys" to nm.customKeys,
            "mediaUrl" to nm.mediaUrl,
            "mediaAltText" to nm.mediaAltText,
            "payload" to nm.payload,
            "url" to nm.url,
            "sound" to nm.sound.name,
            "soundName" to nm.soundName,
            "type" to nm.type.name,
            "trigger" to nm.trigger.name,
            "region" to nm.region?.toString(),
            "richFeatures" to nm.richFeatures?.toString()
        )
    }

    fun messagesToList(messages: List<InboxMessage>): List<Map<String, Any?>> {
        return messages.map { msg ->
            mapOf(
                "id" to msg.id,
                "subject" to msg.subject,
                "title" to msg.title,
                "alert" to msg.alert,
                "sound" to msg.sound,
                "media" to mediaToMap(msg.media),
                "startDateUtc" to formatDate(msg.startDateUtc),
                "endDateUtc" to formatDate(msg.endDateUtc),
                "sendDateUtc" to formatDate(msg.sendDateUtc),
                "url" to msg.url,
                "custom" to msg.custom,
                "customKeys" to msg.customKeys,
                "subtitle" to msg.subtitle,
                "inboxMessage" to msg.inboxMessage,
                "inboxSubtitle" to msg.inboxSubtitle,
                "notificationMessage" to notificationMessageToMap(msg.notificationMessage),
                "messageType" to msg.messageType,
                "read" to msg.read,
                "deleted" to msg.deleted
            )
        }
    }
}
