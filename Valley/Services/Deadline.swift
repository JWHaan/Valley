import Foundation
import Network

// Shared contract (PLAN 2.3). W0 owns this file.

enum VerseTiming {
    static let slowAfter: Double = 4     // show "Still working…"
    static let deadline: Double = 10     // give up, show failed + Try again
}

/// Returns `op`'s value, or nil if it has not finished within `seconds`, or nil at once
/// if the calling task is cancelled. Exactly one resume. When it returns, both the work
/// task and the timer are cancelled, so a cancelled view task never waits for the deadline.
func withDeadline<T: Sendable>(_ seconds: Double, _ op: @escaping @Sendable () async -> T?) async -> T? {
    let gate = DeadlineGate<T>()
    return await withTaskCancellationHandler {
        await withCheckedContinuation { (cont: CheckedContinuation<T?, Never>) in
            gate.install(cont)
            let work = Task { gate.finish(await op()) }
            let timer = Task {
                try? await Task.sleep(for: .seconds(seconds))
                gate.finish(nil)
            }
            gate.attach(work: work, timer: timer)
        }
    } onCancel: {
        gate.finish(nil)
    }
}

private final class DeadlineGate<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    private var cont: CheckedContinuation<T?, Never>?
    private var work: Task<Void, Never>?
    private var timer: Task<Void, Never>?

    func install(_ c: CheckedContinuation<T?, Never>) {
        lock.lock()
        if done { lock.unlock(); c.resume(returning: nil); return }   // cancelled before install
        cont = c
        lock.unlock()
    }
    func attach(work w: Task<Void, Never>, timer t: Task<Void, Never>) {
        lock.lock()
        if done { lock.unlock(); w.cancel(); t.cancel(); return }      // finished before attach
        work = w; timer = t
        lock.unlock()
    }
    func finish(_ value: T?) {
        lock.lock()
        guard !done else { lock.unlock(); return }
        done = true
        let c = cont, w = work, t = timer
        cont = nil; work = nil; timer = nil
        lock.unlock()
        t?.cancel()
        w?.cancel()
        c?.resume(returning: value)
    }
}

/// Used only to choose the wording of a failure ("You're offline" vs "Couldn't load").
/// Never used to skip a request.
final class Connectivity: @unchecked Sendable {
    static let shared = Connectivity()
    private let monitor = NWPathMonitor()
    private let lock = NSLock()
    private var satisfied = true
    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            self.lock.lock(); self.satisfied = (path.status == .satisfied); self.lock.unlock()
        }
        monitor.start(queue: DispatchQueue(label: "valley.connectivity"))
    }
    var isOffline: Bool { lock.lock(); defer { lock.unlock() }; return !satisfied }
}
