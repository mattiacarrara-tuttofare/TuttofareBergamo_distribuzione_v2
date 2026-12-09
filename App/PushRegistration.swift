import SwiftUI
import UserNotifications

extension Notification.Name {static let tuttofarePushToken=Notification.Name("tuttofare.pushToken")}
#if PUSH_ENABLED
#if os(iOS)
final class PushAppDelegate:NSObject,UIApplicationDelegate {
    func application(_ application:UIApplication,didRegisterForRemoteNotificationsWithDeviceToken deviceToken:Data){NotificationCenter.default.post(name:.tuttofarePushToken,object:deviceToken.map{String(format:"%02x",$0)}.joined())}
    func application(_ application:UIApplication,didFailToRegisterForRemoteNotificationsWithError error:Error){/* Remain usable with local reminders. Settings reports no registered remote token. */}
}
#else
final class PushAppDelegate:NSObject,NSApplicationDelegate {
    func application(_ application:NSApplication,didRegisterForRemoteNotificationsWithDeviceToken deviceToken:Data){NotificationCenter.default.post(name:.tuttofarePushToken,object:deviceToken.map{String(format:"%02x",$0)}.joined())}
}
#endif
#endif
