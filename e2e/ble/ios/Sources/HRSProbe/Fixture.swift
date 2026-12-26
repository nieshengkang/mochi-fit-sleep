import Foundation

extension ReplayProbe.Conditions {
    static var synthetic: Self {
        Self(central: .poweredOn, bluetoothAllowed: true, connectionAllowed: true, readingAllowed: true,
             deviceSelected: true, service: 0x180D, characteristic: 0x2A37,
             notificationsEnabled: true, backgroundCentral: true)
    }
}

/// Same clock, frames and missing final ACK as the Android probe.
package func syntheticReport() throws -> String {
    struct Output: Encodable {
        let source = "SYNTHETIC_ONLY"
        let deviceTest = "NOT_RUN"
        let foreground: ReplayProbe.Summary
    }

    let probe = ReplayProbe()
    guard let session = probe.subscribe(.synthetic, atMS: 0) else {
        throw ReplayError.fixtureRejected
    }
    let frames: [(UInt64, [UInt8])] = [
        (100, [0x00, 0x48]),
        (250, [0x07, 0x2C, 0x01]),
        (500, [0x04, 0x00]),
        (600, [0x02, 0x48]),
        (1000, [0x1E, 0x48, 0x34, 0x12, 0x00, 0x04, 0x80, 0x03]),
        (1300, [0x00, 0x48])
    ]
    for (time, bytes) in frames {
        if let ticket = probe.receive(bytes, for: session, atMS: time), time != 1300 {
            probe.acknowledge(ticket)
        }
    }
    probe.stop(session)
    let encoder = JSONEncoder()
    if #available(iOS 11, macOS 10.13, *) { encoder.outputFormatting = .sortedKeys }
    let output = Output(foreground: probe.report(.foreground))
    return String(decoding: try encoder.encode(output), as: UTF8.self)
}

private enum ReplayError: Error { case fixtureRejected }
