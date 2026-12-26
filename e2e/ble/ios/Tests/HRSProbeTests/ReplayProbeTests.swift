import Foundation
import XCTest
@testable import HRSProbe

final class ReplayProbeTests: XCTestCase {
    private let frame: [UInt8] = [0, 0x48]

    func testAllPrerequisitesRequiredAndDeniedAttemptsCancelExistingAccess() throws {
        let probe = ReplayProbe()
        XCTAssertNil(probe.subscribe(.init(), atMS: 0))
        let deny: [(inout ReplayProbe.Conditions) -> Void] = [
            { $0.deviceSelected = false }, { $0.bluetoothAllowed = false },
            { $0.connectionAllowed = false }, { $0.readingAllowed = false },
            { $0.service = 0x180F }, { $0.characteristic = 0x2A38 },
            { $0.notificationsEnabled = false }
        ]
        for change in deny {
            var conditions = ReplayProbe.Conditions.synthetic
            let old = try XCTUnwrap(probe.subscribe(conditions, atMS: 0))
            change(&conditions)
            XCTAssertNil(probe.subscribe(conditions, atMS: 0))
            XCTAssertNil(probe.receive(frame, for: old, atMS: 1))
        }
        XCTAssertEqual(probe.report(.foreground).native, 0)
    }

    func testCentralTransitionsAndBackgroundCapabilityFailClosed() throws {
        let probe = ReplayProbe()
        for state in ReplayProbe.CentralState.allCases where state != .poweredOn {
            var conditions = ReplayProbe.Conditions.synthetic
            conditions.central = state
            XCTAssertNil(probe.subscribe(conditions, atMS: 0))
            let initial = try XCTUnwrap(probe.subscribe(.synthetic, atMS: 0))
            probe.centralChanged(to: state)
            probe.centralChanged(to: .poweredOn)
            XCTAssertNil(probe.receive(frame, for: initial, atMS: 1))
        }
        var foregroundOnly = ReplayProbe.Conditions.synthetic
        foregroundOnly.backgroundCentral = false
        let sub = try XCTUnwrap(probe.subscribe(foregroundOnly, atMS: 0))
        probe.enter(.locked, for: sub, atMS: 1)
        probe.enter(.foreground, for: sub, atMS: 2)
        XCTAssertNil(probe.receive(frame, for: sub, atMS: 3))
        XCTAssertEqual(probe.report(.foreground).native, 0)
    }

    func testDisconnectLateACKReconnectAndProcessRecreation() throws {
        let probe = ReplayProbe()
        let first = try XCTUnwrap(probe.subscribe(.synthetic, atMS: 0))
        let lost = try XCTUnwrap(probe.receive(frame, for: first, atMS: 100))
        probe.stop(first)
        XCTAssertNil(probe.receive(frame, for: first, atMS: 101))
        let next = try XCTUnwrap(probe.subscribe(.synthetic, atMS: 30_100))
        probe.stop(first)
        XCTAssertNil(probe.receive(frame, for: first, atMS: 30_101))
        XCTAssertFalse(probe.acknowledge(lost))
        let current = try XCTUnwrap(probe.receive(frame, for: next, atMS: 30_350))
        XCTAssertTrue(probe.acknowledge(current))
        XCTAssertFalse(probe.acknowledge(current))
        let report = probe.report(.foreground)
        XCTAssertNil(report.maxMS)
        XCTAssertEqual(report.firstWaitMS, 100)
        XCTAssertEqual(report.lastSegmentWaitMS, 250)
        XCTAssertEqual(report.native, 2)
        XCTAssertEqual(report.bridge, 1)
        XCTAssertEqual(report.unacknowledged, 1)

        let fresh = ReplayProbe()
        XCTAssertNil(fresh.receive(frame, for: next, atMS: 30_360))
        _ = try XCTUnwrap(fresh.subscribe(.synthetic, atMS: 0))
        XCTAssertNil(fresh.receive(frame, for: next, atMS: 30_370))
        XCTAssertFalse(fresh.acknowledge(lost))
        XCTAssertEqual(fresh.report(.foreground).native, 0)
    }

    func testPhaseBoundariesAndNonMonotonicCallbacks() throws {
        let probe = ReplayProbe()
        let sub = try XCTUnwrap(probe.subscribe(.synthetic, atMS: 5))
        let first = try XCTUnwrap(probe.receive(frame, for: sub, atMS: 10))
        probe.enter(.locked, for: sub, atMS: 20)
        XCTAssertNil(probe.receive(frame, for: sub, atMS: 19))
        XCTAssertTrue(probe.acknowledge(first))
        for t: UInt64 in [30, 40, 60, 90, 130] {
            _ = try XCTUnwrap(probe.receive(frame, for: sub, atMS: t))
        }
        probe.enter(.background, for: sub, atMS: 125)
        _ = try XCTUnwrap(probe.receive(frame, for: sub, atMS: 180))
        probe.enter(.background, for: sub, atMS: 200)
        _ = try XCTUnwrap(probe.receive(frame, for: sub, atMS: 200))
        probe.enter(.foreground, for: sub, atMS: 250)
        _ = try XCTUnwrap(probe.receive(frame, for: sub, atMS: 250))

        XCTAssertEqual(probe.report(.foreground).bridge, 1)
        XCTAssertNil(probe.report(.foreground).maxMS)
        XCTAssertEqual(probe.report(.background).firstWaitMS, 0)
        XCTAssertNil(probe.report(.locked).gaps)
        XCTAssertNil(probe.report(.locked, gapThresholdMS: 0))
        let locked = try XCTUnwrap(probe.report(.locked, gapThresholdMS: 30))
        XCTAssertEqual(locked.native, 6)
        XCTAssertEqual(locked.bridge, 0)
        XCTAssertEqual(locked.firstWaitMS, 10)
        XCTAssertEqual(locked.p50MS, 30)
        XCTAssertEqual(locked.p95MS, 50)
        XCTAssertEqual(locked.maxMS, 50)
        XCTAssertEqual(locked.gaps, 2)
    }

    func testThreeVirtualRoundsDoNotCountThirtySecondDisconnectsAsIntervals() throws {
        let probe = ReplayProbe()
        var clock: UInt64 = 0
        for _ in 0..<3 {
            let token = try XCTUnwrap(probe.subscribe(.synthetic, atMS: clock))
            for stage: ReplayProbe.Phase in [.foreground, .locked] {
                probe.enter(stage, for: token, atMS: clock)
                for _ in 0..<300 {
                    clock += 1_000
                    let receipt = try XCTUnwrap(probe.receive(frame, for: token, atMS: clock))
                    XCTAssertTrue(probe.acknowledge(receipt))
                }
            }
            probe.stop(token)
            clock += 30_000
            XCTAssertNil(probe.receive(frame, for: token, atMS: clock))
        }

        for stage: ReplayProbe.Phase in [.foreground, .locked] {
            let summary = probe.report(stage)
            XCTAssertEqual(summary.native, 900)
            XCTAssertEqual(summary.bridge, 900)
            XCTAssertEqual(summary.maxMS, 1_000)
            XCTAssertEqual(summary.lastSegmentWaitMS, 1_000)
        }
    }

    func testNoContactAndZeroBPMDoNotCrossBridge() throws {
        let probe = ReplayProbe()
        let sub = try XCTUnwrap(probe.subscribe(.synthetic, atMS: 0))
        XCTAssertNil(probe.receive([0x0C, 0x48, 1, 2], for: sub, atMS: 20))
        XCTAssertNil(probe.receive([0x06, 0], for: sub, atMS: 25))
        let stats = probe.report(.foreground)
        XCTAssertEqual(stats.energyPresent, 1)
        XCTAssertEqual(stats.noContact, 1)
        XCTAssertEqual(stats.noReading, 1)
        XCTAssertEqual(stats.native, 0)
        XCTAssertNil(stats.firstWaitMS)
    }

    func testSharedSyntheticVectorContainsOnlyAnonymousStats() throws {
        let data = Data(try syntheticReport().utf8)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(root.keys), ["source", "deviceTest", "foreground"])
        XCTAssertEqual(root["source"] as? String, "SYNTHETIC_ONLY")
        XCTAssertEqual(root["deviceTest"] as? String, "NOT_RUN")
        XCTAssertEqual(root["foreground"] as? [String: Int], [
            "native": 4, "bridge": 3, "unacknowledged": 1, "invalid": 1,
            "noContact": 1, "noReading": 0, "energyPresent": 1,
            "firstWaitMS": 100, "lastSegmentWaitMS": 100, "p50MS": 300,
            "p95MS": 750, "maxMS": 750
        ])
    }
}
