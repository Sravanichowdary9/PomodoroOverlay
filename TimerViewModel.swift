// ViewModels/TimerViewModel.swift
import Foundation
import Combine
import SwiftUI
import AppKit
import UserNotifications

final class TimerViewModel: ObservableObject {
    // MARK: - Published state (UI)
    @Published var remaining: TimeInterval = 25 * 60
    @Published var isRunning = false
    @Published var mode: TimerMode = .work
    @Published var overlayNote: String = ""   // <- text shown in Ghost overlay

    var mmss: String {
        let s = max(0, Int(remaining))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    // MARK: - Settings
    @AppStorage("workMinutes") var workMinutes: Int = 25
    @AppStorage("breakMinutes") var breakMinutes: Int = 5
    @AppStorage("longBreakMinutes") var longBreakMinutes: Int = 15
    @AppStorage("longBreakEvery") var longBreakEvery: Int = 4
    @AppStorage("endBeepVolume") var endBeepVolume: Double = 0.8
    
    

    // MARK: - Internals
    private let timer: TimerService
    private let store: FocusStore

    private var completedWorkSessions: Int = 0
    private var startDate: Date?
    private var plannedMinutesAtStart: Int = 25

    init(timer: TimerService, store: FocusStore) {
        self.timer = timer
        self.store = store
        applyDefaultDuration(for: mode)
    }

    // MARK: - Controls
    
    // Match your setBreakLength(_:) with this:
    func setWorkLength(_ m: Int) {
        workMinutes = m
        if mode == .work && !isRunning {
            remaining = TimeInterval(m * 60)
        }
    }

    // You already have this (good):
    func setBreakLength(_ m: Int) {
        breakMinutes = m
        if mode == .breakTime && !isRunning {
            remaining = TimeInterval(m * 60)
        }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        startDate = Date()
        plannedMinutesAtStart = (mode == .work ? workMinutes :
            // choose long/short based on current remaining
            (Int(remaining) <= longBreakMinutes * 60 ? longBreakMinutes : breakMinutes))

        timer.start(
            duration: remaining,
            tick: { [weak self] left in
                DispatchQueue.main.async { self?.remaining = max(0, left) }
            },
            completion: { [weak self] in
                DispatchQueue.main.async { self?.finishInterval() }
            }
        )
    }

    func pause() {
        guard isRunning else { return }
        isRunning = false
        timer.pause()
        logRun(outcome: .paused)              // log partial
    }

    func reset() {
        let wasRunning = isRunning
        isRunning = false
        timer.pause()
        if wasRunning { logRun(outcome: .reset) } // log partial
        startDate = nil
        applyDefaultDuration(for: mode)
    }

    func toggleMode() {
        mode = (mode == .work ? .breakTime : .work)
        reset()
    }

    func setDuration(minutes: Int) {
        pause()
        remaining = TimeInterval(minutes * 60)
    }

    // MARK: - Finish interval (NO auto-start)
    private func finishInterval() {
        isRunning = false
        timer.pause()
        logRun(outcome: .completed)

        // Feedback
        playEndBeep()
        postEndNotification()

        // Prepare next mode/duration without auto-start
        if mode == .work {
            completedWorkSessions += 1
            mode = .breakTime
            let useLong = (longBreakEvery > 0) && (completedWorkSessions % longBreakEvery == 0)
            remaining = TimeInterval((useLong ? longBreakMinutes : breakMinutes) * 60)
        } else {
            mode = .work
            remaining = TimeInterval(workMinutes * 60)
        }
        startDate = nil
    }

    private func applyDefaultDuration(for mode: TimerMode) {
        switch mode {
        case .work:      remaining = TimeInterval(workMinutes * 60)
        case .breakTime: remaining = TimeInterval(breakMinutes * 60)
        }
    }

    // MARK: - Logging
    private func logRun(outcome: FocusSession.Outcome) {
        guard let start = startDate else { return }
        let end = Date()
        let secs = max(0, Int(end.timeIntervalSince(start)))
        let s = FocusSession(
            id: UUID(),
            start: start,
            end: end,
            mode: mode,
            plannedMinutes: plannedMinutesAtStart,
            actualSeconds: secs,
            outcome: outcome,
            project: nil,
            note: nil
        )
        store.add(s)
        startDate = nil
    }

    // MARK: - Feedback
    private func playEndBeep() {
        if let sound = NSSound(named: NSSound.Name("Glass")) {
            sound.volume = Float(max(0.0, min(1.0, endBeepVolume)))
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    private func postEndNotification() {
        let content = UNMutableNotificationContent()
        if mode == .work {
            content.title = "Break complete"
            content.subtitle = "Back to focus"
        } else {
            content.title = "Work complete"
            content.subtitle = "Time for a break"
        }
        content.sound = .default

        let req = UNNotificationRequest(identifier: UUID().uuidString,
                                        content: content,
                                        trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
}
