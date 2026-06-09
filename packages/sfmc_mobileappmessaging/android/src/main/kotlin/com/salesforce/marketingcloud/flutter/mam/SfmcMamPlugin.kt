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
    private val mamRegistrationStreamHandler = MamRegistrationStreamHandler()
    private var registrationListener: RegistrationManager.RegistrationEventListener? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/mobileappmessaging")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/mam_events")
        eventChannel.setStreamHandler(mamRegistrationStreamHandler)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        registrationListener?.let { listener ->
            MobileAppMessaging.requestSdk { mam ->
                mam.getRegistrationManager().unregisterForRegistrationEvents(listener)
            }
            registrationListener = null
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
        MobileAppMessaging.requestSdk { result.success(null) }
    }

    // endregion

    // region Device Identity

    private fun handleGetDeviceId(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            result.success(mam.getRegistrationManager().getDeviceId())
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
            result.success(mam.getAnalyticsManager().areAnalyticsEnabled())
        }
    }

    // endregion

    // region Registration

    private fun handleSetRegistrationCallback(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            val listener = object : RegistrationManager.RegistrationEventListener {
                override fun onRegistrationReceived(registration: JSONObject) {
                    mamRegistrationStreamHandler.send(registration.toString())
                }
            }
            registrationListener = listener
            mam.getRegistrationManager().registerForRegistrationEvents(listener)
            result.success(null)
        }
    }

    private fun handleUnsetRegistrationCallback(result: MethodChannel.Result) {
        MobileAppMessaging.requestSdk { mam ->
            registrationListener?.let { mam.getRegistrationManager().unregisterForRegistrationEvents(it) }
            registrationListener = null
            result.success(null)
        }
    }

    // endregion
}

class MamRegistrationStreamHandler : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }
    fun send(value: Any?) { sink?.success(value) }
}
