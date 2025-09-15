//
//  WindowSizing.swift
//  pomodoroProject_app
//
//  Created by Sravani on 11/9/2025.
//

import AppKit
enum WindowSizing {
    static func defaultFrame(for screen: NSScreen) -> NSRect {
        let vf = screen.visibleFrame

        // Raise mins & expand the fraction of the screen height
        let minW: CGFloat = 900    // was 720
        let minH: CGFloat = 700    // was 480
        let maxW: CGFloat = 1600   // optional bump
        let maxH: CGFloat = 1200   // optional bump

        let w = max(minW, min(vf.width  * 0.60, maxW))  // was 0.55
        let h = max(minH, min(vf.height * 0.72, maxH))  // was 0.60

        let x = vf.origin.x + (vf.width  - w) / 2
        let y = vf.origin.y + (vf.height - h) / 2
        return NSRect(x: x, y: y, width: w, height: h)
    }
}
