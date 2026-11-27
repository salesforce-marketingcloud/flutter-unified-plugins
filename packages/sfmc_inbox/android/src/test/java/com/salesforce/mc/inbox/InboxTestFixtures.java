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

package com.salesforce.mc.inbox;

import com.salesforce.marketingcloud.inboxmodels.InboxMessage;
import com.salesforce.marketingcloud.pushmodels.NotificationMessage;
import com.salesforce.marketingcloud.pushmodels.rich.RichFeatures;
import java.util.Collections;
import java.util.Map;

/**
 * Real SDK fixtures for serializer tests. These constructors are public in JVM
 * bytecode, but Kotlin metadata restricts calls from a different Kotlin module.
 * Keep that interop confined to test sources instead of mocking direct fields.
 */
public final class InboxTestFixtures {
    private InboxTestFixtures() {}

    public static InboxMessage.InboxAction action(String type, String value) {
        return new InboxMessage.InboxAction(type, value);
    }

    public static InboxMessage.InboxMedia media(
            String url, String altText, String mediaType, String mimeType) {
        return new InboxMessage.InboxMedia(url, altText, mediaType, mimeType);
    }

    public static InboxMessage.InboxButton button(
            String id, int index, String text, InboxMessage.InboxAction action) {
        return new InboxMessage.InboxButton(id, index, text, action);
    }

    public static NotificationMessage notificationMessage() {
        return notificationMessage(null, null);
    }

    public static NotificationMessage notificationMessage(
            RichFeatures richFeatures, Map<String, String> payload) {
        return new NotificationMessage(
                "notif-123", "req-456", null, "Alert text", NotificationMessage.Sound.CUSTOM,
                "chime.mp3", "Title", "Subtitle", NotificationMessage.Type.OTHER,
                NotificationMessage.Trigger.PUSH, "https://example.com",
                "https://example.com/image.png", "Image description",
                Collections.singletonMap("ck1", "cv1"), "{\"key\":\"value\"}",
                payload, richFeatures, null, null, null, "channel-1", 0);
    }
}
