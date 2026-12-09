
import Flutter
import UIKit
import FirebaseCore
import FirebaseMessaging
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate,
                         FlutterImplicitEngineDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // Initialize Firebase.
        FirebaseApp.configure()

        // Set notification delegate.
        UNUserNotificationCenter.current().delegate = self

        // Register Flutter plugins.
        let result = super.application(
            application,
            didFinishLaunchingWithOptions: launchOptions
        )

        // Explicitly request registration with Apple Push Notification service.
        application.registerForRemoteNotifications()

        print("[APNs] Remote notification registration requested.")

        return result
    }

    // APNs registration succeeded.
    override func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {

        print("[APNs] Device registration successful.")

        // Explicitly associate APNs token with Firebase Messaging.
        Messaging.messaging().apnsToken = deviceToken

        print("[APNs] Token assigned to Firebase Messaging.")

        super.application(
            application,
            didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
        )
    }

    // APNs registration failed.
    override func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {

        print("[APNs] Registration FAILED: \(error.localizedDescription)")

        super.application(
            application,
            didFailToRegisterForRemoteNotificationsWithError: error
        )
    }

    // Flutter implicit engine registration.
    func didInitializeImplicitFlutterEngine(
        _ engineBridge: FlutterImplicitEngineBridge
    ) {
        GeneratedPluginRegistrant.register(
            with: engineBridge.pluginRegistry
        )
    }
}
