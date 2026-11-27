import UIKit
import Flutter
import UserNotifications
import SFMCSDK
import PushFeatureSDK
import InAppMessagingFeatureSDK
import InboxFeatureSDK
import MarketingCloudSDK
import MobileAppMessagingSDK

@main
@objc class AppDelegate: FlutterAppDelegate {

    // MARK: - SDK Credentials
    // See README for setup instructions.
    let appID = "YOUR_MC_APP_ID"
    let accessToken = "YOUR_MC_ACCESS_TOKEN"
    let appEndpointURL = "YOUR_MC_SERVER_URL"
    let mid = "YOUR_MC_MID"

    let location = true
    let pushAnalytics = true

    let mamAppID = "YOUR_MAM_APP_ID"
    let mamAccessToken = "YOUR_MAM_ACCESS_TOKEN"
    let mamServerURL = "YOUR_MAM_ENDPOINT_URL"
    let mamTenantId = "YOUR_MAM_TENANT_ID"
    let mamAnalyticsEnabled = true

    // MARK: - UIApplicationDelegate

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        configureSFMCSdk()

        // Lets iOS wake the app via performFetchWithCompletionHandler so the
        // MarketingCloudSDK can refresh location/proximity messages in the
        // background (at most once per day). Only meaningful when location is
        // enabled in the SDK config; also requires UIBackgroundModes → fetch.
        if UIApplication.shared.backgroundRefreshStatus == .available {
            UIApplication.shared.setMinimumBackgroundFetchInterval(
                UIApplication.backgroundFetchIntervalMinimum
            )
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    override func application(
        _ application: UIApplication,
        performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        MarketingCloudSdk.requestSdk { mp in
            completionHandler(mp == nil ? .failed : .newData)
        }
    }

    override func applicationProtectedDataDidBecomeAvailable(_ application: UIApplication) {
        configureSFMCSdk()
    }

    // MARK: - SDK Configuration

    @discardableResult
    func configureSFMCSdk() -> Bool {
#if DEBUG
        SFMCSdk.setLogger(logLevel: .debug)
#endif

        SFMCSdk.setFileProtectionType(fileProtectionType: .completeUntilFirstUserAuthentication)

        var configBuilder = ConfigBuilder()

        if let appEndpoint = URL(string: appEndpointURL) {
            let engagementConfig = MarketingCloudSdkConfigBuilder(appId: appID)
                .setAccessToken(accessToken)
                .setMarketingCloudServerUrl(appEndpoint)
                .setMid(mid)
                .setLocationEnabled(location)
                .setAnalyticsEnabled(pushAnalytics)
                .build()
            configBuilder = configBuilder.setEngagement(config: engagementConfig)
        }

        if let mamURL = URL(string: mamServerURL) {
            let mamConfig = MobileAppMessagingConfigBuilder(appId: mamAppID)
                .setAccessToken(mamAccessToken)
                .setMAMUrl(mamURL)
                .setTenantId(mamTenantId)
                .setAnalyticsEnabled(mamAnalyticsEnabled)
                .build()
            configBuilder = configBuilder.setMAM(config: mamConfig)
        }

        let pushConfig = PushFeatureConfigBuilder()
            .setApplicationControlsBadging(false)
            .build()
        configBuilder = configBuilder.setPushFeature(config: pushConfig)

        let iamConfig = InAppMessagingFeatureConfigBuilder().build()
        configBuilder = configBuilder.setInAppMessagingFeature(config: iamConfig)

        let inboxConfig = InboxFeatureConfigBuilder()
            .setMarkMessageReadOnInboxNotificationOpen(true)
            .setUnreadMessageBadgeEnabled(true)
            .build()
        configBuilder = configBuilder.setInboxFeature(config: inboxConfig)

        let completionHandler: ((_ status: [ModuleInitStatus]) -> Void) = { [weak self] status in
            DispatchQueue.main.async {
                self?.handleSDKInitializationCompletion(status: status)
            }
        }

        SFMCSdk.initializeSdk(configBuilder.build(), completion: completionHandler)

        return true
    }

    // MARK: - SDK Init Completion

    private func handleSDKInitializationCompletion(status: [ModuleInitStatus]) {
        for moduleStatus in status {
            print("Module: \(moduleStatus.moduleName.rawValue), Status: \(moduleStatus.initStatus.rawValue)")
            if moduleStatus.initStatus == .success {
                switch moduleStatus.moduleName {
                case .engagement: setupEngagement()
                case .pushFeature: setupPushFeature()
                case .inappMessagingFeature: setupInAppMessaging()
                case .mobileAppMessaging: setupMobileAppMessaging()
                case .inboxFeature: setupInboxFeature()
                default: break
                }
            } else {
                print("Failed: \(moduleStatus.moduleName.rawValue) — \(moduleStatus.initStatus.rawValue)")
            }
        }
    }

    // MARK: - Module Setup

    func setupEngagement() {
        MarketingCloudSdk.requestSdk { mp in
            mp?.setRegistrationCallback { reg in
                mp?.unsetRegistrationCallback()
                print("Registration callback: \(reg)")
            }
            mp?.startWatchingLocation()
        }
    }

    func setupPushFeature() {
        PushFeature.requestSdk { pushFeature in
            DispatchQueue.main.async {
                pushFeature?.setURLHandlingDelegate(self)
            }
        }

        DispatchQueue.main.async {
            UNUserNotificationCenter.current().delegate = self
            UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            ) { granted, error in
                if let error = error {
                    print("Push auth error: \(error)")
                }
            }
            UIApplication.shared.registerForRemoteNotifications()
            self.registerNotificationActions()
        }
    }

    func registerNotificationActions() {
        let likeAction = UNNotificationAction(
            identifier: "LikeActionId",
            title: "Like",
            options: .foreground
        )
        let dislikeAction = UNNotificationAction(
            identifier: "DisLikeActionId",
            title: "Dislike",
            options: .foreground
        )
        let appCategory = UNNotificationCategory(
            identifier: "SDKXBtnCategory1",
            actions: [likeAction, dislikeAction],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([appCategory])
    }

    func setupMobileAppMessaging() {
        MobileAppMessaging.requestSdk { mamModule in
            mamModule?.setRegistrationCallback { regDict in
                mamModule?.unsetRegistrationCallback()
                print("MAM registration callback: \(regDict)")
            }
        }
    }

    func setupInAppMessaging() {
        InAppMessagingFeature.requestSdk { iamFeature in
            iamFeature?.setURLHandlingDelegate(self)
        }
    }

    func setupInboxFeature() {
        // Do not call setInboxEnabled(true) here: it would override the user's saved
        // choice from the Inbox tab on every launch. The SDK persists the enabled state.
        InboxFeature.requestSdk { inbox in
            NSLog("SFMC Inbox ready (enabled: %@)", (inbox?.isInboxEnabled() ?? false) ? "true" : "false")
        }
    }

    // MARK: - Remote Notifications

    override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushFeature.requestSdk { pushFeature in
            pushFeature?.setDeviceToken(deviceToken)
        }
    }

    override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Failed to register for remote notifications: \(error)")
    }

    override func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        PushFeature.requestSdk { pushFeature in
            pushFeature?.setNotificationUserInfo(userInfo)
        }
        completionHandler(.newData)
    }
}

// MARK: - URLHandlingDelegate

extension AppDelegate: URLHandlingDelegate {
    func sfmc_handleURL(_ url: URL, type: String) {
        UIApplication.shared.open(url, options: [:]) { success in
            print("Open \(url): \(success)")
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension AppDelegate {

    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        PushFeature.requestSdk { pushFeature in
            pushFeature?.setNotificationResponse(response)
        }
        completionHandler()
    }

    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // `.banner` is iOS 14+; fall back to the deprecated `.alert` on iOS 13.
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound, .badge])
        } else {
            completionHandler([.alert, .sound, .badge])
        }
    }
}
