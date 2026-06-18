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
package com.salesforce.marketingcloud.flutter.core

import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Handler
import android.os.Looper
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdk
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdkReadyListener
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogLevel
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogListener.AndroidLogger
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class SfmcCorePlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private val mainHandler = Handler(Looper.getMainLooper())
    private var appContext: Context? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "sfmc/sfmc_core")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        appContext = null
    }

    /**
     * Whether the *host app* is a debuggable (non-release) build. We check the host's
     * `FLAG_DEBUGGABLE` rather than this library's `BuildConfig.DEBUG`, because an AAR's
     * BuildConfig reflects the library build variant, not the consuming app's.
     */
    private fun isDebuggableBuild(): Boolean {
        val flags = appContext?.applicationInfo?.flags ?: return false
        return (flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestSfmcSdk" -> SFMCSdk.requestSdk(SFMCSdkReadyListener { mainHandler.post { result.success(null) } })

            // Identity
            "setProfileId" -> handleSetProfileId(call, result)
            "getProfileId" -> handleGetProfileId(result)
            "setAttribute" -> handleSetAttribute(call, result)
            "clearAttribute" -> handleClearAttribute(call, result)
            "setAttributes" -> handleSetAttributes(call, result)
            "getAttributes" -> handleGetAttributes(result)
            "clearAllAttributes" -> handleClearAllAttributes(result)
            "getPartyIdentificationName" -> handleGetPartyIdentificationName(result)
            "setPartyIdentificationName" -> handleSetPartyIdentificationName(call, result)
            "getPartyIdentificationNumber" -> handleGetPartyIdentificationNumber(result)
            "setPartyIdentificationNumber" -> handleSetPartyIdentificationNumber(call, result)
            "getPartyIdentificationType" -> handleGetPartyIdentificationType(result)
            "setPartyIdentificationType" -> handleSetPartyIdentificationType(call, result)

            // Events
            "track" -> handleTrack(call, result)
            "sendImmediate" -> handleSendImmediate(call, result)
            "flush" -> { SFMCSdk.flush(); result.success(null) }

            // Logging & State
            "setLogging" -> handleSetLogging(call, result)
            "getSdkState" -> handleGetSdkState(result)

            else -> result.notImplemented()
        }
    }

    // region Identity

    private inline fun <reified T> requireArg(call: MethodCall, key: String, result: MethodChannel.Result): T? {
        val value = call.argument<T>(key)
        if (value == null) {
            result.error("INVALID_ARGS", "$key is required", null)
        }
        return value
    }

    private fun handleSetProfileId(call: MethodCall, result: MethodChannel.Result) {
        val profileId = requireArg<String>(call, "profileId", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { this.profileId = profileId }
        })
        result.success(null)
    }

    private fun handleGetProfileId(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            mainHandler.post { result.success(sdk.identity.profileId) }
        })
    }

    private fun handleSetAttribute(call: MethodCall, result: MethodChannel.Result) {
        val key = requireArg<String>(call, "key", result) ?: return
        val value = requireArg<String>(call, "value", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { attributes[key] = value }
        })
        result.success(null)
    }

    private fun handleClearAttribute(call: MethodCall, result: MethodChannel.Result) {
        val key = requireArg<String>(call, "key", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { attributes.clear(key) }
        })
        result.success(null)
    }

    private fun handleSetAttributes(call: MethodCall, result: MethodChannel.Result) {
        val attrs = requireArg<Map<String, String>>(call, "attributes", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { attributes.putAll(attrs) }
        })
        result.success(null)
    }

    private fun handleGetAttributes(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            val attrs = sdk.identity.attributes.toMap()
            mainHandler.post { result.success(attrs) }
        })
    }

    private fun handleClearAllAttributes(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { attributes.clearAll() }
        })
        result.success(null)
    }

    private fun handleGetPartyIdentificationName(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            mainHandler.post { result.success(sdk.identity.partyIdentificationName) }
        })
    }

    private fun handleSetPartyIdentificationName(call: MethodCall, result: MethodChannel.Result) {
        val name = requireArg<String>(call, "name", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { this.partyIdentificationName = name }
        })
        result.success(null)
    }

    private fun handleGetPartyIdentificationNumber(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            mainHandler.post { result.success(sdk.identity.partyIdentificationNumber) }
        })
    }

    private fun handleSetPartyIdentificationNumber(call: MethodCall, result: MethodChannel.Result) {
        val number = requireArg<String>(call, "number", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { this.partyIdentificationNumber = number }
        })
        result.success(null)
    }

    private fun handleGetPartyIdentificationType(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            mainHandler.post { result.success(sdk.identity.partyIdentificationType) }
        })
    }

    private fun handleSetPartyIdentificationType(call: MethodCall, result: MethodChannel.Result) {
        val type = requireArg<String>(call, "type", result) ?: return
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            sdk.identity.edit { this.partyIdentificationType = type }
        })
        result.success(null)
    }

    // endregion

    // region Events

    private fun handleTrack(call: MethodCall, result: MethodChannel.Result) {
        val event = requireArg<Map<String, Any>>(call, "event", result) ?: return
        val parsed = EventUtility.toEvent(event)
        if (parsed == null) {
            // Don't silently drop a malformed event behind result.success — the Dart caller
            // would never learn the track was a no-op. Surface it as an error instead.
            result.error("INVALID_EVENT", "Could not parse event payload into a tracked Event", null)
            return
        }
        SFMCSdk.track(parsed)
        result.success(null)
    }

    private fun handleSendImmediate(call: MethodCall, result: MethodChannel.Result) {
        val event = requireArg<Map<String, Any>>(call, "event", result) ?: return
        val parsed = EventUtility.toEvent(event)
        if (parsed == null) {
            result.error("INVALID_EVENT", "Could not parse event payload into a tracked Event", null)
            return
        }
        SFMCSdk.sendImmediate(parsed)
        result.success(null)
    }

    // endregion

    // region Logging & State

    private fun handleSetLogging(call: MethodCall, result: MethodChannel.Result) {
        val level = requireArg<String>(call, "level", result) ?: return
        val requested = when (level.uppercase()) {
            "DEBUG" -> LogLevel.DEBUG
            "WARN" -> LogLevel.WARN
            "ERROR" -> LogLevel.ERROR
            "NONE" -> LogLevel.NONE
            else -> LogLevel.WARN
        }
        // DEBUG-level SDK logging can emit access tokens, device identifiers, and
        // request/response bodies to logcat, which is readable via ADB or by apps with
        // READ_LOGS. Only honor DEBUG on debuggable (non-release) host builds; in release
        // cap it to WARN so production apps can't be coerced into leaking secrets.
        val logLevel = if (requested == LogLevel.DEBUG && !isDebuggableBuild()) {
            LogLevel.WARN
        } else {
            requested
        }
        SFMCSdk.setLogging(logLevel, if (logLevel == LogLevel.NONE) null else AndroidLogger())
        result.success(null)
    }

    private fun handleGetSdkState(result: MethodChannel.Result) {
        SFMCSdk.requestSdk(SFMCSdkReadyListener { sdk ->
            val state = jsonObjectToMap(sdk.getSdkState())
            mainHandler.post { result.success(state) }
        })
    }

    // endregion

    // region JSON helpers

    private fun jsonObjectToMap(json: org.json.JSONObject): Map<String, Any?> {
        val map = mutableMapOf<String, Any?>()
        val keys = json.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            map[key] = toCodecSafe(json.get(key))
        }
        return map
    }

    private fun jsonArrayToList(arr: org.json.JSONArray): List<Any?> {
        return (0 until arr.length()).map { i -> toCodecSafe(arr.get(i)) }
    }

    /**
     * Normalize an arbitrary value pulled out of `JSONObject`/`JSONArray` into a type
     * Flutter's `StandardMessageCodec` can serialize.
     *
     * The SFMC SDK's `getSdkState()` puts live concurrent primitives (e.g.
     * `AtomicBoolean`) directly into its JSON state, so a naive passthrough crashes
     * the platform channel with `Unsupported value: ... of type AtomicBoolean`.
     */
    private fun toCodecSafe(v: Any?): Any? = when (v) {
        null, org.json.JSONObject.NULL -> null
        is org.json.JSONObject -> jsonObjectToMap(v)
        is org.json.JSONArray -> jsonArrayToList(v)
        is java.util.concurrent.atomic.AtomicBoolean -> v.get()
        is java.util.concurrent.atomic.AtomicInteger -> v.get()
        is java.util.concurrent.atomic.AtomicLong -> v.get()
        is java.util.concurrent.atomic.AtomicReference<*> -> toCodecSafe(v.get())
        is Boolean, is Number, is String -> v
        is Map<*, *> -> v.entries.associate { (k, vv) -> k.toString() to toCodecSafe(vv) }
        is Iterable<*> -> v.map { toCodecSafe(it) }
        is Array<*> -> v.map { toCodecSafe(it) }
        else -> v.toString()
    }

    // endregion
}
