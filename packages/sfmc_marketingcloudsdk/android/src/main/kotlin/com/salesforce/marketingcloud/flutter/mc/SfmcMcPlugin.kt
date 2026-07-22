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

import android.os.Handler
import android.os.Looper
import com.salesforce.marketingcloud.MarketingCloudSdk
import com.salesforce.marketingcloud.MCLogListener
import com.salesforce.marketingcloud.registration.Registration
import com.salesforce.marketingcloud.registration.RegistrationManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class SfmcMcPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private val mainHandler = Handler(Looper.getMainLooper())
    private val registrationStreamHandler = RegistrationStreamHandler(mainHandler)
    @Volatile private var registrationListener: RegistrationManager.RegistrationEventListener? = null
    @Volatile private var inboxResponseListener: com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxResponseListener? = null
    @Volatile private var flutterTagAdded = false

    companion object {
        /** Returned when a required method-call argument is missing. */
        private const val INVALID_ARGS = "INVALID_ARGS"

        /** Returned when a geofence (location) region-manager call throws. */
        private const val LOCATION_ERROR = "LOCATION_ERROR"

        /** Returned when a proximity (beacon) region-manager call throws. */
        private const val PROXIMITY_ERROR = "PROXIMITY_ERROR"
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/marketingcloudsdk")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/mc_events")
        eventChannel.setStreamHandler(registrationStreamHandler)
        addFlutterTag()
    }

    /**
     * Tags this device as a Flutter integration exactly once. requestSdk callbacks can fire
     * on concurrent threads, so the check-then-set is synchronized to avoid two callers both
     * issuing an edit().commit() and causing repeated registration churn.
     */
    private fun addFlutterTag() {
        MarketingCloudSdk.requestSdk { sdk ->
            synchronized(this) {
                if (!flutterTagAdded) {
                    flutterTagAdded = true
                    sdk.getRegistrationManager().edit().addTag("Flutter").commit()
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        synchronized(this) {
            registrationListener?.let { listener ->
                MarketingCloudSdk.requestSdk { sdk ->
                    sdk.getRegistrationManager().unregisterForRegistrationEvents(listener)
                }
                registrationListener = null
            }
            inboxResponseListener?.let { listener ->
                MarketingCloudSdk.requestSdk { sdk ->
                    sdk.getInboxMessageManager().unregisterInboxResponseListener(listener)
                }
                inboxResponseListener = null
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestMcSdk" -> handleRequestSdk(result)

            // Inbox
            "refreshInbox" -> handleRefreshInbox(result)
            "getAllMessages" -> handleGetAllMessages(result)
            "getUnreadMessages" -> handleGetUnreadMessages(result)
            "getReadMessages" -> handleGetReadMessages(result)
            "getDeletedMessages" -> handleGetDeletedMessages(result)
            "getMessageCount" -> handleGetMessageCount(result)
            "getUnreadMessageCount" -> handleGetUnreadMessageCount(result)
            "getReadMessageCount" -> handleGetReadMessageCount(result)
            "getDeletedMessageCount" -> handleGetDeletedMessageCount(result)
            "markMessageRead" -> handleMarkMessageRead(call, result)
            "markMessageDeleted", "deleteMessage" -> handleMarkMessageDeleted(call, result)
            "markAllMessagesRead" -> handleMarkAllMessagesRead(result)
            "markAllMessagesDeleted", "deleteAllMessages" -> handleMarkAllMessagesDeleted(result)
            "trackInboxMessageOpened" -> handleTrackInboxMessageOpened(call, result)

            // Tags
            "addTag" -> handleAddTag(call, result)
            "addTags" -> handleAddTags(call, result)
            "removeTag" -> handleRemoveTag(call, result)
            "removeTags" -> handleRemoveTags(call, result)
            "getTags" -> handleGetTags(result)

            // Attributes & Identity
            // getAttributes/getContactKey are owned by sfmc_core (unified
            // identity); the Dart deprecated wrappers delegate there.
            "getDeviceId" -> handleGetDeviceId(result)
            "setSignedString" -> handleSetSignedString(call, result)
            "getSignedString" -> handleGetSignedString(result)

            // PI Analytics
            "enablePiAnalytics" -> handleEnablePiAnalytics(result)
            "disablePiAnalytics" -> handleDisablePiAnalytics(result)
            "isPiAnalyticsEnabled" -> handleIsPiAnalyticsEnabled(result)

            // Analytics
            "enableAnalytics" -> handleEnableAnalytics(result)
            "disableAnalytics" -> handleDisableAnalytics(result)
            "isAnalyticsEnabled" -> handleIsAnalyticsEnabled(result)

            // Logging
            "enableLogging" -> handleEnableLogging(result)
            "disableLogging" -> handleDisableLogging(result)

            // Registration
            "setRegistrationCallback" -> handleSetRegistrationCallback(result)
            "unsetRegistrationCallback" -> handleUnsetRegistrationCallback(result)

            // Inbox Response Listener
            "registerInboxResponseListener" -> handleRegisterInboxResponseListener(result)
            "unregisterInboxResponseListener" -> handleUnregisterInboxResponseListener(result)

            // Location
            "enableLocation" -> handleEnableLocation(result)
            "disableLocation" -> handleDisableLocation(result)
            "isLocationEnabled" -> handleIsLocationEnabled(result)
            "startWatchingLocation" -> result.success(null)
            "stopWatchingLocation" -> result.success(null)
            "isWatchingLocation" -> result.success(false)
            "getLastKnownLocation" -> result.success(null)

            // Proximity
            "enableProximityMessaging" -> handleEnableProximityMessaging(result)
            "disableProximityMessaging" -> handleDisableProximityMessaging(result)
            "isProximityMessagingEnabled" -> handleIsProximityMessagingEnabled(result)

            else -> result.notImplemented()
        }
    }

    private inline fun <reified T> requireArg(call: MethodCall, key: String, result: MethodChannel.Result): T? {
        val value = call.argument<T>(key)
        if (value == null) {
            result.error(INVALID_ARGS, "$key is required", null)
        }
        return value
    }

    // region SDK Init

    private fun handleRequestSdk(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk {
            mainHandler.post { result.success(null) }
        }
    }

    // endregion

    // region Inbox

    private fun handleRefreshInbox(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().refreshInbox(object : com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxRefreshListener {
                override fun onRefreshComplete(successful: Boolean) {
                    mainHandler.post { result.success(successful) }
                }
            })
        }
    }

    private fun handleGetAllMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val messages = InboxUtils.messagesToList(sdk.getInboxMessageManager().getMessages())
            mainHandler.post { result.success(messages) }
        }
    }

    private fun handleGetUnreadMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val messages = InboxUtils.messagesToList(sdk.getInboxMessageManager().getUnreadMessages())
            mainHandler.post { result.success(messages) }
        }
    }

    private fun handleGetReadMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val messages = InboxUtils.messagesToList(sdk.getInboxMessageManager().getReadMessages())
            mainHandler.post { result.success(messages) }
        }
    }

    private fun handleGetDeletedMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val messages = InboxUtils.messagesToList(sdk.getInboxMessageManager().getDeletedMessages())
            mainHandler.post { result.success(messages) }
        }
    }

    private fun handleGetMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val count = sdk.getInboxMessageManager().getMessageCount()
            mainHandler.post { result.success(count) }
        }
    }

    private fun handleGetUnreadMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val count = sdk.getInboxMessageManager().getUnreadMessageCount()
            mainHandler.post { result.success(count) }
        }
    }

    private fun handleGetReadMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val count = sdk.getInboxMessageManager().getReadMessageCount()
            mainHandler.post { result.success(count) }
        }
    }

    private fun handleGetDeletedMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val count = sdk.getInboxMessageManager().getDeletedMessageCount()
            mainHandler.post { result.success(count) }
        }
    }

    private fun handleMarkMessageRead(call: MethodCall, result: MethodChannel.Result) {
        val messageId = requireArg<String>(call, "id", result) ?: return
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().setMessageRead(messageId)
        }
        result.success(null)
    }

    private fun handleMarkMessageDeleted(call: MethodCall, result: MethodChannel.Result) {
        val messageId = requireArg<String>(call, "id", result) ?: return
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().deleteMessage(messageId)
        }
        result.success(null)
    }

    private fun handleMarkAllMessagesRead(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().markAllMessagesRead()
        }
        result.success(null)
    }

    private fun handleMarkAllMessagesDeleted(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().markAllMessagesDeleted()
        }
        result.success(null)
    }

    private fun handleTrackInboxMessageOpened(call: MethodCall, result: MethodChannel.Result) {
        val messageId = requireArg<String>(call, "id", result) ?: return
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().getMessages()
                .firstOrNull { it.id == messageId }
                ?.let { sdk.getAnalyticsManager().trackInboxOpenEvent(it) }
        }
        result.success(null)
    }

    // endregion

    // region Tags

    private fun handleAddTag(call: MethodCall, result: MethodChannel.Result) {
        val tag = requireArg<String>(call, "tag", result) ?: return
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().addTag(tag).commit() }
        result.success(null)
    }

    private fun handleAddTags(call: MethodCall, result: MethodChannel.Result) {
        val tags = requireArg<List<String>>(call, "tags", result) ?: return
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().addTags(tags.toSet()).commit() }
        result.success(null)
    }

    private fun handleRemoveTag(call: MethodCall, result: MethodChannel.Result) {
        val tag = requireArg<String>(call, "tag", result) ?: return
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().removeTag(tag).commit() }
        result.success(null)
    }

    private fun handleRemoveTags(call: MethodCall, result: MethodChannel.Result) {
        val tags = requireArg<List<String>>(call, "tags", result) ?: return
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().removeTags(tags.toSet()).commit() }
        result.success(null)
    }

    private fun handleGetTags(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val tags = sdk.getRegistrationManager().getTags().toList()
            mainHandler.post { result.success(tags) }
        }
    }

    // endregion

    // region Attributes & Identity

    private fun handleGetDeviceId(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val deviceId = sdk.getRegistrationManager().getDeviceId()
            mainHandler.post { result.success(deviceId) }
        }
    }

    private fun handleSetSignedString(call: MethodCall, result: MethodChannel.Result) {
        val signedString = call.argument<String?>("signedString")
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getRegistrationManager().edit().setSignedString(signedString).commit()
        }
        result.success(null)
    }

    private fun handleGetSignedString(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val signedString = sdk.getRegistrationManager().getSignedString()
            mainHandler.post { result.success(signedString) }
        }
    }

    // endregion

    // region PI Analytics

    private fun handleEnablePiAnalytics(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { it.getAnalyticsManager().enablePiAnalytics() }
        result.success(null)
    }

    private fun handleDisablePiAnalytics(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { it.getAnalyticsManager().disablePiAnalytics() }
        result.success(null)
    }

    private fun handleIsPiAnalyticsEnabled(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val enabled = sdk.getAnalyticsManager().arePiAnalyticsEnabled()
            mainHandler.post { result.success(enabled) }
        }
    }

    // endregion

    // region Analytics

    private fun handleEnableAnalytics(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { it.getAnalyticsManager().enableAnalytics() }
        result.success(null)
    }

    private fun handleDisableAnalytics(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { it.getAnalyticsManager().disableAnalytics() }
        result.success(null)
    }

    private fun handleIsAnalyticsEnabled(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val enabled = sdk.getAnalyticsManager().areAnalyticsEnabled()
            mainHandler.post { result.success(enabled) }
        }
    }

    // endregion

    // region Logging

    private fun handleEnableLogging(result: MethodChannel.Result) {
        MarketingCloudSdk.setLogLevel(MCLogListener.VERBOSE)
        MarketingCloudSdk.setLogListener(MCLogListener.AndroidLogListener())
        result.success(null)
    }

    private fun handleDisableLogging(result: MethodChannel.Result) {
        MarketingCloudSdk.setLogListener(null)
        result.success(null)
    }

    // endregion

    // region Registration

    private fun handleSetRegistrationCallback(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            // requestSdk callbacks may fire on concurrent threads, so the check-then-set must be
            // atomic. A bare @Volatile field isn't enough: two callers could both read null and
            // register a second listener, producing duplicate registration emissions.
            synchronized(this) {
                if (registrationListener == null) {
                    val listener = object : RegistrationManager.RegistrationEventListener {
                        override fun onRegistrationReceived(registration: Registration) {
                            registrationStreamHandler.send(mapOf(
                                "deviceId" to registration.deviceId,
                                "systemToken" to registration.systemToken,
                                "contactKey" to registration.contactKey,
                                "pushEnabled" to registration.pushEnabled,
                                "tags" to registration.tags.toList(),
                                "attributes" to registration.attributes
                            ))
                        }
                    }
                    registrationListener = listener
                    sdk.getRegistrationManager().registerForRegistrationEvents(listener)
                }
            }
            mainHandler.post { result.success(null) }
        }
    }

    private fun handleUnsetRegistrationCallback(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            synchronized(this) {
                registrationListener?.let { sdk.getRegistrationManager().unregisterForRegistrationEvents(it) }
                registrationListener = null
            }
            mainHandler.post { result.success(null) }
        }
    }

    // endregion

    // region Inbox Response Listener

    private fun handleRegisterInboxResponseListener(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            // See handleSetRegistrationCallback: synchronize the check-then-set so concurrent
            // requestSdk callbacks can't register a duplicate inbox listener.
            synchronized(this) {
                if (inboxResponseListener == null) {
                    val listener = object : com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxResponseListener {
                        override fun onInboxMessagesChanged(messages: MutableList<com.salesforce.marketingcloud.messages.inbox.InboxMessage>) {
                            val data = InboxUtils.messagesToList(messages)
                            mainHandler.post { channel.invokeMethod("onInboxMessagesChanged", data) }
                        }
                    }
                    inboxResponseListener = listener
                    sdk.getInboxMessageManager().registerInboxResponseListener(listener)
                }
            }
            mainHandler.post { result.success(null) }
        }
    }

    private fun handleUnregisterInboxResponseListener(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            synchronized(this) {
                inboxResponseListener?.let {
                    sdk.getInboxMessageManager().unregisterInboxResponseListener(it)
                }
                inboxResponseListener = null
            }
            mainHandler.post { result.success(null) }
        }
    }

    // endregion

    // region Location
    // Android drives geofence messaging through RegionMessageManager. iOS-only
    // watch APIs are handled inline in onMethodCall as no-ops; getLastKnownLocation
    // resolves null.

    private fun handleEnableLocation(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            // getRegionMessageManager()/enableGeofenceMessaging() can throw when
            // geofencing is unconfigured (e.g. Google Play Services or AltBeacon
            // missing). Without this guard the callback would unwind before
            // result.success and the Dart Future would hang with no error.
            try {
                sdk.getRegionMessageManager().enableGeofenceMessaging()
                mainHandler.post { result.success(null) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(LOCATION_ERROR, "Failed to enable geofence messaging: ${t.message}", null)
                }
            }
        }
    }

    private fun handleDisableLocation(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            try {
                sdk.getRegionMessageManager().disableGeofenceMessaging()
                mainHandler.post { result.success(null) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(LOCATION_ERROR, "Failed to disable geofence messaging: ${t.message}", null)
                }
            }
        }
    }

    private fun handleIsLocationEnabled(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            try {
                val enabled = sdk.getRegionMessageManager().isGeofenceMessagingEnabled()
                mainHandler.post { result.success(enabled) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(LOCATION_ERROR, "Failed to read geofence messaging state: ${t.message}", null)
                }
            }
        }
    }

    // endregion

    // region Proximity

    private fun handleEnableProximityMessaging(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            // See handleEnableLocation: guard the manager call so a throw (e.g.
            // AltBeacon/Play Services unconfigured) rejects the Dart Future
            // instead of leaving it hanging.
            try {
                sdk.getRegionMessageManager().enableProximityMessaging()
                mainHandler.post { result.success(null) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(PROXIMITY_ERROR, "Failed to enable proximity messaging: ${t.message}", null)
                }
            }
        }
    }

    private fun handleDisableProximityMessaging(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            try {
                sdk.getRegionMessageManager().disableProximityMessaging()
                mainHandler.post { result.success(null) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(PROXIMITY_ERROR, "Failed to disable proximity messaging: ${t.message}", null)
                }
            }
        }
    }

    private fun handleIsProximityMessagingEnabled(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            try {
                val enabled = sdk.getRegionMessageManager().isProximityMessagingEnabled()
                mainHandler.post { result.success(enabled) }
            } catch (t: Throwable) {
                mainHandler.post {
                    result.error(PROXIMITY_ERROR, "Failed to read proximity messaging state: ${t.message}", null)
                }
            }
        }
    }

    // endregion
}

class RegistrationStreamHandler(private val mainHandler: Handler) : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }
    fun send(value: Any?) { mainHandler.post { sink?.success(value) } }
}
