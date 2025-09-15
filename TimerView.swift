// Features/Timer/TimerView.swift
import SwiftUI
import AppKit
import Combine

struct TimerView: View {
    @ObservedObject var viewModel: TimerViewModel
    @EnvironmentObject var store: FocusStore

    // Tabs: only Timer & Insights
    enum Tab: Hashable { case timer, insights }
    @State private var activeTab: Tab = .timer

    // Small UI state
    @State private var note: String = ""
    @FocusState private var noteFocused: Bool

    // Ghost overlay state
    @State private var isGhost = false
    @State private var hiddenWindows: [NSWindow] = []
    @State private var capturedMainWindow: NSWindow?
    private let noteLimit = 20   // hard cap


    private let dimOpacity: Double = 0.60

    var body: some View {
        GeometryReader { _ in
            ZStack {
                Color.black.opacity(dimOpacity).ignoresSafeArea()

                VStack(spacing: 14) {
                    segmentedTabs          // ← SwiftUI Picker with SF Symbols

                    if activeTab == .insights {
                        InsightsView()
                            .environmentObject(store)
                            .padding(12)
                            .background(cardBG)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        contentCompact
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .colorScheme(.dark)
        }

        // If timer stops, leave ghost
        .onChange(of: viewModel.isRunning) { running in
            if !running, isGhost { exitGhost() }
        }

        // Exit ghost mode when Dock icon is clicked (AppDelegate broadcasts)
        .onReceive(NotificationCenter.default.publisher(for: .exitGhostRequested)) { _ in
            if isGhost { exitGhost() }
        }
        // No auto-enter on background; full app should behave normally
        // Enter ghost when the window is minimized; leave when restored
        /*.onReceive(NotificationCenter.default.publisher(for: NSWindow.didMiniaturizeNotification)) { _ in
            if viewModel.isRunning && !isGhost { enterGhost() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didDeminiaturizeNotification)) { _ in
            if isGhost { exitGhost() }
        }
        
        .onChange(of: viewModel.isRunning) { running in
            if !running, isGhost { exitGhost() }
        }*/

        // If the app deactivates while running, show overlay.
        // (Covers minimise, Cmd+Tab away, clicking another app, etc.)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            if viewModel.isRunning && !isGhost { enterGhost() }
        }

        // When the app is re-activated, hide overlay so you can interact.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if isGhost { exitGhost() }
        }

    }
}

// MARK: - Tabs (SwiftUI segmented control with SF Symbols)
private extension TimerView {
    var segmentedTabs: some View {
        Picker("", selection: $activeTab) {
            Label("Timer", systemImage: "timer").tag(Tab.timer)
            Label("Insights", systemImage: "chart.bar").tag(Tab.insights)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 2)
        .padding(.vertical, 6)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Compact content (no scroll)
private extension TimerView {
    var contentCompact: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let leftMin: CGFloat = 300
            let left = max(w * 0.42, leftMin)

            HStack(spacing: 16) {
                // LEFT: big countdown that scales with window
                CountdownCard(
                    mmss: viewModel.mmss,
                    isRunning: viewModel.isRunning,
                    color: viewModel.mode == .work ? .green : .blue,
                    maxFont: min(left, h) * 0.28
                )

                // RIGHT: controls + presets + message + tiny stats
                VStack(spacing: 12) {
                    headerControls
                    presetsRow
                    messageField
                    todayTinyStats
                    Spacer(minLength: 0)
                }
                .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Controls row
private extension TimerView {
    var headerControls: some View {
        HStack(spacing: 12) {
            // Work/Break chip
            Button {
                viewModel.toggleMode()
                viewModel.reset()
            } label: {
                Label(viewModel.mode == .work ? "Work" : "Break",
                      systemImage: viewModel.mode == .work ? "briefcase.fill" : "cup.and.saucer.fill")
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(
                        Capsule().fill((viewModel.mode == .work ? Color.green : Color.blue).opacity(0.18))
                    )
            }
            .buttonStyle(.plain)

            Spacer()

            Button(viewModel.isRunning ? "Pause" : "Start") {
                if viewModel.isRunning {
                    viewModel.pause()
                    if isGhost { exitGhost() }
                } else {
                    viewModel.start()
                    enterGhost()
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(viewModel.isRunning ? .orange : .green)

            Button("Reset") {
                viewModel.reset()
                if isGhost { exitGhost() }
            }
            .buttonStyle(.bordered)


            Button(isGhost ? "Exit Ghost" : "Ghost Mode") {
                isGhost ? exitGhost() : enterGhost()
            }
            .buttonStyle(.bordered)
        }
        .padding(12)
        .background(cardInner)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Presets
private extension TimerView {
    // Features/Timer/TimerView.swift
    
    private var presetsRow: some View {
        HStack(spacing: 12) {
            if viewModel.mode == .work {
                // WORK presets
                durationChip(
                    title: "25m", subtitle: "Classic",
                    active: viewModel.workMinutes == 25,
                    color: .green
                ) {
                    viewModel.setWorkLength(25)
                }
                
                durationChip(
                    title: "50m", subtitle: "Deep Focus",
                    active: viewModel.workMinutes == 50,
                    color: .green
                ) {
                    viewModel.setWorkLength(50)
                }
            } else {
                // BREAK presets
                durationChip(
                    title: "5m", subtitle: "Short Break",
                    active: viewModel.breakMinutes == 5,
                    color: .blue
                ) {
                    viewModel.setBreakLength(5)
                }
                
                durationChip(
                    title: "10m", subtitle: "Long Break",
                    active: viewModel.breakMinutes == 10,
                    color: .blue
                ) {
                    viewModel.setBreakLength(10)
                }
            }
        }
    }
}

    // Replaces your old `preset(...)` helper
    private func durationChip(
        title: String,
        subtitle: String,
        active: Bool,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline.weight(.bold))
                Text(subtitle).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(cardInner)
            .overlay(
                // subtle active border + tint glow
                RoundedRectangle(cornerRadius: 14)
                    .stroke(active ? color.opacity(0.8) : .white.opacity(0.10), lineWidth: active ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: active ? color.opacity(0.25) : .clear, radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }


// MARK: - Message & tiny stats
private extension TimerView {
    // Features/Timer/TimerView.swift

    var messageField: some View {
        HStack(spacing: 8) {
            Image(systemName: "text.bubble").foregroundStyle(.white.opacity(0.6))
            TextField("Message for yourself…",
                      text: Binding(
                        get: { String(note.prefix(noteLimit)) },
                        set: { new in
                            let trimmed = String(new.prefix(noteLimit))
                            note = trimmed
                            viewModel.overlayNote = trimmed         // <- sync to overlay
                        })
            )
            .textFieldStyle(.plain)
            .foregroundColor(.white)
            .focused($noteFocused)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(cardInner)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }


    private var todayTinyStats: some View {
        // counts (completed only)
        let workSessions  = store.sessionsToday(mode: .work,      outcome: .completed).count
        let breakSessions = store.sessionsToday(mode: .breakTime, outcome: .completed).count
        // total work time today (completed only)
        let totalWorkMins = store.minutesToday(filter: .work, outcome: .completed)

        return HStack {
            tinyStat("Work Sessions", "\(workSessions)")
            Divider().background(.white.opacity(0.12))
            tinyStat("Break Sessions", "\(breakSessions)")
            Divider().background(.white.opacity(0.12))
            tinyStat("Total Hours", hhmm(totalWorkMins)) // work-only total
        }
        .padding(10)
        .background(cardInner)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }



    func tinyStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.headline.weight(.semibold)).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func hhmm(_ m: Int) -> String {
        let h = m / 60, mm = m % 60
        return h > 0 ? String(format: "%dh %02dm", h, mm) : String(format: "%02dm", mm)
    }
}

// MARK: - Subviews
private struct CountdownCard: View {
    let mmss: String
    let isRunning: Bool
    let color: Color
    let maxFont: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18).fill(.white.opacity(0.06))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.16), lineWidth: 1))

            VStack(spacing: 8) {
                Text(mmss)
                    .font(.system(size: maxFont, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.3)
                    .lineLimit(1)

                Text(isRunning ? "In progress" : "Ready")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .padding(20)
        }
        .frame(minWidth: 300, maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(isRunning ? "Running" : "Idle").font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            .padding(12)
        }
    }
}

// MARK: - Styling helpers
private var cardBG: some ShapeStyle {
    .white.opacity(0.06)
        .shadow(.inner(color: .black.opacity(0.12), radius: 2, x: 0, y: 1))
}
private var cardInner: some ShapeStyle { .white.opacity(0.05) }

// MARK: - Ghost helpers
// Features/Timer/TimerView.swift

private extension TimerView {
    func enterGhost() {
        guard !isGhost else { return }
        isGhost = true
        GhostOverlayWindow.show(viewModel: viewModel, interactive: false)
    }

    func exitGhost() {
        guard isGhost else { return }
        isGhost = false
        GhostOverlayWindow.hide()
    }
}

