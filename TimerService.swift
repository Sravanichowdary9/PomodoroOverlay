import Foundation

final class TimerService {
    private var timer: DispatchSourceTimer?
    private var endAt: TimeInterval?
    private let queue = DispatchQueue(label: "timer.service.queue")

    /// Start a brand new ticking session.
    func start(duration: TimeInterval,
               tick: @escaping (TimeInterval) -> Void,
               completion: @escaping () -> Void) {
        stop() // ensure any previous timer is gone

        endAt = Date().timeIntervalSince1970 + duration

        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(100), leeway: .milliseconds(20))
        t.setEventHandler { [weak self] in
            guard let self, let end = self.endAt else { return }
            let left = max(0, end - Date().timeIntervalSince1970)
            tick(left)
            if left <= 0 {
                self.stop()
                completion()
            }
        }

        timer = t
        t.activate() // use activate(), never suspend/resume
    }

    /// Pause = just stop the current dispatch timer.
    /// The view model already holds the latest `remaining` and will pass it back to `start()`.
    func pause() {
        stop()
    }

    /// Cancel the timer safely.
    func stop() {
        if let t = timer {
            t.setEventHandler {}   // break potential retain cycles
            t.cancel()             // safe because we never suspend
            timer = nil
        }
        endAt = nil
    }
}
