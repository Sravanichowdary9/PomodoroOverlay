// Features/Overlay/GhostOverlayWindow.swift
import AppKit
import SwiftUI

enum GhostOverlayWindow {
    private static var panel: NSPanel?
    private static var host: NSHostingView<AnyView>?

    static func show(viewModel: TimerViewModel, interactive: Bool = false) {
        guard let screen = NSScreen.main else { return }
        let frame = screen.visibleFrame
        

        if panel == nil {
            // Pure, borderless, non-activating panel
            let p = NSPanel(contentRect: frame,
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            // Keep above normal content but below critical system alerts
            p.level = .statusBar
            // Stay across spaces/full screen, not captured by Cmd+`
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            // Never hide just because app resigns active or windows minimize
            p.hidesOnDeactivate = false
            p.titleVisibility = .hidden
            p.titlebarAppearsTransparent = true
            p.ignoresMouseEvents = !interactive   // click-through by default

            // Container view must also be clear
            let container = NSView(frame: frame)
            container.wantsLayer = true
            container.layer = CALayer()
            container.layer?.backgroundColor = NSColor.clear.cgColor

            // Host the SwiftUI digits-only view
            let hv = NSHostingView(rootView: AnyView(OverlayView(viewModel: viewModel)))
            hv.frame = container.bounds
            hv.autoresizingMask = [.width, .height]
            hv.wantsLayer = true
            hv.layer = CALayer()
            hv.layer?.backgroundColor = NSColor.clear.cgColor

            container.addSubview(hv)
            p.contentView = container

            panel = p
            host  = hv
        } else {
            // refresh settings in case they changed
            panel?.ignoresMouseEvents = !interactive
            host?.rootView = AnyView(OverlayView(viewModel: viewModel))
        }

        panel?.setFrame(frame, display: true)
        panel?.orderFrontRegardless()
    }

    static func hide() {
        panel?.orderOut(nil)
    }
}
