import SwiftUI
import AppKit

/// Attach this as a background to your root view to resolve the NSWindow.
struct WindowConfigurator: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            if let win = v.window { onResolve(win) }
        }
        return v
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
