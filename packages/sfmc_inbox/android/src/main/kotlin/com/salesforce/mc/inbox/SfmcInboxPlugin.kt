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

import android.os.Handler
import android.os.Looper
import android.util.Log
import com.salesforce.marketingcloud.inboxfeature.*
import com.salesforce.marketingcloud.inboxmodels.*
import com.salesforce.marketingcloud.sfmcsdk.components.events.Event
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/**
 * Flutter plugin exposing the Inbox feature SDK to Dart.
 *
 * Mirrors the React Native `SFMCInboxModule` threading and lifecycle model:
 * - Every call goes through [InboxFeature.requestSdk], so calls made while the
 *   feature is still initializing wait for it instead of failing.
 * - If the feature is neither ready nor initializing (not configured), calls fail
 *   with `E_INBOX_UNAVAILABLE` instead of hanging.
 * - [InboxMessageManager] query methods are `@WorkerThread` and run on [worker].
 * - Mutations and tracking queue work on SDK-internal threads.
 * - Every [MethodChannel.Result] and event-sink call is posted to the main thread.
 */
class SfmcInboxPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "SfmcInboxPlugin"

        private const val E_INBOX_INIT_FAILED = "E_INBOX_INIT_FAILED"
        private const val E_INBOX_UNAVAILABLE = "E_INBOX_UNAVAILABLE"
        private const val E_INBOX_ERROR = "E_INBOX_ERROR"
        private const val INVALID_ARGS = "INVALID_ARGS"
        private const val INITIALIZATION_POLL_MILLIS = 100L

        private const val INTERACTION_CTA = "cta"
        private const val INTERACTION_BUTTON = "button"
    }

    private lateinit var channel: MethodChannel
    private lateinit var responseEventChannel: EventChannel
    private lateinit var refreshEventChannel: EventChannel
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var responseSink: EventChannel.EventSink? = null

    @Volatile
    private var refreshSink: EventChannel.EventSink? = null

    /** Single-thread worker for `@WorkerThread` InboxMessageManager reads. Shut down on detach. */
    private val worker: ExecutorService = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "SfmcInboxPlugin-worker").apply { isDaemon = true }
    }

    private val detached = AtomicBoolean(false)

    /** Readiness callbacks have no native failure notification, so monitor pending requests. */
    private val initializationMonitor = Executors.newSingleThreadScheduledExecutor { runnable ->
        Thread(runnable, "SfmcInboxPlugin-initialization").apply { isDaemon = true }
    }
    private val pendingReadyRequests = ConcurrentHashMap.newKeySet<ReadyRequest>()

    /** Last manager handed out by InboxFeature. Used to unregister listeners on detach. */
    @Volatile
    private var inboxManager: InboxMessageManager? = null

    /** Guards [refreshCalls] and [responseListener]. */
    private val listenerLock = Any()

    /**
     * Refresh calls whose listener the SDK may still hold, oldest first. Every one is
     * unregistered on detach. A single slot is not enough: a refused call would
     * overwrite a still-pending one, so the pending listener would stay registered and
     * keep this plugin (and its Result) alive after detach. The SDK keeps at most one
     * listener (its latest accepted refresh) and ignores unregister calls for any other,
     * so tracking extra calls is harmless. See [RefreshCall.onOutcome] for pruning.
     */
    private val refreshCalls = ArrayList<RefreshCall>()
    private var responseListener: InboxMessageManager.InboxResponseListener? = null

    // ---------------------------------------------------------------------
    // FlutterPlugin
    // ---------------------------------------------------------------------

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/inbox")
        channel.setMethodCallHandler(this)
        responseEventChannel = EventChannel(binding.binaryMessenger, "sfmc/inbox_events")
        responseEventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                responseSink = events
            }

            override fun onCancel(arguments: Any?) {
                responseSink = null
            }
        })
        refreshEventChannel = EventChannel(binding.binaryMessenger, "sfmc/inbox_refresh_events")
        refreshEventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                refreshSink = events
            }

            override fun onCancel(arguments: Any?) {
                refreshSink = null
            }
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        responseEventChannel.setStreamHandler(null)
        refreshEventChannel.setStreamHandler(null)
        responseSink = null
        refreshSink = null
        detached.set(true)

        pendingReadyRequests.toList().forEach { it.cancelForDetach() }
        initializationMonitor.shutdown()

        val (refreshes, response) = synchronized(listenerLock) {
            val pair = refreshCalls.toList() to responseListener
            refreshCalls.clear()
            responseListener = null
            pair
        }
        val manager = inboxManager
        inboxManager = null
        if (manager != null) {
            for (refresh in refreshes) {
                unregisterRefreshListener(manager, refresh)
            }
            try {
                response?.let { manager.unregisterInboxResponseListener(it) }
            } catch (t: Throwable) {
                Log.w(TAG, "Failed to unregister InboxResponseListener", t)
            }
        }

        // shutdown(), not shutdownNow(): never interrupt an in-flight SDK DB read.
        // Queued tasks still drain; their results are dropped once detached.
        worker.shutdown()
    }

    // ---------------------------------------------------------------------
    // MethodCallHandler
    // ---------------------------------------------------------------------

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestInboxSdk" -> requestInboxSdk(result)
            "refreshInbox" -> refreshInbox(result)
            "getAllMessages" -> queryMessages(result) { it.getMessages() }
            "getUnreadMessages" -> queryMessages(result) { it.getUnreadMessages() }
            "getReadMessages" -> queryMessages(result) { it.getReadMessages() }
            "getDeletedMessages" -> queryMessages(result) { it.getDeletedMessages() }
            "getMessageCount" -> queryCount(result) { it.getMessageCount() }
            "getUnreadMessageCount" -> queryCount(result) { it.getUnreadMessageCount() }
            "getReadMessageCount" -> queryCount(result) { it.getReadMessageCount() }
            "getDeletedMessageCount" -> queryCount(result) { it.getDeletedMessageCount() }
            "markMessageRead" -> markMessageRead(call, result)
            "markMessageDeleted" -> markMessageDeleted(call, result)
            "markAllMessagesRead" -> runOnManager(result) { it.markAllMessagesRead() }
            "markAllMessagesDeleted" -> runOnManager(result) { it.markAllMessagesDeleted() }
            "trackInboxMessageOpened" -> trackMessageOpened(call, result)
            "trackMessageInteraction" -> trackMessageInteraction(call, result)
            "registerInboxResponseListener" -> registerInboxResponseListener(result)
            "unregisterInboxResponseListener" -> unregisterInboxResponseListener(result)
            "setInboxEnabled" -> setInboxEnabled(call, result)
            "isInboxEnabled" -> isInboxEnabled(result)
            else -> result.notImplemented()
        }
    }

    // ---------------------------------------------------------------------
    // Entry point
    // ---------------------------------------------------------------------

    /**
     * Completes once InboxFeature is ready and usable. Fails with
     * `E_INBOX_INIT_FAILED` when the delivered feature reports a FAILED or
     * unusable initialization status, or has been torn down. Fails with
     * `E_INBOX_UNAVAILABLE` when the Inbox feature module is not configured.
     *
     * A pending request fails if initialization ends without a ready callback.
     * No initialization timeout is imposed. A later call can retry after failure.
     */
    private fun requestInboxSdk(result: MethodChannel.Result) {
        withFeature(result) { feature ->
            val status = feature.getInitializationStatus()
            val failure = initializationFailure(feature, status)
            if (failure == null &&
                status?.status == InboxFeatureInitializationStatus.Status.COMPLETED_WITH_DEGRADED_FUNCTIONALITY
            ) {
                Log.w(TAG, "InboxFeature initialized with degraded functionality: ${status?.initializedComponents}")
            }
            postToMain {
                if (failure != null) {
                    result.error(E_INBOX_INIT_FAILED, failure, null)
                } else {
                    result.success(null)
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // Refresh
    // ---------------------------------------------------------------------

    /**
     * Completes with `successful` from the FIRST `onRefreshComplete`. Every
     * callback, one per server (MCE / MAM), or a single (false, INBOX) on
     * refusal, is also emitted on the `sfmc/inbox_refresh_events` channel.
     *
     * Calls are not coalesced. Each call is forwarded to the SDK with its own
     * listener, matching native behavior: a refresh requested while another is
     * pending is refused by the SDK with (false, INBOX), so that caller
     * completes with `false`. The SDK has no timeout.
     *
     * Every call the SDK may still hold is tracked in [refreshCalls], so detach
     * unregisters all of them. A call still pending at detach never replies.
     */
    private fun refreshInbox(result: MethodChannel.Result) {
        withManager(result) { manager ->
            val call = RefreshCall(result)
            // Track before handing to the SDK: a refusal may call back synchronously.
            synchronized(listenerLock) { refreshCalls.add(call) }
            manager.refreshInbox(call.listener)
            // Detach may have drained the list between withFeature's check and add().
            if (detached.get() && synchronized(listenerLock) { refreshCalls.remove(call) }) {
                unregisterRefreshListener(manager, call)
            }
        }
    }

    private fun unregisterRefreshListener(manager: InboxMessageManager, call: RefreshCall) {
        try {
            manager.unregisterInboxRefreshListener(call.listener)
        } catch (t: Throwable) {
            Log.w(TAG, "Failed to unregister InboxRefreshListener", t)
        }
    }

    /** One refreshInbox invocation. Completes [result] once, on the first outcome, unless detached. */
    private inner class RefreshCall(private val result: MethodChannel.Result) {
        private val settled = AtomicBoolean(false)

        val listener = InboxMessageManager.InboxRefreshListener { successful, source ->
            if (detached.get()) return@InboxRefreshListener
            onOutcome(source)
            emitRefresh(successful, source)
            if (settled.compareAndSet(false, true)) {
                postToMain { if (!detached.get()) result.success(successful) }
            }
        }

        /**
         * Prunes [refreshCalls] so it stays small:
         * - An `INBOX_FEATURE_MODULE` outcome means the SDK refused or dropped this call
         *   and no longer holds its listener, so this call is removed.
         * - A producer outcome means the SDK accepted this call. Accepting it replaced
         *   every older call, so those older calls are removed. This call stays: later
         *   producers (for example MAM after MCE) still report to its listener.
         */
        private fun onOutcome(source: Event.Producer) {
            synchronized(listenerLock) {
                val index = refreshCalls.indexOf(this)
                if (index < 0) return
                if (source == Event.Producer.INBOX_FEATURE_MODULE) {
                    refreshCalls.removeAt(index)
                } else {
                    refreshCalls.subList(0, index).clear()
                }
            }
        }
    }

    private fun emitRefresh(successful: Boolean, source: Event.Producer) {
        val payload = mapOf(
            "success" to successful,
            "source" to InboxMessageSerializer.sourceNameFromProducer(source),
        )
        postToMain { refreshSink?.success(payload) }
    }

    // ---------------------------------------------------------------------
    // Queries (@WorkerThread -> worker)
    // ---------------------------------------------------------------------

    private fun queryMessages(result: MethodChannel.Result, query: (InboxMessageManager) -> List<InboxMessage>) {
        resolveFromWorker(result, query, InboxMessageSerializer::messagesToList)
    }

    private fun queryCount(result: MethodChannel.Result, query: (InboxMessageManager) -> Int) {
        resolveFromWorker(result, query) { count -> count }
    }

    // ---------------------------------------------------------------------
    // Read / delete (not @WorkerThread; the SDK queues the work itself)
    // ---------------------------------------------------------------------

    private fun markMessageRead(call: MethodCall, result: MethodChannel.Result) {
        val id = requireArg<String>(call, "id", result) ?: return
        runOnManager(result) { it.setMessageRead(id) }
    }

    private fun markMessageDeleted(call: MethodCall, result: MethodChannel.Result) {
        val id = requireArg<String>(call, "id", result) ?: return
        runOnManager(result) { it.deleteMessage(id) }
    }

    // ---------------------------------------------------------------------
    // Analytics
    // ---------------------------------------------------------------------

    /** Records an open analytic. This does NOT mark the message read. */
    private fun trackMessageOpened(call: MethodCall, result: MethodChannel.Result) {
        val id = requireArg<String>(call, "id", result) ?: return
        withNativeMessage(id, "trackInboxMessageOpened", result) { manager, nativeMessage ->
            manager.trackMessageOpenEvent(nativeMessage)
        }
    }

    /**
     * `interaction` is `{ type: "cta" | "button", buttonId?: String }`.
     * `buttonId` is required for `"button"`. For `"cta"` the SDK replaces the id
     * with the message id.
     */
    private fun trackMessageInteraction(call: MethodCall, result: MethodChannel.Result) {
        val id = requireArg<String>(call, "id", result) ?: return
        val interaction = requireArg<Map<String, Any?>>(call, "interaction", result) ?: return
        val buttonId = interaction["buttonId"] as? String
        val type = when (interaction["type"] as? String) {
            INTERACTION_CTA -> InboxInteractionType.CTA
            INTERACTION_BUTTON -> {
                if (buttonId.isNullOrEmpty()) {
                    result.error(INVALID_ARGS, "buttonId is required for button interaction", null)
                    return
                }
                InboxInteractionType.BUTTON
            }
            else -> {
                result.error(INVALID_ARGS, "interaction type must be 'cta' or 'button'", null)
                return
            }
        }
        val nativeInteraction = InboxMessageInteraction(type, buttonId)
        withNativeMessage(id, "trackMessageInteraction", result) { manager, nativeMessage ->
            manager.trackMessageInteractionEvent(nativeMessage, nativeInteraction)
        }
    }

    // ---------------------------------------------------------------------
    // Response listener
    // ---------------------------------------------------------------------

    /** Registers a single response listener. Repeated calls are no-ops until unregistered. */
    private fun registerInboxResponseListener(result: MethodChannel.Result) {
        withManager(result) { manager ->
            val listener = synchronized(listenerLock) {
                if (responseListener != null) {
                    null
                } else {
                    WeakInboxResponseListener(this).also { responseListener = it }
                }
            }
            if (listener == null) {
                Log.d(TAG, "registerInboxResponseListener: already registered")
            } else {
                try {
                    manager.registerInboxResponseListener(listener)
                } catch (t: Throwable) {
                    // Roll back so a later call can retry instead of short-circuiting.
                    synchronized(listenerLock) {
                        if (responseListener === listener) responseListener = null
                    }
                    throw t
                }
            }
            postToMain { result.success(null) }
        }
    }

    private fun unregisterInboxResponseListener(result: MethodChannel.Result) {
        withManager(result) { manager ->
            val listener = synchronized(listenerLock) {
                val current = responseListener
                responseListener = null
                current
            }
            listener?.let { manager.unregisterInboxResponseListener(it) }
            postToMain { result.success(null) }
        }
    }

    /**
     * Emits the SDK batch on the `sfmc/inbox_events` channel as delivered,
     * matching iOS. The batch holds one producer's messages (it may be partial
     * or empty); call `getAllMessages()` for the merged inbox.
     */
    internal fun handleInboxMessagesChanged(messages: List<InboxMessage>, source: Event.Producer) {
        if (detached.get()) return
        val payload = mapOf(
            "messages" to InboxMessageSerializer.messagesToList(messages),
            "source" to InboxMessageSerializer.sourceNameFromProducer(source),
        )
        postToMain { responseSink?.success(payload) }
    }

    /**
     * Holds the plugin weakly so a skipped detach does not pin the plugin
     * (and its engine) inside the SDK's listener list.
     */
    private class WeakInboxResponseListener(
        plugin: SfmcInboxPlugin,
    ) : InboxMessageManager.InboxResponseListener {
        private val pluginRef = WeakReference(plugin)

        override fun onInboxMessagesChanged(messages: List<InboxMessage>, source: Event.Producer) {
            pluginRef.get()?.handleInboxMessagesChanged(messages, source)
        }
    }

    // ---------------------------------------------------------------------
    // Enable state
    // ---------------------------------------------------------------------

    private fun setInboxEnabled(call: MethodCall, result: MethodChannel.Result) {
        val enabled = requireArg<Boolean>(call, "enabled", result) ?: return
        runOnManager(result) { manager ->
            if (enabled) manager.enableInbox() else manager.disableInbox()
        }
    }

    private fun isInboxEnabled(result: MethodChannel.Result) {
        withManager(result) { manager ->
            val enabled = manager.isInboxEnabled()
            postToMain { result.success(enabled) }
        }
    }

    // ---------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------

    /**
     * Requests InboxFeature and runs [onReady] on the thread that delivers the
     * ready callback. Throwables fail [result]. When the plugin is detached,
     * [result] fails with `E_INBOX_UNAVAILABLE`.
     *
     * If InboxFeature is neither ready nor initializing, fails immediately with
     * `E_INBOX_UNAVAILABLE` — this means the Inbox feature was not configured.
     */
    private fun withFeature(result: MethodChannel.Result, onReady: (InboxFeature) -> Unit) {
        if (detached.get()) {
            fail(result, E_INBOX_UNAVAILABLE, "SfmcInboxPlugin has been detached")
            return
        }
        if (!InboxFeature.isReady() && !InboxFeature.isInitializing()) {
            Log.w(TAG, "InboxFeature is not configured; failing call")
            fail(result, E_INBOX_UNAVAILABLE, "Inbox feature is not available")
            return
        }
        ReadyRequest(result, onReady).start()
    }

    /**
     * Completes readiness exactly once, even when native silently drops the callback
     * after failed initialization. This object never keeps a Flutter Result or an
     * operation alive after readiness, failure, or engine detach.
     */
    private inner class ReadyRequest(
        result: MethodChannel.Result,
        onReady: (InboxFeature) -> Unit,
    ) : WhenReadyListener {
        private val finished = AtomicBoolean(false)
        private val check = AtomicReference<ScheduledFuture<*>?>(null)
        private var result: MethodChannel.Result? = result
        private var operation: ((InboxFeature) -> Unit)? = onReady

        fun start() {
            pendingReadyRequests.add(this)
            if (detached.get()) {
                cancelForDetach()
                return
            }
            try {
                val scheduled = initializationMonitor.scheduleWithFixedDelay(
                    { checkInitialization() },
                    INITIALIZATION_POLL_MILLIS,
                    INITIALIZATION_POLL_MILLIS,
                    TimeUnit.MILLISECONDS,
                )
                check.set(scheduled)
                if (finished.get()) scheduled.cancel(false)
                if (!finished.get()) {
                    InboxFeature.requestSdk(this)
                    // Failure/detach can race the native registration itself.
                    if (finished.get()) unregister()
                }
            } catch (t: Throwable) {
                reject(E_INBOX_ERROR, t.message ?: "Could not request InboxFeature")
            }
        }

        private fun checkInitialization() {
            if (finished.get()) return
            try {
                when {
                    detached.get() -> cancelForDetach()
                    !InboxFeature.isReady() && !InboxFeature.isInitializing() ->
                        reject(E_INBOX_INIT_FAILED, "Inbox initialization failed or was torn down before becoming ready")
                }
            } catch (t: Throwable) {
                reject(E_INBOX_ERROR, t.message ?: "Could not check Inbox initialization")
            }
        }

        private fun unregister() {
            try {
                InboxFeature.unregisterWhenReadyListener(this)
            } catch (t: Throwable) {
                Log.w(TAG, "Failed to unregister pending WhenReadyListener", t)
            }
        }

        private fun claim(): Pair<MethodChannel.Result, (InboxFeature) -> Unit>? {
            if (!finished.compareAndSet(false, true)) return null
            pendingReadyRequests.remove(this)
            check.getAndSet(null)?.cancel(false)
            val completion = requireNotNull(result) to requireNotNull(operation)
            result = null
            operation = null
            unregister()
            return completion
        }

        override fun ready(inboxFeature: InboxFeature) {
            val (reply, action) = claim() ?: return
            if (detached.get()) {
                fail(reply, E_INBOX_UNAVAILABLE, "SfmcInboxPlugin has been detached")
                return
            }
            try {
                action(inboxFeature)
            } catch (t: Throwable) {
                Log.e(TAG, "Inbox call failed", t)
                fail(reply, E_INBOX_ERROR, t.message)
            }
        }

        private fun reject(code: String, message: String?) {
            val (reply, _) = claim() ?: return
            fail(reply, code, message)
        }

        fun cancelForDetach() {
            reject(E_INBOX_UNAVAILABLE, "SfmcInboxPlugin has been detached")
        }
    }

    private fun withManager(result: MethodChannel.Result, action: (InboxMessageManager) -> Unit) {
        withFeature(result) { feature ->
            val manager = feature.getInboxMessageManager()
            inboxManager = manager
            action(manager)
        }
    }

    /** Runs a non-`@WorkerThread` [action] once the manager is ready, then completes [result]. */
    private fun runOnManager(result: MethodChannel.Result, action: (InboxMessageManager) -> Unit) {
        withManager(result) { manager ->
            action(manager)
            postToMain { result.success(null) }
        }
    }

    /** Runs a `@WorkerThread` [query] on [worker] and completes [result] on the main thread. */
    private fun <T> resolveFromWorker(
        result: MethodChannel.Result,
        query: (InboxMessageManager) -> T,
        toDart: (T) -> Any?,
    ) {
        withManager(result) { manager ->
            submitToWorker(result) {
                val value = toDart(query(manager))
                postToMain { result.success(value) }
            }
        }
    }

    /** Finds the native message by [id] in `getMessages()` on [worker], then runs [action] there. */
    private fun withNativeMessage(
        id: String,
        caller: String,
        result: MethodChannel.Result,
        action: (InboxMessageManager, InboxMessage) -> Unit,
    ) {
        withManager(result) { manager ->
            submitToWorker(result) {
                val nativeMessage = manager.getMessages().firstOrNull { it.id == id }
                if (nativeMessage == null) {
                    Log.w(TAG, "$caller: no active, non-deleted inbox message with id '$id'; skipping")
                } else {
                    action(manager, nativeMessage)
                }
                postToMain { result.success(null) }
            }
        }
    }

    private fun submitToWorker(result: MethodChannel.Result?, task: () -> Unit) {
        try {
            worker.execute {
                try {
                    task()
                } catch (t: Throwable) {
                    Log.e(TAG, "Inbox worker task failed", t)
                    result?.let { fail(it, E_INBOX_ERROR, t.message) }
                }
            }
        } catch (e: RejectedExecutionException) {
            Log.w(TAG, "Inbox worker is shut down; dropping task", e)
            result?.let { fail(it, E_INBOX_UNAVAILABLE, "SfmcInboxPlugin has been detached") }
        }
    }

    private fun initializationFailure(
        feature: InboxFeature,
        status: InboxFeatureInitializationStatus?,
    ): String? = when {
        status == null || feature.isTornDown() ->
            "InboxFeature has been torn down and needs re-initialization"
        status.status == InboxFeatureInitializationStatus.Status.FAILED ->
            "InboxFeature initialization failed: ${status.unrecoverableException?.message ?: "unknown error"}"
        !status.isUsable ->
            "InboxFeature initialized but is not usable (status=${status.status.name})"
        else -> null
    }

    private inline fun <reified T> requireArg(call: MethodCall, key: String, result: MethodChannel.Result): T? {
        val value = call.argument<Any?>(key)
        if (value !is T) {
            result.error(INVALID_ARGS, "$key is required", null)
            return null
        }
        return value
    }

    private fun fail(result: MethodChannel.Result, code: String, message: String?) {
        postToMain { result.error(code, message, null) }
    }

    private fun postToMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) block() else mainHandler.post(block)
    }
}
