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

import com.salesforce.marketingcloud.inboxfeature.InboxFeature
import com.salesforce.marketingcloud.inboxfeature.InboxMessageManager
import com.salesforce.marketingcloud.inboxfeature.WhenReadyListener
import com.salesforce.marketingcloud.sfmcsdk.components.events.Event
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.mockk.Called
import io.mockk.Runs
import io.mockk.every
import io.mockk.just
import io.mockk.mockk
import io.mockk.mockkObject
import io.mockk.unmockkAll
import io.mockk.verify
import org.junit.After
import org.junit.Before
import org.junit.Test

/**
 * Covers refresh-listener tracking across concurrent calls and engine detach.
 *
 * Android stubs return defaults (`unitTests.returnDefaultValues`), so
 * `Looper.myLooper() == Looper.getMainLooper()` holds and posted results run inline.
 */
class SfmcInboxPluginRefreshTest {
    private lateinit var plugin: SfmcInboxPlugin
    private lateinit var binding: FlutterPlugin.FlutterPluginBinding
    private lateinit var manager: InboxMessageManager

    /** Every listener handed to [InboxMessageManager.refreshInbox], in call order. */
    private val refreshListeners = mutableListOf<InboxMessageManager.InboxRefreshListener>()

    @Before
    fun setUp() {
        manager = mockk(relaxed = true)
        every { manager.refreshInbox(any()) } answers {
            refreshListeners.add(firstArg())
        }
        val feature = mockk<InboxFeature> {
            every { getInboxMessageManager() } returns manager
        }
        mockkObject(InboxFeature.Companion)
        every { InboxFeature.isReady() } returns true
        every { InboxFeature.isInitializing() } returns false
        every { InboxFeature.requestSdk(any<WhenReadyListener>()) } answers {
            firstArg<WhenReadyListener>().ready(feature)
        }
        every { InboxFeature.unregisterWhenReadyListener(any()) } just Runs

        binding = mockk {
            every { binaryMessenger } returns mockk<BinaryMessenger>(relaxed = true)
        }
        plugin = SfmcInboxPlugin()
        plugin.onAttachedToEngine(binding)
    }

    @After
    fun tearDown() {
        plugin.onDetachedFromEngine(binding)
        unmockkAll()
    }

    private fun refresh(): MethodChannel.Result {
        val result = mockk<MethodChannel.Result>(relaxed = true)
        plugin.onMethodCall(MethodCall("refreshInbox", null), result)
        return result
    }

    /** Makes the SDK refuse the next refresh synchronously, as it does while one is pending. */
    private fun refuseNextRefresh() {
        every { manager.refreshInbox(any()) } answers {
            val listener = firstArg<InboxMessageManager.InboxRefreshListener>()
            refreshListeners.add(listener)
            listener.onRefreshComplete(false, Event.Producer.INBOX_FEATURE_MODULE)
        }
    }

    @Test
    fun secondRefreshWhileFirstPending_completesFalse_andFirstSettlesOnce() {
        // GIVEN refresh A is pending in the SDK
        val first = refresh()

        // WHEN refresh B is refused because A has not answered yet
        refuseNextRefresh()
        val second = refresh()

        // THEN B completes false and is not joined onto A
        verify(exactly = 1) { second.success(false) }
        verify { first wasNot Called }

        // AND A settles once, on its first outcome
        val pending = refreshListeners.first()
        pending.onRefreshComplete(true, Event.Producer.MCE_MODULE)
        pending.onRefreshComplete(false, Event.Producer.MAM_MODULE)
        verify(exactly = 1) { first.success(true) }
        verify(exactly = 0) { first.success(false) }
    }

    @Test
    fun detachAfterRefusedRefresh_unregistersStillPendingListener() {
        // GIVEN refresh A is pending and refresh B was refused
        refresh()
        refuseNextRefresh()
        refresh()
        val (pending, refused) = refreshListeners

        // WHEN the engine detaches
        plugin.onDetachedFromEngine(binding)

        // THEN A's listener (the one the SDK still holds) is unregistered
        verify(exactly = 1) { manager.unregisterInboxRefreshListener(pending) }
        // AND B's listener, already dropped by the SDK, was pruned
        verify(exactly = 0) { manager.unregisterInboxRefreshListener(refused) }
    }

    @Test
    fun detachAfterProducerOutcome_unregistersOnlyLatestAcceptedRefresh() {
        // GIVEN refresh A was accepted and then replaced by accepted refresh B
        refresh()
        refresh()
        val (older, latest) = refreshListeners
        latest.onRefreshComplete(true, Event.Producer.MCE_MODULE)

        // WHEN the engine detaches
        plugin.onDetachedFromEngine(binding)

        // THEN only B is unregistered; A was pruned when B was accepted
        verify(exactly = 1) { manager.unregisterInboxRefreshListener(latest) }
        verify(exactly = 0) { manager.unregisterInboxRefreshListener(older) }
    }

    @Test
    fun outcomeAfterDetach_doesNotReply() {
        // GIVEN a refresh pending at detach
        val result = refresh()
        val pending = refreshListeners.single()
        plugin.onDetachedFromEngine(binding)

        // WHEN the SDK delivers its outcome late
        pending.onRefreshComplete(true, Event.Producer.MCE_MODULE)

        // THEN nothing is sent to the detached engine
        verify { result wasNot Called }
    }
}
