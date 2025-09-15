// AppDelegate.swift
import AppKit
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusBar: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Style the first app window (SwiftUI WindowGroup creates one on launch)
        if let win = NSApp.windows.first {
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.isOpaque = false
            win.backgroundColor = .clear
            win.hasShadow = false
            // Normal window level so it behaves like a regular app window
            win.level = .normal
            win.center()
        }

        // Menubar item if you use one
        statusBar = StatusBarController()

        // Notifications
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, err in
            if let err = err { print("Notification auth error:", err) }
            print("Notifications granted:", granted)
        }
    }

    // When user clicks Dock icon, ensure a real window appears and ask views to exit ghost
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        if let win = NSApp.windows.first(where: { $0.canBecomeKey && $0.level != .screenSaver }) {
            win.alphaValue = 1.0
            win.ignoresMouseEvents = false
            win.makeKeyAndOrderFront(nil)
        }
        NotificationCenter.default.post(name: .exitGhostRequested, object: nil)
        return true
    }

    // Show a banner + sound even when app is frontmost
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

// Lightweight notification names used across the app
extension Notification.Name {
    static let exitGhostRequested = Notification.Name("ExitGhostRequested")
    static let enterGhostRequested = Notification.Name("EnterGhostRequested")
}
