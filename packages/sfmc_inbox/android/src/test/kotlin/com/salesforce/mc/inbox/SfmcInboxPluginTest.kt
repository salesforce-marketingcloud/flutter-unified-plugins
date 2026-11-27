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
import com.salesforce.marketingcloud.inboxfeature.InboxFeatureInitializationStatus
import com.salesforce.marketingcloud.inboxfeature.InboxMessageManager
import com.salesforce.marketingcloud.inboxfeature.WhenReadyListener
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
import io.mockk.slot
import io.mockk.unmockkAll
import io.mockk.verify
import org.junit.After
import org.junit.Assert.assertNotSame
import org.junit.Before
import org.junit.Test
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Exercises the current plugin through native SDK callbacks, without production
 * injection hooks. Like SfmcInboxPluginRefreshTest, these tests use Android stub
 * defaults; they verify worker dispatch, not Android main-looper delivery.
 */
class SfmcInboxPluginTest {
    private lateinit var plugin: SfmcInboxPlugin
    private lateinit var binding: FlutterPlugin.FlutterPluginBinding
    private lateinit var manager: InboxMessageManager
    private lateinit var feature: InboxFeature
    private var detached = false

    @Before
    fun setUp() {
        manager = mockk(relaxed = true)
        feature = mockk {
            every { getInboxMessageManager() } returns manager
            every { getInitializationStatus() } returns InboxFeatureInitializationStatus.success()
            every { isTornDown() } returns false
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
        if (!detached) plugin.onDetachedFromEngine(binding)
        unmockkAll()
    }

    private fun call(method: String): MethodChannel.Result {
        val result = mockk<MethodChannel.Result>(relaxed = true)
        plugin.onMethodCall(MethodCall(method, null), result)
        return result
    }

    private fun detach() {
        plugin.onDetachedFromEngine(binding)
        detached = true
    }

    @Test
    fun givenInboxRead_whenCalled_thenDatabaseWorkRunsOnWorker() {
        val caller = Thread.currentThread()
        every { manager.getMessageCount() } answers {
            assertNotSame(caller, Thread.currentThread())
            7
        }
        val result = call("getMessageCount")
        verify(timeout = 5000, exactly = 1) { result.success(7) }
    }

    @Test
    fun givenUnconfiguredModule_whenRequested_thenReturnsUnavailable() {
        every { InboxFeature.isReady() } returns false
        val result = call("requestInboxSdk")
        verify(exactly = 1) { result.error("E_INBOX_UNAVAILABLE", any(), null) }
        verify(exactly = 0) { InboxFeature.requestSdk(any<WhenReadyListener>()) }
    }

    @Test
    fun givenInitializationInProgress_whenReady_thenRequestCompletes() {
        val listener = slot<WhenReadyListener>()
        every { InboxFeature.isReady() } returns false
        every { InboxFeature.isInitializing() } returns true
        every { InboxFeature.requestSdk(capture(listener)) } just Runs
        val result = call("requestInboxSdk")
        verify { result wasNot Called }
        listener.captured.ready(feature)
        verify(exactly = 1) { result.success(null) }
    }

    @Test
    fun givenPendingInitialization_whenDetached_thenQueuedReadyListenerIsRemoved() {
        val listener = slot<WhenReadyListener>()
        every { InboxFeature.isReady() } returns false
        every { InboxFeature.isInitializing() } returns true
        every { InboxFeature.requestSdk(capture(listener)) } just Runs
        val result = call("requestInboxSdk")
        detach()
        verify(exactly = 1) { InboxFeature.unregisterWhenReadyListener(listener.captured) }
        verify(exactly = 1) { result.error("E_INBOX_UNAVAILABLE", any(), null) }
        listener.captured.ready(feature)
        verify(exactly = 1) { result.error(any(), any(), any()) }
        verify(exactly = 0) { result.success(any()) }
    }

    @Test
    fun givenPendingInitialization_whenNativeFailsWithoutCallback_thenFutureFailsOnce() {
        val initializing = AtomicBoolean(true)
        val listener = slot<WhenReadyListener>()
        every { InboxFeature.isReady() } returns false
        every { InboxFeature.isInitializing() } answers { initializing.get() }
        every { InboxFeature.requestSdk(capture(listener)) } just Runs
        val result = call("requestInboxSdk")
        verify { result wasNot Called }

        // Native failure clears its callback queue without ever invoking ready().
        initializing.set(false)
        verify(timeout = 5000, exactly = 1) {
            result.error("E_INBOX_INIT_FAILED", any(), null)
        }
        verify(exactly = 1) { InboxFeature.unregisterWhenReadyListener(listener.captured) }

        // A delayed SDK callback must not run the original operation or reply again.
        listener.captured.ready(feature)
        verify(exactly = 1) { result.error(any(), any(), any()) }
        verify(exactly = 0) { result.success(any()) }
    }

    @Test
    fun givenPendingRequests_whenInitializationFails_thenEveryCallerReceivesFailure() {
        val initializing = AtomicBoolean(true)
        every { InboxFeature.isReady() } returns false
        every { InboxFeature.isInitializing() } answers { initializing.get() }
        every { InboxFeature.requestSdk(any<WhenReadyListener>()) } just Runs
        val initResult = call("requestInboxSdk")
        val countResult = call("getMessageCount")

        initializing.set(false)
        verify(timeout = 5000, exactly = 1) { initResult.error("E_INBOX_INIT_FAILED", any(), null) }
        verify(timeout = 5000, exactly = 1) { countResult.error("E_INBOX_INIT_FAILED", any(), null) }
        verify(exactly = 0) { manager.getMessageCount() }
    }

    @Test
    fun givenDroppedReadinessCallback_whenRetriedAfterRecovery_thenNewRequestSucceeds() {
        val initializing = AtomicBoolean(true)
        every { InboxFeature.isReady() } returns false
        every { InboxFeature.isInitializing() } answers { initializing.get() }
        every { InboxFeature.requestSdk(any<WhenReadyListener>()) } just Runs
        val failed = call("requestInboxSdk")
        initializing.set(false)
        verify(timeout = 5000, exactly = 1) { failed.error("E_INBOX_INIT_FAILED", any(), null) }

        every { InboxFeature.isReady() } returns true
        every { InboxFeature.requestSdk(any<WhenReadyListener>()) } answers {
            firstArg<WhenReadyListener>().ready(feature)
        }
        val retried = call("requestInboxSdk")
        verify(exactly = 1) { retried.success(null) }
        verify(exactly = 0) { retried.error(any(), any(), any()) }
    }

    @Test
    fun givenFailedInitialization_whenCallbackArrives_thenReturnsInitFailure() {
        every { feature.getInitializationStatus() } returns InboxFeatureInitializationStatus.failed()
        val result = call("requestInboxSdk")
        verify(exactly = 1) { result.error("E_INBOX_INIT_FAILED", any(), null) }
    }

    @Test
    fun givenTornDownFeature_whenRequested_thenReturnsInitFailure() {
        every { feature.isTornDown() } returns true
        val result = call("requestInboxSdk")
        verify(exactly = 1) { result.error("E_INBOX_INIT_FAILED", any(), null) }
    }

    @Test
    fun givenFailedListenerRegistration_whenRetried_thenNativeRegistrationIsRetried() {
        var attempts = 0
        every { manager.registerInboxResponseListener(any()) } answers {
            if (attempts++ == 0) throw IllegalStateException("not ready")
        }
        val failed = call("registerInboxResponseListener")
        verify(exactly = 1) { failed.error("E_INBOX_ERROR", any(), null) }
        val retried = call("registerInboxResponseListener")
        verify(exactly = 1) { retried.success(null) }
        verify(exactly = 2) { manager.registerInboxResponseListener(any()) }
    }

    @Test
    fun givenRegisteredResponseListener_whenDetached_thenOriginalManagerUnregistersIt() {
        val listener = slot<InboxMessageManager.InboxResponseListener>()
        every { manager.registerInboxResponseListener(capture(listener)) } just Runs
        val result = call("registerInboxResponseListener")
        verify(exactly = 1) { result.success(null) }
        detach()
        verify(exactly = 1) { manager.unregisterInboxResponseListener(listener.captured) }
    }
}
