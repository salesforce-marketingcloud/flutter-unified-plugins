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
    private val registrationStreamHandler = RegistrationStreamHandler()
    private var registrationListener: RegistrationManager.RegistrationEventListener? = null
    private var inboxResponseListener: com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxResponseListener? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "sfmc/marketingcloudsdk")
        channel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "sfmc/mc_events")
        eventChannel.setStreamHandler(registrationStreamHandler)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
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
            "getAttributes" -> handleGetAttributes(result)
            "getDeviceId" -> handleGetDeviceId(result)
            "getContactKey" -> handleGetContactKey(result)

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

            else -> result.notImplemented()
        }
    }

    // region SDK Init

    private fun handleRequestSdk(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getRegistrationManager().edit().addTag("Flutter").commit()
            result.success(null)
        }
    }

    // endregion

    // region Inbox

    private fun handleRefreshInbox(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().refreshInbox(object : com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxRefreshListener {
                override fun onRefreshComplete(successful: Boolean) {
                    result.success(successful)
                }
            })
        }
    }

    private fun handleGetAllMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(InboxUtils.messagesToList(sdk.getInboxMessageManager().getMessages()))
        }
    }

    private fun handleGetUnreadMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(InboxUtils.messagesToList(sdk.getInboxMessageManager().getUnreadMessages()))
        }
    }

    private fun handleGetReadMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(InboxUtils.messagesToList(sdk.getInboxMessageManager().getReadMessages()))
        }
    }

    private fun handleGetDeletedMessages(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(InboxUtils.messagesToList(sdk.getInboxMessageManager().getDeletedMessages()))
        }
    }

    private fun handleGetMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getInboxMessageManager().getMessageCount())
        }
    }

    private fun handleGetUnreadMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getInboxMessageManager().getUnreadMessageCount())
        }
    }

    private fun handleGetReadMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getInboxMessageManager().getReadMessageCount())
        }
    }

    private fun handleGetDeletedMessageCount(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getInboxMessageManager().getDeletedMessageCount())
        }
    }

    private fun handleMarkMessageRead(call: MethodCall, result: MethodChannel.Result) {
        val messageId = call.argument<String>("id")!!
        MarketingCloudSdk.requestSdk { sdk ->
            sdk.getInboxMessageManager().setMessageRead(messageId)
        }
        result.success(null)
    }

    private fun handleMarkMessageDeleted(call: MethodCall, result: MethodChannel.Result) {
        val messageId = call.argument<String>("id")!!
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
        val messageId = call.argument<String>("id")!!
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
        val tag = call.argument<String>("tag")!!
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().addTag(tag).commit() }
        result.success(null)
    }

    private fun handleAddTags(call: MethodCall, result: MethodChannel.Result) {
        val tags = call.argument<List<String>>("tags")!!.toSet()
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().addTags(tags).commit() }
        result.success(null)
    }

    private fun handleRemoveTag(call: MethodCall, result: MethodChannel.Result) {
        val tag = call.argument<String>("tag")!!
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().removeTag(tag).commit() }
        result.success(null)
    }

    private fun handleRemoveTags(call: MethodCall, result: MethodChannel.Result) {
        val tags = call.argument<List<String>>("tags")!!.toSet()
        MarketingCloudSdk.requestSdk { it.getRegistrationManager().edit().removeTags(tags).commit() }
        result.success(null)
    }

    private fun handleGetTags(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getRegistrationManager().getTags().toList())
        }
    }

    // endregion

    // region Attributes & Identity

    private fun handleGetAttributes(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getRegistrationManager().getAttributes().toMap())
        }
    }

    private fun handleGetDeviceId(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getRegistrationManager().getDeviceId())
        }
    }

    private fun handleGetContactKey(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            result.success(sdk.getRegistrationManager().getContactKey())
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
            result.success(sdk.getAnalyticsManager().arePiAnalyticsEnabled())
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
            result.success(sdk.getAnalyticsManager().areAnalyticsEnabled())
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
            result.success(null)
        }
    }

    private fun handleUnsetRegistrationCallback(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            registrationListener?.let { sdk.getRegistrationManager().unregisterForRegistrationEvents(it) }
            registrationListener = null
            result.success(null)
        }
    }

    // endregion

    // region Inbox Response Listener

    private fun handleRegisterInboxResponseListener(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            val listener = object : com.salesforce.marketingcloud.messages.inbox.InboxMessageManager.InboxResponseListener {
                override fun onInboxMessagesChanged(messages: MutableList<com.salesforce.marketingcloud.messages.inbox.InboxMessage>) {
                    channel.invokeMethod("onInboxMessagesChanged", InboxUtils.messagesToList(messages))
                }
            }
            inboxResponseListener = listener
            sdk.getInboxMessageManager().registerInboxResponseListener(listener)
            result.success(null)
        }
    }

    private fun handleUnregisterInboxResponseListener(result: MethodChannel.Result) {
        MarketingCloudSdk.requestSdk { sdk ->
            inboxResponseListener?.let {
                sdk.getInboxMessageManager().unregisterInboxResponseListener(it)
            }
            inboxResponseListener = null
            result.success(null)
        }
    }

    // endregion
}

class RegistrationStreamHandler : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }
    fun send(value: Any?) { sink?.success(value) }
}
