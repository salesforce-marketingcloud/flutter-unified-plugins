package com.sfmcexample

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager as AndroidNotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.net.toUri
import java.util.Random
import com.salesforce.marketingcloud.MarketingCloudConfig
import com.salesforce.marketingcloud.UrlHandler
import com.salesforce.marketingcloud.mobileappmessaging.MobileAppMessagingConfig
import com.salesforce.marketingcloud.pushfeature.config.PushFeatureConfig
import com.salesforce.marketingcloud.inboxfeature.config.InboxFeatureConfig
import com.salesforce.marketingcloud.inappmessagingfeature.config.InAppMessagingFeatureConfig
import com.salesforce.marketingcloud.proximity.ProximityNotificationCustomizationOptions
import com.salesforce.marketingcloud.pushfeature.notifications.NotificationCustomizationOptions
import com.salesforce.marketingcloud.pushfeature.notifications.NotificationManager
import com.salesforce.marketingcloud.pushmodels.NotificationMessage
import com.salesforce.marketingcloud.pushmodels.NotificationMessage.Type as MessageType
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdk
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdkModuleConfig
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogLevel
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogListener

class MainApplication : Application() {

    override fun onCreate() {
        super.onCreate()

        // Surface SFMC SDK init / push / IAM / network activity in logcat for debug builds.
        // Silent init failures (wrong app ID, missing access token, FirebaseApp not initialised)
        // are very hard to diagnose without this. LogListener.AndroidLogger is an open class —
        // instantiate with `()`. Release builds keep logging off so production users never see
        // SDK chatter.
        if (BuildConfig.DEBUG) {
            SFMCSdk.setLogging(LogLevel.DEBUG, LogListener.AndroidLogger())
        }

        initializeSFMCSdk()
    }

    private fun initializeSFMCSdk() {
        SFMCSdk.configure(this, SFMCSdkModuleConfig.build {
            engagementModuleConfig = MarketingCloudConfig.builder()
                .setApplicationId(BuildConfig.MC_APP_ID)
                .setAccessToken(BuildConfig.MC_ACCESS_TOKEN)
                .setMarketingCloudServerUrl(BuildConfig.MC_SERVER_URL)
                .setMid(BuildConfig.MC_MID)
                // Location messaging must be armed at config time — the runtime
                // MarketingCloudSdk.enableLocation() / enableProximityMessaging()
                // toggles only take effect if the feature was configured here.
                // Without setProximityEnabled(true) the SDK logs: "Proximity
                // messaging configuration is not passed while configuring the SDK.
                // Messaging will not be enabled."
                .setGeofencingEnabled(true)
                .setProximityEnabled(true)
                // Notification shown when a proximity (beacon) message fires. The
                // single-arg create() reuses the SDK's default notification channel.
                .setProximityNotificationOptions(
                    ProximityNotificationCustomizationOptions.create(
                        android.R.drawable.ic_dialog_info,
                    ),
                )
                .build(this@MainApplication)

            mamModuleConfig = MobileAppMessagingConfig.builder()
                .moduleApplicationId(BuildConfig.MAM_APP_ID)
                .tenantId(BuildConfig.MAM_TENANT_ID)
                .accessToken(BuildConfig.MAM_ACCESS_TOKEN)
                .endpointUrl(BuildConfig.MAM_ENDPOINT_URL)
                .analyticsEnabled(true)
                .build()

            // PushFeatureConfig.Builder() and InAppMessagingFeatureConfig.Builder() constructors
            // are INTERNAL — must use the static builder() factory. Writing .Builder() would
            // fail with: "Cannot access 'constructor(): ...Builder': it is internal".
            pushFeatureModuleConfig = PushFeatureConfig.builder()
                .setNotificationCustomizationOptions(buildNotificationOptions())
                .setUrlHandler(SfmcUrlHandler)
                // The app owns the sole shouldShow listener. Registering it here
                // (Application.onCreate runs on EVERY process start, including an
                // app-killed FCM cold-start where the Flutter engine never boots)
                // is what makes the decision work in the killed state. The
                // decision is made entirely in native code — there is no
                // guarantee a Flutter engine is running when the SDK fires this
                // callback — see ExampleShouldShowNotificationListener.
                .setShouldShowNotificationListener(
                    ExampleShouldShowNotificationListener(this@MainApplication))
                .build()

            inAppMessagingFeatureModuleConfig = InAppMessagingFeatureConfig.builder()
                .setUrlHandler(SfmcUrlHandler)
                .build()

            // SDK v12+: Inbox is a standalone feature module, not a flag on MarketingCloudConfig.
            inboxFeatureModuleConfig = InboxFeatureConfig.builder()
                .setInboxEnabled(true)
                .setMarkMessageReadOnInboxNotificationOpen(true)
                .build()
        }) { initStatus ->
            Log.i("SFMCExample", "SFMC SDK initialization status: $initStatus")
        }
    }

    // ─── Push notification simplified customization ─────────────────────────────
    //
    // Per https://developer.salesforce.com/docs/marketing/mobile-unified-sdk/guide/customize-push-notifications-android.html
    // ("Simplified Customization"). We hand the SDK three things and it builds the
    // notification itself:
    //   1. small-icon resource id
    //   2. NotificationLaunchIntentProvider — PendingIntent for the body tap
    //   3. NotificationChannelIdProvider     — channel id (we ensure it exists)
    private fun buildNotificationOptions(): NotificationCustomizationOptions {
        return NotificationCustomizationOptions.create(
            android.R.drawable.ic_dialog_info,
            NotificationManager.NotificationLaunchIntentProvider { context, message ->
                buildLaunchIntent(context, message)
            },
            NotificationManager.NotificationChannelIdProvider { context, _ ->
                ensureChannel(context)
            },
        )
    }

    // Tap intent for the notification BODY, routed by message type (matches RN):
    //   • OPEN_DIRECT / CLOUD_PAGE — dispatch the URL through SfmcUrlHandler, which opens it
    //     externally (ACTION_VIEW → browser / deep-link target).
    //   • OTHER (or a URL-less OpenDirect/CloudPage) — open MainActivity, carrying any URL as
    //     the EXTRA_PUSH_URL extra so the Flutter layer can route/deep-link in-app.
    //
    // IMPORTANT: do NOT wrap the returned PendingIntent in redirectIntentForAnalytics here.
    // When a NotificationLaunchIntentProvider is supplied, NotificationCustomizer already wraps
    // our returned PendingIntent in redirectIntentForAnalytics before setting it as the content
    // intent. Wrapping it ourselves too produces a trampoline-pointing-at-a-trampoline: the tap
    // fires NotificationOpenActivity, whose launchIntent.send() then fires a SECOND
    // NotificationOpenActivity (delivered to the lingering singleInstance task) instead of the
    // real target — so nothing opens.
    private fun buildLaunchIntent(
        context: Context,
        message: NotificationMessage,
    ): PendingIntent {
        return when (message.type) {
            MessageType.OPEN_DIRECT -> message.url
                ?.let { SfmcUrlHandler.handleUrl(context, it, UrlHandler.URL) }
                ?: defaultActivityIntent(context, message)

            MessageType.CLOUD_PAGE -> message.url
                ?.let { SfmcUrlHandler.handleUrl(context, it, UrlHandler.CLOUD_PAGE) }
                ?: defaultActivityIntent(context, message)

            else -> defaultActivityIntent(context, message)
        }
    }

    private fun defaultActivityIntent(
        context: Context,
        message: NotificationMessage,
    ): PendingIntent {
        val launch = Intent(context, MainActivity::class.java).apply {
            // FLAG_ACTIVITY_NEW_TASK is REQUIRED here. The SDK's OpenedNotificationReceiver
            // fires this PendingIntent via PendingIntent.send() from a BroadcastReceiver — a
            // non-Activity context — and Android refuses to start an Activity from such a
            // context without NEW_TASK (the launch is silently dropped).
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            message.url?.let { putExtra(EXTRA_PUSH_URL, it) }
        }
        // Android 12+ requires explicit mutability. The SDK's analytics wrapper rewrites the
        // wrapping intent, so the wrapped intent must be MUTABLE.
        val mutability = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        return PendingIntent.getActivity(
            context,
            message.id.hashCode(),
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or mutability,
        )
    }

    // Register the SDK's default channel ("marketing") with a display name.
    private fun ensureChannel(context: Context): String {
        val channelId = NotificationManager.DEFAULT_CHANNEL_ID
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val sys = context.getSystemService(Context.NOTIFICATION_SERVICE) as AndroidNotificationManager
            if (sys.getNotificationChannel(channelId) == null) {
                sys.createNotificationChannel(
                    NotificationChannel(
                        channelId,
                        "Push Notifications",
                        AndroidNotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
            }
        }
        return channelId
    }

    // ─── UrlHandler ─────────────────────────────────────────────────────────────
    //
    // Invoked by the SDK when a user taps a Web URL / App URL action button or
    // carousel item in a push message. Returning a PendingIntent forwards control
    // to that target; returning null lets the SDK silently drop the action.
    // urlSource is one of UrlHandler.ACTION / DEEPLINK / CLOUD_PAGE / URL / APP_OPEN.
    object SfmcUrlHandler : UrlHandler {

        // URLs that open externally (URL / CLOUD_PAGE / ACTION) come straight from the push
        // payload, so restrict them to web schemes. Without this an attacker-crafted payload
        // carrying javascript:, file:, content: or intent: could be dispatched via ACTION_VIEW.
        private val allowedExternalSchemes = setOf("http", "https")

        override fun handleUrl(context: Context, url: String, urlSource: String): PendingIntent? {
            Log.i("SFMCExample", "SfmcUrlHandler: handleUrl: url: $url, urlSource: $urlSource")
            val intent = Intent(Intent.ACTION_VIEW, url.toUri())
            return when (urlSource) {
                UrlHandler.DEEPLINK ->
                    PendingIntent.getActivity(
                        context,
                        Random().nextInt(),
                        if (intent.resolveActivity(context.packageManager) != null) intent
                        else context.packageManager.getLaunchIntentForPackage(context.packageName),
                        provideIntentFlags()
                    )

                in listOf(UrlHandler.URL, UrlHandler.CLOUD_PAGE, UrlHandler.ACTION) -> {
                    if (intent.data?.scheme?.lowercase() !in allowedExternalSchemes) {
                        Log.w("SFMCExample", "Blocked URL with disallowed scheme: ${intent.data?.scheme}")
                        return null
                    }
                    PendingIntent.getActivity(
                        context,
                        Random().nextInt(),
                        intent,
                        provideIntentFlags()
                    )
                }

                UrlHandler.APP_OPEN ->
                    PendingIntent.getActivity(
                        context,
                        Random().nextInt(),
                        context.packageManager.getLaunchIntentForPackage(context.packageName),
                        provideIntentFlags()
                    )

                else -> null // No intent
            }
        }

        // ACTION_VIEW with a URL is an implicit intent. Targeting Android 14+ disallows
        // FLAG_MUTABLE on PendingIntents that wrap implicit intents, so this MUST be
        // FLAG_IMMUTABLE on S+.
        private fun provideIntentFlags(): Int {
            val mutability = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
            return PendingIntent.FLAG_UPDATE_CURRENT or mutability
        }
    }

    companion object {
        const val EXTRA_PUSH_URL = "com.sfmcexample.PUSH_URL"
    }
}
