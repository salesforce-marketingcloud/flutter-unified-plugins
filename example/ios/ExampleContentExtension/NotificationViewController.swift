import UIKit
import UserNotifications
import UserNotificationsUI
import MCExtensionSDK

class NotificationViewController: SFMCNotificationViewController {

    override func sfmcProvideConfig() -> SFContentExtensionConfig {
        #if DEBUG
        let logLevel: LogLevel = .debug
        #else
        let logLevel: LogLevel = .none
        #endif
        return SFContentExtensionConfig(logLevel: logLevel, timeoutIntervalForRequest: 30.0)
    }
}
