import Foundation
import HappyFarmCore
@preconcurrency import UserNotifications

@MainActor
public protocol FarmNotificationScheduling: AnyObject {
    func scheduleOnBackground(state: FarmState, catalog: GameCatalog, now: Date, enabled: Bool)
    func clearPendingOnForeground()
}

@MainActor
public final class SystemFarmNotificationScheduler: FarmNotificationScheduling {
    public init() {}

    public func scheduleOnBackground(state: FarmState, catalog: GameCatalog, now: Date, enabled: Bool) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: NotificationPlanBuilder.allIdentifiers)

        guard enabled else { return }
        let plans = NotificationPlanBuilder.plannedNotifications(for: state, catalog: catalog, now: now)
        guard !plans.isEmpty else { return }

        Task {
            let notificationCenter = UNUserNotificationCenter.current()
            let settings = await notificationCenter.notificationSettings()
            let authorized: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                authorized = true
            case .notDetermined:
                authorized = (try? await notificationCenter.requestAuthorization(options: [.alert, .sound])) ?? false
            default:
                authorized = false
            }

            guard authorized else { return }
            for plan in plans {
                let content = UNMutableNotificationContent()
                content.title = plan.title
                content.body = plan.body
                content.sound = .default

                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: max(5, plan.delaySeconds),
                    repeats: false
                )
                let request = UNNotificationRequest(
                    identifier: plan.identifier,
                    content: content,
                    trigger: trigger
                )
                try? await notificationCenter.add(request)
            }
        }
    }

    public func clearPendingOnForeground() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: NotificationPlanBuilder.allIdentifiers)
        center.removeDeliveredNotifications(withIdentifiers: NotificationPlanBuilder.allIdentifiers)
    }
}
