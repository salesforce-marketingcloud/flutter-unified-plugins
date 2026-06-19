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
package com.salesforce.marketingcloud.flutter.mam

import android.os.Handler
import android.os.Looper
import com.salesforce.marketingcloud.mobileappmessaging.MobileAppMessaging
import com.salesforce.marketingcloud.mobileappmessaging.registration.RegistrationManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class SfmcMamPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mamRegistrationStreamHandler = MamRegistrationStreamHandler(mainHandler)
    @Volatile private var registrationListener: RegistrationManager.RegistrationEventListener? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/mobileappmessaging")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/mam_events")
        eventChannel.setStreamHandler(mamRegistrationStreamHandler)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        synchronized(this) {
            registrationListener?.let { listener ->
                MobileAppMessaging.requestSdk { mam ->
                    mam.getRegistrationManager().unregisterForRegistrationEvents(listener)
                }
                registrationListener = null
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestMamSdk" -> handleRequestSdk(result)
            "getDeviceId" -> handleGetDeviceId(result)
            "enableAnalytics" -> handleEnableAnalytics(result)
            "disableAnalytics" -> handleDisableAnalytics(result)
            "isAnalyticsEnabled" -> handleIsAnalyticsEnabled(result)
            "setRegistrationCallback" -> handleSetRegistrationCallback(result)
            "unsetRegistrationCallback" -> handleUnsetRegistrationCallback(result)
            else -> result.notImplemented()
        }
    }

    // region SDK Init

    private fun handleRequestSdk(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mainHandler.post { result.success(null) } }
    }

    // endregion

    // region Device Identity

    private fun handleGetDeviceId(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            val deviceId = mam.getRegistrationManager().getDeviceId()
            mainHandler.post { result.success(deviceId) }
        }
    }

    // endregion

    // region Analytics

    private fun handleEnableAnalytics(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { it.getAnalyticsManager().enableAnalytics() }
        result.success(null)
    }

    private fun handleDisableAnalytics(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { it.getAnalyticsManager().disableAnalytics() }
        result.success(null)
    }

    private fun handleIsAnalyticsEnabled(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            val enabled = mam.getAnalyticsManager().areAnalyticsEnabled()
            mainHandler.post { result.success(enabled) }
        }
    }

    // endregion

    // region Registration

    private fun handleSetRegistrationCallback(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            // requestSdk callbacks may fire on concurrent threads, so the check-then-set must be
            // atomic. A bare @Volatile field isn't enough: two callers could both read null and
            // register a second listener, producing duplicate registration emissions.
            synchronized(this) {
                if (registrationListener == null) {
                    val listener = object : RegistrationManager.RegistrationEventListener {
                        override fun onRegistrationReceived(registration: JSONObject) {
                            mamRegistrationStreamHandler.send(jsonObjectToMap(registration))
                        }
                    }
                    registrationListener = listener
                    mam.getRegistrationManager().registerForRegistrationEvents(listener)
                }
            }
            mainHandler.post { result.success(null) }
        }
    }

    private fun jsonObjectToMap(json: JSONObject): Map<String, Any?> {
        val map = mutableMapOf<String, Any?>()
        val keys = json.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            val v = json.get(key)
            map[key] = when {
                v == JSONObject.NULL -> null
                v is JSONObject -> jsonObjectToMap(v)
                v is org.json.JSONArray -> jsonArrayToList(v)
                else -> v
            }
        }
        return map
    }

    private fun jsonArrayToList(arr: org.json.JSONArray): List<Any?> {
        return (0 until arr.length()).map { i ->
            val v = arr.get(i)
            when {
                v == JSONObject.NULL -> null
                v is JSONObject -> jsonObjectToMap(v)
                v is org.json.JSONArray -> jsonArrayToList(v)
                else -> v
            }
        }
    }

    private fun handleUnsetRegistrationCallback(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            synchronized(this) {
                registrationListener?.let { mam.getRegistrationManager().unregisterForRegistrationEvents(it) }
                registrationListener = null
            }
            mainHandler.post { result.success(null) }
        }
    }

    // endregion
}

class MamRegistrationStreamHandler(private val mainHandler: Handler) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }
    fun send(value: Any?) { mainHandler.post { sink?.success(value) } }
}
