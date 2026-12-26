/// Serial synthetic event replay. There is no CoreBluetooth, Flutter or storage
/// dependency. A fresh object is required for a different account or process.
final class ReplayProbe {
    enum Phase { case foreground, locked, background }
    enum CentralState: CaseIterable {
        case unknown, resetting, unsupported, unauthorized, poweredOff, poweredOn
    }

    struct Conditions {
        var central: CentralState = .unknown
        var bluetoothAllowed = false
        var connectionAllowed = false
        var readingAllowed = false
        var deviceSelected = false
        var service: UInt16?
        var characteristic: UInt16?
        var notificationsEnabled = false
        var backgroundCentral = false

        var permitsReplay: Bool {
            central == .poweredOn && bluetoothAllowed && connectionAllowed && readingAllowed
                && deviceSelected
                && service == 0x180D && characteristic == 0x2A37 && notificationsEnabled
        }
    }

    // Object identity keeps old callbacks invalid even after a process restart.
    final class Subscription {
        fileprivate let backgroundCentral: Bool
        fileprivate init(_ conditions: Conditions) {
            backgroundCentral = conditions.backgroundCentral
        }
    }

    // No measurement, device identifier or source timestamp crosses the mock bridge.
    final class Receipt {
        fileprivate let subscription: Subscription
        fileprivate let phase: Phase
        fileprivate var acknowledged = false

        fileprivate init(_ subscription: Subscription, phase: Phase) {
            self.subscription = subscription
            self.phase = phase
        }
    }

    private var current: Subscription?
    private var phase: Phase = .foreground
    private var phaseStart: UInt64 = 0
    private var lastEvent: UInt64 = 0
    private var lastValid: UInt64?
    private var totals: [Phase: Counters] = [:]

    /// A denied attempt invalidates the previous session too. No automatic restoration.
    func subscribe(_ conditions: Conditions, atMS: UInt64) -> Subscription? {
        current = nil
        guard conditions.permitsReplay, atMS >= lastEvent else { return nil }
        let subscription = Subscription(conditions)
        current = subscription
        startSegment(.foreground, atMS: atMS)
        return subscription
    }

    /// A simulated central-manager state change cannot restore prior authorizations.
    func centralChanged(to state: CentralState) {
        if state != .poweredOn { current = nil }
    }

    /// Disconnect, state restoration or permission withdrawal closes this subscription.
    func stop(_ subscription: Subscription) {
        if subscription === current { current = nil }
    }

    func enter(_ next: Phase, for subscription: Subscription, atMS: UInt64) {
        guard subscription === current, atMS >= lastEvent else { return }
        guard next == .foreground || subscription.backgroundCentral else {
            stop(subscription)
            return
        }
        lastEvent = atMS
        if next != phase { startSegment(next, atMS: atMS) }
    }

    private func startSegment(_ next: Phase, atMS: UInt64) {
        phase = next
        phaseStart = atMS
        lastEvent = atMS
        lastValid = nil
    }

    /// Returns an ACK ticket only for a usable reading. Times are simulated
    /// monotonic receiver milliseconds, not sensor timestamps or wall clock.
    func receive(_ bytes: [UInt8], for subscription: Subscription, atMS: UInt64) -> Receipt? {
        guard subscription === current, atMS >= lastEvent else { return nil }
        lastEvent = atMS
        guard let reading = Measurement(bytes) else {
            totals[phase, default: Counters()].invalid += 1
            return nil
        }
        if reading.energyKJ != nil { totals[phase, default: Counters()].energyPresent += 1 }
        guard reading.contact != .absent else {
            totals[phase, default: Counters()].noContact += 1
            return nil
        }
        guard reading.bpm > 0 else {
            totals[phase, default: Counters()].noReading += 1
            return nil
        }
        totals[phase, default: Counters()].record(atMS, prior: lastValid, start: phaseStart)
        lastValid = atMS
        return Receipt(subscription, phase: phase)
    }

    @discardableResult
    func acknowledge(_ receipt: Receipt) -> Bool {
        guard receipt.subscription === current, !receipt.acknowledged else { return false }
        receipt.acknowledged = true
        totals[receipt.phase, default: Counters()].bridge += 1
        return true
    }

    func report(_ phase: Phase) -> Summary { makeReport(phase, gapThresholdMS: nil) }

    func report(_ phase: Phase, gapThresholdMS: UInt64) -> Summary? {
        guard gapThresholdMS > 0 else { return nil }
        return makeReport(phase, gapThresholdMS: gapThresholdMS)
    }

    private func makeReport(_ phase: Phase, gapThresholdMS: UInt64?) -> Summary {
        let stats = totals[phase] ?? Counters()
        let sorted = stats.intervals.sorted()
        // Nearest-rank percentiles. No interpolation across phase or session boundaries.
        func percentile(_ p: Int) -> UInt64? {
            guard !sorted.isEmpty else { return nil }
            return sorted[(p * sorted.count - 1) / 100]
        }
        return Summary(
            native: stats.native, bridge: stats.bridge, unacknowledged: stats.native - stats.bridge,
            invalid: stats.invalid, noContact: stats.noContact, noReading: stats.noReading,
            energyPresent: stats.energyPresent, firstWaitMS: stats.firstWait,
            lastSegmentWaitMS: stats.lastSegmentWait, p50MS: percentile(50),
            p95MS: percentile(95), maxMS: sorted.last, gapThresholdMS: gapThresholdMS,
            gaps: gapThresholdMS.map { limit in sorted.filter { $0 > limit }.count }
        )
    }

    private struct Counters {
        var native = 0, bridge = 0, invalid = 0, noContact = 0, noReading = 0, energyPresent = 0
        var firstWait: UInt64?
        var lastSegmentWait: UInt64?
        var intervals: [UInt64] = []

        mutating func record(_ time: UInt64, prior: UInt64?, start: UInt64) {
            native += 1
            if let prior {
                intervals.append(time - prior)
            } else {
                if firstWait == nil { firstWait = time - start }
                lastSegmentWait = time - start
            }
        }
    }

    struct Summary: Encodable {
        let native, bridge, unacknowledged: Int
        let invalid, noContact, noReading, energyPresent: Int
        let firstWaitMS, lastSegmentWaitMS, p50MS, p95MS, maxMS, gapThresholdMS: UInt64?
        let gaps: Int?
    }
}
