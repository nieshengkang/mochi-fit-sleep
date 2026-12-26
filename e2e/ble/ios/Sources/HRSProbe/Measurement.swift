/// Bluetooth Heart Rate Measurement (0x2A37). Synthetic fixtures only.
/// Keep the decoded fields in memory for validation. Only counts leave the probe.
struct Measurement {
    enum Contact { case unsupported, absent, detected }

    let bpm: UInt16
    let contact: Contact
    let energyKJ: UInt16?
    let rrTicks: [UInt16]  // 1/1024 second

    init?(_ bytes: [UInt8]) {
        guard let flags = bytes.first, flags & 0xE0 == 0, bytes.count <= 512 else { return nil }
        switch flags & 0x06 {
        case 0x00: contact = .unsupported
        case 0x04: contact = .absent
        case 0x06: contact = .detected
        default: return nil  // contact detected without sensor contact support
        }

        var index = 1
        func read16() -> UInt16? {
            guard index + 1 < bytes.count else { return nil }
            defer { index += 2 }
            return UInt16(bytes[index]) | (UInt16(bytes[index + 1]) << 8)
        }

        if flags & 0x01 == 0 {
            guard index < bytes.count else { return nil }
            bpm = UInt16(bytes[index])
            index += 1
        } else {
            guard let value = read16() else { return nil }
            bpm = value
        }

        if flags & 0x08 != 0 {
            guard let value = read16() else { return nil }
            energyKJ = value
        } else {
            energyKJ = nil
        }

        var ticks: [UInt16] = []
        if flags & 0x10 != 0 {
            repeat {
                guard let interval = read16() else { return nil }
                ticks.append(interval)
            } while index < bytes.count
        }
        guard index == bytes.count else { return nil }
        rrTicks = ticks
    }
}
