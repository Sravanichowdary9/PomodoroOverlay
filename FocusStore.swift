// Data/FocusStore.swift
import Foundation
import Combine

#if os(macOS)
import AppKit
#endif

// MARK: - Store

/// Thread-safe JSON store under Application Support.
/// Non-sandbox: ~/Library/Application Support/PomodoroOverlay/sessions.json
/// Sandbox:     ~/Library/Containers/<bundle>/Data/Library/Application Support/PomodoroOverlay/sessions.json
///
/// 
final class FocusStore: ObservableObject {
    @Published private(set) var sessions: [FocusSession] = []

    private let queue = DispatchQueue(label: "focus.store.serial", qos: .utility)
    private let fileURL: URL

    init(folderName: String = "PomodoroOverlay", fileName: String = "sessions.json") {
        let base = try! FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask,
                                                appropriateFor: nil,
                                                create: true)
        let dir = base.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent(fileName)
        load()
    }

    // MARK: CRUD
    func add(_ s: FocusSession) {
        queue.async {
            var copy = self.sessions
            copy.append(s)
            self.persist(copy)
        }
    }

    func remove(id: UUID) {
        queue.async {
            var copy = self.sessions
            copy.removeAll { $0.id == id }
            self.persist(copy)
        }
    }

    func replaceAll(_ new: [FocusSession]) {
        queue.async { self.persist(new) }
    }

    // MARK: Load/Save
    private func load() {
        queue.async {
            guard let data = try? Data(contentsOf: self.fileURL) else { return }
            if let list = try? JSONDecoder().decode([FocusSession].self, from: data) {
                DispatchQueue.main.async { self.sessions = list }
            }
        }
    }

    private func persist(_ list: [FocusSession]) {
        do {
            let data = try JSONEncoder().encode(list)

            // Crash-safe atomic write (tmp file + replace).
            let tmp = self.fileURL.deletingLastPathComponent()
                .appendingPathComponent(UUID().uuidString + ".tmp")
            try data.write(to: tmp, options: .atomic)
            _ = try? FileManager.default.replaceItemAt(self.fileURL, withItemAt: tmp)

            DispatchQueue.main.async { self.sessions = list }
        } catch {
            print("FocusStore save error:", error)
        }
    }

    // Convenience
    var dataFolderURL: URL { fileURL.deletingLastPathComponent() }
    var sessionsFileURL: URL { fileURL }
}

// MARK: - Insight models

/// Classic heatmap cell (all modes, used by old Year view if you keep it)
struct HeatCell: Identifiable {
    let id = UUID()
    let date: Date
    let minutes: Int
}



// Core/Models/YearSimpleCell.swift (or at bottom of FocusStore.swift)
import Foundation

struct YearSimpleCell: Identifiable, Codable {
    let id = UUID()
    let date: Date           // any time on that day
    let minutes: Int         // work minutes completed on that day
}


// MARK: - Insights (Today / Week / Year)

extension FocusStore {

    // ===== TODAY =====

    /// Sessions that started today; filter by mode if provided.
    // Add an optional outcome filter to sessionsToday
    func sessionsToday(mode: TimerMode? = nil,
                       outcome: FocusSession.Outcome? = nil) -> [FocusSession] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end   = cal.date(byAdding: .day, value: 1, to: start)!
        return sessions.filter {
            $0.start >= start && $0.start < end &&
            (mode == nil || $0.mode == mode!) &&
            (outcome == nil || $0.outcome == outcome!)
        }
    }

    // If you want helpers:
    var todayCompletedWorkCount: Int {
        sessionsToday(mode: .work, outcome: .completed).count
    }

    func minutesToday(filter mode: TimerMode? = nil,
                      outcome: FocusSession.Outcome? = .completed) -> Int {
        sessionsToday(mode: mode, outcome: outcome)
            .reduce(0) { $0 + $1.actualSeconds / 60 }
    }


    /// Minutes today (all / work / break).
    var minutesToday: Int { sessionsToday().reduce(0) { $0 + $1.actualSeconds / 60 } }
    var todayWorkMinutes: Int { sessionsToday(mode: .work).reduce(0) { $0 + $1.actualSeconds / 60 } }
    var todayBreakMinutes: Int { sessionsToday(mode: .breakTime).reduce(0) { $0 + $1.actualSeconds / 60 } }

    /// Average & longest session today (all).
    var avgSessionToday: String {
        let list = sessionsToday()
        guard !list.isEmpty else { return "—" }
        let avg = list.reduce(0) { $0 + $1.actualSeconds } / list.count
        return hhmm(fromSeconds: avg)
    }

    var longestToday: String {
        let maxSeconds = sessionsToday().map { $0.actualSeconds }.max() ?? 0
        return hhmm(fromSeconds: maxSeconds)
    }

    /// (Optional) distribution of planned work blocks (e.g. 25m, 50m)
    var todayWorkPlannedCounts: [Int: Int] {
        sessionsToday(mode: .work).reduce(into: [:]) { dict, s in
            dict[s.plannedMinutes, default: 0] += 1
        }
    }

    // ===== WEEK (Mon–Sun of current week) =====

    /// Bar chart data for Mon–Sun. If `filter` is set, counts only that mode.
    func weekBars(filter: TimerMode? = nil) -> [(label: String, minutes: Int)] {
        let cal = Calendar.current
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date()))!
        return (0..<7).map { offset in
            let d0 = cal.date(byAdding: .day, value: offset, to: weekStart)!
            let d1 = cal.date(byAdding: .day, value: 1, to: d0)!
            let mins = sessions
                .filter { $0.start >= d0 && $0.start < d1 && (filter == nil || $0.mode == filter!) }
                .reduce(0) { $0 + $1.actualSeconds / 60 }
            let label = DateFormatter.shortWeekday.string(from: d0) // Mon, Tue, …
            return (label, mins)
        }
    }

    func minutesThisWeek(filter: TimerMode? = nil) -> Int {
        weekBars(filter: filter).reduce(0) { $0 + $1.minutes }
    }

    // ===== YEAR (classic calendar heatmap; all modes unless filtered) =====

    /// Heatmap cells for the current year, optionally filtered by mode.
    func yearHeatmap(filter: TimerMode? = nil) -> [HeatCell] {
        let cal = Calendar.current
        let yearStart = cal.date(from: cal.dateComponents([.year], from: Date()))!
        let yearEnd   = cal.date(byAdding: .year, value: 1, to: yearStart)!

        // Pre-fill days
        var perDay: [Date: Int] = [:]
        var d = yearStart
        while d < yearEnd {
            perDay[d] = 0
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }

        // Tally minutes per day
        for s in sessions where s.start >= yearStart && s.start < yearEnd {
            if let filter, s.mode != filter { continue }
            let day = Calendar.current.startOfDay(for: s.start)
            perDay[day, default: 0] += s.actualSeconds / 60
        }

        return perDay.keys.sorted().map { HeatCell(date: $0, minutes: perDay[$0] ?? 0) }
    }

    func minutesThisYear(filter: TimerMode? = nil) -> Int {
        yearHeatmap(filter: filter).reduce(0) { $0 + $1.minutes }
    }

    // ===== YEAR (simple, WORK-only) – use this for the snappy “GitHub-style” grid =====

    /// WORK minutes per day for the current calendar year (fast).
    // FocusStore.swift (inside: extension FocusStore { ... } with insights)
    func yearWorkSimple() -> [YearSimpleCell] {
        let cal = Calendar.current
        let now = Date()
        let yearStart = cal.date(from: cal.dateComponents([.year], from: now))!
        let yearEnd   = cal.date(byAdding: .year, value: 1, to: yearStart)!

        var perDay: [Date: Int] = [:]
        for s in sessions where s.mode == .work {
            let day = cal.startOfDay(for: s.start)
            if day >= yearStart && day < yearEnd {
                perDay[day, default: 0] += s.actualSeconds / 60
            }
        }
        return perDay.keys.sorted().map { YearSimpleCell(date: $0, minutes: perDay[$0] ?? 0) }
    }

    func minutesThisYearWork() -> Int {
        yearWorkSimple().reduce(0) { $0 + $1.minutes }
    }


    // MARK: Formatting helpers
    func hhmm(fromMinutes m: Int) -> String { hhmm(fromSeconds: m * 60) }

    func hhmm(fromSeconds s: Int) -> String {
        let h = s / 3600
        let m = (s % 3600) / 60
        return h > 0 ? String(format: "%d:%02d", h, m)
                     : String(format: "%02d m", m)
    }

    func dateLabel(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: d)
    }
}

private extension DateFormatter {
    static let shortWeekday: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE") // Mon, Tue, …
        return f
    }()
}

// MARK: - macOS helpers (Export / Reveal)

#if os(macOS)
extension FocusStore {

    func exportCSVWithPanel() {
        let panel = NSSavePanel()
        if #available(macOS 12.0, *) {
            panel.allowedContentTypes = [.commaSeparatedText]
        } else {
            panel.allowedFileTypes = ["csv"]
        }
        panel.nameFieldStringValue = "pomodoro_sessions.csv"
        panel.begin { [weak self] result in
            guard result == .OK, let url = panel.url else { return }
            do { try self?.exportCSV(to: url) } catch { NSAlert(error: error).runModal() }
        }
    }

    func exportCSV(to url: URL) throws {
        var csv = "id,start,end,mode,plannedMinutes,actualSeconds,outcome\n"
        let iso = ISO8601DateFormatter()

        func endString(_ d: Date) -> String { iso.string(from: d) }
        func endString(_ d: Date?) -> String { d.map { iso.string(from: $0) } ?? "" }

        let snapshot: [FocusSession] = queue.sync { sessions }

        for s in snapshot {
            let start = iso.string(from: s.start)
            let end   = endString(s.end)
            csv += "\(s.id.uuidString),\(start),\(end),\(s.mode.rawValue),\(s.plannedMinutes),\(s.actualSeconds),\(s.outcome)\n"
        }
        try csv.data(using: .utf8)?.write(to: url, options: .atomic)
    }

    func revealDataFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([dataFolderURL])
    }
    
    /// Per-day minutes for the current Mon–Sun week, split by mode.
    func weekStacks() -> [(label: String, work: Int, brk: Int)] {
        let cal = Calendar.current
        let weekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date()))!

        return (0..<7).map { offset in
            let d0 = cal.date(byAdding: .day, value: offset, to: weekStart)!
            let d1 = cal.date(byAdding: .day, value: 1, to: d0)!

            let inDay = sessions.filter { $0.start >= d0 && $0.start < d1 }
            let workMins = inDay.filter { $0.mode == .work      }.reduce(0) { $0 + $1.actualSeconds/60 }
            let breakMins = inDay.filter { $0.mode == .breakTime }.reduce(0) { $0 + $1.actualSeconds/60 }

            return (label: DateFormatter.shortWeekday.string(from: d0),
                    work: workMins,
                    brk: breakMins)
        }
    }

    
    
}

#endif
