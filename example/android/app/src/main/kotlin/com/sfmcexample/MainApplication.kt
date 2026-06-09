package com.sfmcexample

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import com.salesforce.marketingcloud.MarketingCloudConfig
import com.salesforce.marketingcloud.UrlHandler
import com.salesforce.marketingcloud.mobileappmessaging.MobileAppMessagingConfig
import com.salesforce.marketingcloud.pushmodels.NotificationMessage
import com.salesforce.marketingcloud.pushfeature.config.PushFeatureConfig
import com.salesforce.marketingcloud.inappmessagingfeature.config.InAppMessagingFeatureConfig
import com.salesforce.marketingcloud.pushfeature.notifications.NotificationCustomizationOptions
import com.salesforce.marketingcloud.pushfeature.notifications.NotificationManager as SFMCNotificationManager
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdk
import com.salesforce.marketingcloud.sfmcsdk.SFMCSdkModuleConfig
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogLevel
import com.salesforce.marketingcloud.sfmcsdk.components.logging.LogListener

class MainApplication : Application() {

    companion object {
        const val EXTRA_PUSH_URL = "push_url"
    }

    override fun onCreate() {
        super.onCreate()

        ensureChannel()

        if (BuildConfig.DEBUG) {
            SFMCSdk.setLogging(LogLevel.DEBUG, LogListener.AndroidLogger())
        }

        initializeSFMCSdk()
    }

    private fun ensureChannel() {
        val channel = NotificationChannel(
            SFMCNotificationManager.DEFAULT_CHANNEL_ID,
            "Push Notifications",
            NotificationManager.IMPORTANCE_DEFAULT
        )
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .createNotificationChannel(channel)
    }

    private object SfmcUrlHandler : UrlHandler {
        override fun handleUrl(context: Context, url: String, urlType: String): PendingIntent? {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            else PendingIntent.FLAG_UPDATE_CURRENT
            return PendingIntent.getActivity(context, url.hashCode(), intent, flags)
        }
    }

    private fun initializeSFMCSdk() {
        SFMCSdk.configure(this, SFMCSdkModuleConfig.build {
            engagementModuleConfig = MarketingCloudConfig.builder()
                .setApplicationId(BuildConfig.MC_APP_ID)
                .setAccessToken(BuildConfig.MC_ACCESS_TOKEN)
                .setMarketingCloudServerUrl(BuildConfig.MC_SERVER_URL)
                .setMid(BuildConfig.MC_MID)
                .setInboxEnabled(true)
                .build(this@MainApplication)

            mamModuleConfig = MobileAppMessagingConfig.builder()
                .moduleApplicationId(BuildConfig.MAM_APP_ID)
                .tenantId(BuildConfig.MAM_TENANT_ID)
                .accessToken(BuildConfig.MAM_ACCESS_TOKEN)
                .endpointUrl(BuildConfig.MAM_ENDPOINT_URL)
                .build()

            pushFeatureModuleConfig = PushFeatureConfig.builder()
                .setUrlHandler(SfmcUrlHandler)
                .setNotificationCustomizationOptions(
                    NotificationCustomizationOptions.create(
                        android.R.drawable.ic_dialog_info,
                        SFMCNotificationManager.NotificationLaunchIntentProvider { context, message ->
                            buildLaunchIntent(context, message)
                        },
                        SFMCNotificationManager.NotificationChannelIdProvider { _, _ ->
                            SFMCNotificationManager.DEFAULT_CHANNEL_ID
                        }
                    )
                ).build()

            inAppMessagingFeatureModuleConfig = InAppMessagingFeatureConfig.builder()
                .setUrlHandler(SfmcUrlHandler)
                .build()
        }) { initStatus ->
            Log.i("SFMCExample", "SFMC SDK initialization status: $initStatus")
        }
    }
}

private fun buildLaunchIntent(context: Context, message: NotificationMessage): PendingIntent {
    val intent = Intent(context, Class.forName("com.sfmcexample.MainActivity")).apply {
        flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        message.url?.let { putExtra(MainApplication.EXTRA_PUSH_URL, it) }
    }
    val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
    else PendingIntent.FLAG_UPDATE_CURRENT
    val base = PendingIntent.getActivity(context, message.id.hashCode(), intent, pendingFlags)
    return SFMCNotificationManager.redirectIntentForAnalytics(context, base, message, true)
}
