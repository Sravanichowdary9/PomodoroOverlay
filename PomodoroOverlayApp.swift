// PomodoroOverlayApp.swift
import SwiftUI
import AppKit

@main
struct PomodoroOverlayApp: App {
    // Keep if you use AppDelegate for notifications, status items, etc.
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    // Your IoC root that provides the store and VM
    private let container = CompositionRoot.makeContainer()

    var body: some Scene {
        // ✅ Single window (NOT WindowGroup)
        Window("Pomodoro", id: "main") {
            TimerView(viewModel: container.timerVM)
                .environmentObject(container.store)
                // Resolve the native NSWindow once and configure it
                .background(
                    WindowConfigurator { win in
                        configureMainWindow(win)
                    }
                )
        }
        .commands {
            // ✅ No “New Window”
            CommandGroup(replacing: .newItem) { }

            CommandGroup(after: .appInfo) {
                Button("Show Main Window") {
                    showMainWindow()
                }
                .keyboardShortcut("0", modifiers: [.command])

                Button("Reveal Data Folder in Finder") {
                    container.store.revealDataFolder()
                }
                .keyboardShortcut("R", modifiers: [.command, .shift])
            }
        }
    }

    // MARK: - Window setup (runs once when SwiftUI hands us the NSWindow)
    private func configureMainWindow(_ win: NSWindow) {
        win.identifier = NSUserInterfaceItemIdentifier("main")   // so we can find it later

        // Look + feel
        win.title = "Pomodoro"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true

        // Roomy minimum size so the timer/insights fit without scroll
        let minSize = NSSize(width: 900, height: 700)
        win.minSize = minSize
        win.contentMinSize = minSize

        // Let macOS remember this window’s frame/position
        let autosaveName = "MainWindow"
        win.setFrameAutosaveName(autosaveName)

        // On first launch only, center to a sensible default
        let autosaveKey = "NSWindow Frame \(autosaveName)"
        if UserDefaults.standard.string(forKey: autosaveKey) == nil {
            if let screen = win.screen ?? NSScreen.main ?? NSScreen.screens.first {
                win.setFrame(WindowSizing.defaultFrame(for: screen), display: true)
            }
        }

        // Optional translucency if you like:
        // win.isOpaque = false
        // win.backgroundColor = .clear
    }

    // MARK: - Bring window back (and fix bad saved frames)
    private func showMainWindow() {
        if let win = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" }) {
            win.alphaValue = 1.0
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            // If the saved frame is corrupt/off-screen, clear it and let SwiftUI recreate.
            UserDefaults.standard.removeObject(forKey: "NSWindow Frame MainWindow")
            // After you clear, the next app run will use defaultFrame again.
        }
    }
}
