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
package com.salesforce.marketingcloud.flutter.iam

import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import com.salesforce.marketingcloud.inappmessaging.models.InAppMessage
import com.salesforce.marketingcloud.inappmessagingfeature.InAppMessageCloseAction
import com.salesforce.marketingcloud.inappmessagingfeature.InAppMessageManager
import com.salesforce.marketingcloud.inappmessagingfeature.InAppMessagingFeature
import com.salesforce.marketingcloud.inappmessagingfeature.WhenReadyListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class SfmcIamPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private val mainHandler = Handler(Looper.getMainLooper())
    private val eventStreamHandler = IamEventStreamHandler(mainHandler)

    // When the app registers a decision handler, shouldShowMessage can no longer
    // answer immediately — it must ask Dart. Since the callback is synchronous
    // and Dart replies asynchronously, we defer: return false now, ask Dart, and
    // re-show via showMessage if approved. approvedMessageIds records ids approved
    // for exactly one re-show so the re-show pass returns true once and does not
    // loop. decisionEnabled + approvedMessageIds are guarded by decisionLock so
    // shouldShowMessage's check-and-remove is atomic with a concurrent
    // handleSetDecisionEnabled clear.
    private val decisionLock = Any()
    private var decisionEnabled = false
    private val approvedMessageIds = mutableSetOf<String>()

    private val eventListener = object : InAppMessageManager.EventListener {
        override fun shouldShowMessage(message: InAppMessage): Boolean {
            eventStreamHandler.send("shouldShow", message)
            synchronized(decisionLock) {
                if (decisionEnabled) {
                    // Re-show pass for a message Dart already approved: allow once.
                    if (approvedMessageIds.remove(message.id)) return true
                    // First pass: defer and ask the app to decide.
                    askDartShouldShow(message)
                    return false
                }
            }
            // No decision handler registered: allow all messages by default.
            return true
        }

        override fun didShowMessage(message: InAppMessage) {
            eventStreamHandler.send("didShow", message)
        }

        override fun didCloseMessage(message: InAppMessage, action: InAppMessageCloseAction) {
            eventStreamHandler.send("didClose", message)
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/iam")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/iam_events")
        eventChannel.setStreamHandler(eventStreamHandler)

        // Register the lifecycle listener once, when the module becomes ready,
        // so shouldShow/didShow/didClose events flow over the event channel.
        // requestSdk only enqueues this callback (it does not force init), and
        // the SDK keeps a single listener slot, so a re-attach simply replaces.
        //
        // Note: This registration is async and may complete after Dart's
        // requestIamSdk() call. In practice, the SFMC SDK initialization
        // sequence ensures the listener is installed before any IAM events fire,
        // but early events (if the SDK is already initialized) could race.
        // This is acceptable because IAM events are idempotent and missing a
        // shouldShow event simply means the message displays with default rules.
        InAppMessagingFeature.requestSdk(WhenReadyListener { iam ->
            iam.getInAppMessageManager().setInAppMessageListener(eventListener)
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        // Reset decision state so a later add-to-app re-attach starts clean.
        // The SDK's eventListener outlives the engine, but the Dart decision
        // handler does not: on detach the Dart side tears down its method-call
        // handler without disabling decisions natively. If we left
        // decisionEnabled = true, every shouldShowMessage after re-attach would
        // defer to askDartShouldShow and invoke a handler Dart no longer has —
        // Flutter answers notImplemented(), which we swallow, silently
        // suppressing all messages until setInAppMessageDecisionHandler is
        // called again. Mirror handleSetDecisionEnabled(false) here.
        synchronized(decisionLock) {
            decisionEnabled = false
            approvedMessageIds.clear()
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestIamSdk" -> handleRequestSdk(result)
            "showInAppMessage" -> handleShowInAppMessage(call, result)
            "setInAppMessageDecisionEnabled" -> handleSetDecisionEnabled(call, result)
            "setInAppMessageFont" -> handleSetInAppMessageFont(call, result)
            "setStatusBarColor" -> handleSetStatusBarColor(call, result)
            else -> result.notImplemented()
        }
    }

    // region In-App Messaging

    private fun handleRequestSdk(result: MethodChannel.Result) {
        // The lifecycle listener is registered in onAttachedToEngine; here we
        // just await module readiness and report completion back to Dart.
        InAppMessagingFeature.requestSdk(WhenReadyListener {
            mainHandler.post { result.success(null) }
        })
    }

    private fun handleShowInAppMessage(call: MethodCall, result: MethodChannel.Result) {
        val messageId = call.argument<String>("id")
        if (messageId == null) {
            result.error("INVALID_ARGS", "id is required", null)
            return
        }
        InAppMessagingFeature.requestSdk(WhenReadyListener { iam ->
            iam.getInAppMessageManager().showMessage(messageId)
        })
        result.success(null)
    }

    private fun handleSetDecisionEnabled(call: MethodCall, result: MethodChannel.Result) {
        val enabled = call.argument<Boolean>("enabled") ?: false
        synchronized(decisionLock) {
            decisionEnabled = enabled
            if (!enabled) approvedMessageIds.clear()
        }
        result.success(null)
    }

    // Asks Dart whether the message should be shown. The full message is sent
    // so the app can decide on more than the id. On approval, marks the id for
    // a one-time re-show and asks the SDK to present it again.
    private fun askDartShouldShow(message: InAppMessage) {
        val messageId = message.id
        val payload = serializeMessage(message)
        mainHandler.post {
            channel.invokeMethod(
                "onShouldShowInAppMessage",
                payload,
                object : MethodChannel.Result {
                    override fun success(value: Any?) {
                        if (value != true) return
                        val shouldReshow = synchronized(decisionLock) {
                            // Re-check under lock so a concurrent clear can't
                            // leave a stale id in approvedMessageIds.
                            if (decisionEnabled) {
                                approvedMessageIds.add(messageId)
                                true
                            } else false
                        }
                        if (!shouldReshow) return
                        InAppMessagingFeature.requestSdk(WhenReadyListener { iam ->
                            iam.getInAppMessageManager().showMessage(messageId)
                        })
                    }

                    // On error or missing handler, leave the message suppressed
                    // (it stays on device and can still be shown explicitly).
                    override fun error(code: String, message: String?, details: Any?) {}
                    override fun notImplemented() {}
                }
            )
        }
    }

    private fun handleSetInAppMessageFont(call: MethodCall, result: MethodChannel.Result) {
        val fontName = call.argument<String>("fontName")
        val typeface = if (fontName != null) Typeface.create(fontName, Typeface.NORMAL) else null
        InAppMessagingFeature.requestSdk(WhenReadyListener { iam ->
            iam.getInAppMessageManager().setTypeface(typeface)
        })
        result.success(null)
    }

    private fun handleSetStatusBarColor(call: MethodCall, result: MethodChannel.Result) {
        val color = call.argument<Number>("color")
        if (color == null) {
            result.error("INVALID_ARGS", "color is required", null)
            return
        }
        InAppMessagingFeature.requestSdk(WhenReadyListener { iam ->
            iam.getInAppMessageManager().setStatusBarColor(color.toInt())
        })
        result.success(null)
    }

    // endregion

    companion object {
        // Flattens the native InAppMessage into the cross-platform map consumed
        // by the Dart InAppMessage model. Only the fields the Dart layer reads
        // are included; everything is null-safe so partially-populated messages
        // serialize cleanly. Dates are sent as epoch millis (UTC).
        internal fun serializeMessage(message: InAppMessage): Map<String, Any?> {
            return mapOf(
                "id" to message.id,
                "type" to message.type.name,
                "title" to message.title?.text,
                "body" to message.body?.text,
                "media" to message.media?.let {
                    mapOf(
                        "url" to it.url,
                        "altText" to it.altText,
                        "aspectRatio" to it.aspectRatio
                    )
                },
                "backgroundColor" to message.backgroundColor,
                "windowColor" to message.windowColor,
                "startDateUtc" to message.startDateUtc?.time,
                "endDateUtc" to message.endDateUtc?.time,
                "buttons" to message.buttons.orEmpty().map { button ->
                    mapOf(
                        "id" to button.id,
                        "index" to button.index,
                        "text" to button.text,
                        "action" to button.action,
                        "backgroundColor" to button.backgroundColor
                    )
                }
            )
        }
    }
}

// Delivers IAM lifecycle events to the Dart event channel. The SDK invokes
// listener callbacks from a background thread, but Flutter's EventChannel
// requires sink.success(...) to run on the main thread — mainHandler.post
// hops the payload onto the main looper before dispatching.
class IamEventStreamHandler(private val mainHandler: Handler) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }

    fun send(type: String, message: InAppMessage) {
        val payload = SfmcIamPlugin.serializeMessage(message)
        mainHandler.post { sink?.success(mapOf("type" to type, "message" to payload)) }
    }
}
