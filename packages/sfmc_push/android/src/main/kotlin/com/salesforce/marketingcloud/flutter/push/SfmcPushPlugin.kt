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
package com.salesforce.marketingcloud.flutter.push

import android.os.Handler
import android.os.Looper
import com.salesforce.marketingcloud.pushfeature.PushFeature
import com.salesforce.marketingcloud.pushfeature.WhenReadyListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class SfmcPushPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private val mainHandler = Handler(Looper.getMainLooper())
    private val tokenStreamHandler = TokenStreamHandler(mainHandler)
    @Volatile private var tokenListenerRegistered = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/push")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/push_events")
        eventChannel.setStreamHandler(tokenStreamHandler)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestPushSdk" -> handleRequestSdk(result)
            "enablePush" -> handleEnablePush(result)
            "disablePush" -> handleDisablePush(result)
            "isPushEnabled" -> handleIsPushEnabled(result)
            "getPushToken" -> handleGetPushToken(result)
            else -> result.notImplemented()
        }
    }

    // region Push

    private fun handleRequestSdk(result: MethodChannel.Result) {
        PushFeature.requestSdk(WhenReadyListener { push ->
            // requestSdk callbacks may fire on concurrent threads, so the check-then-set must be
            // atomic. A bare @Volatile flag isn't enough: two callers could both read false and
            // register the token listener twice, producing duplicate token emissions.
            synchronized(this) {
                if (!tokenListenerRegistered) {
                    tokenListenerRegistered = true
                    push.getPushMessageManager().registerTokenRefreshListener { token ->
                        tokenStreamHandler.send(token)
                    }
                }
            }
            mainHandler.post { result.success(null) }
        })
    }

    private fun handleEnablePush(result: MethodChannel.Result) {
        PushFeature.requestSdk(WhenReadyListener {
            it.getPushMessageManager().enablePush()
            mainHandler.post { result.success(null) }
        })
    }

    private fun handleDisablePush(result: MethodChannel.Result) {
        PushFeature.requestSdk(WhenReadyListener {
            it.getPushMessageManager().disablePush()
            mainHandler.post { result.success(null) }
        })
    }

    private fun handleIsPushEnabled(result: MethodChannel.Result) {
        PushFeature.requestSdk(WhenReadyListener {
            val enabled = it.getPushMessageManager().isPushEnabled()
            mainHandler.post { result.success(enabled) }
        })
    }

    private fun handleGetPushToken(result: MethodChannel.Result) {
        PushFeature.requestSdk(WhenReadyListener {
            val token = it.getPushMessageManager().getPushToken()
            mainHandler.post { result.success(token) }
        })
    }

    // endregion
}

class TokenStreamHandler(private val mainHandler: Handler) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }
    fun send(value: Any?) { mainHandler.post { sink?.success(value) } }
}
