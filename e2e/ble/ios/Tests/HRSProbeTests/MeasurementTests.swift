import XCTest
@testable import HRSProbe

final class MeasurementTests: XCTestCase {
    func testLittleEndianAndOptionalFields() throws {
        let short = try XCTUnwrap(Measurement([0, 0x48]))
        XCTAssertEqual(short.contact, .unsupported)
        XCTAssertEqual(short.bpm, 72)
        XCTAssertNil(short.energyKJ)
        XCTAssertTrue(short.rrTicks.isEmpty)

        let wide = try XCTUnwrap(Measurement([0x1F, 0x2C, 1, 0x34, 0x12, 0, 4, 0x80, 3]))
        XCTAssertEqual(wide.contact, .detected)
        XCTAssertEqual(wide.bpm, 300)
        XCTAssertEqual(wide.energyKJ, 0x1234)
        XCTAssertEqual(wide.rrTicks, [1024, 896])
        XCTAssertEqual(Measurement([4, 0])?.contact, .absent)
    }

    func testEveryFlagsByteAndEveryTruncationOfItsMinimalFrame() {
        for flags in UInt8.min...UInt8.max {
            var bytes = [flags, 0x48]
            if flags & 1 != 0 { bytes.append(0) }
            if flags & 8 != 0 { bytes += [0, 0] }
            if flags & 16 != 0 { bytes += [0x80, 3] }
            let expected = flags < 32 && flags & 6 != 2
            XCTAssertEqual(Measurement(bytes) != nil, expected, "flags=\(flags)")
            for length in 0..<bytes.count {
                XCTAssertNil(Measurement(Array(bytes.prefix(length))))
            }
            XCTAssertNil(Measurement(bytes + [1]))
        }
        XCTAssertNil(Measurement([0x10, 0x48] + Array(repeating: 0, count: 512)))
    }
}
