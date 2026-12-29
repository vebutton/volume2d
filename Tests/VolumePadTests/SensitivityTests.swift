// A1 — Sensitivity mapping tests.
//
// One test per test case in the A1 item. Tolerance and expected values are the item's,
// unchanged.

import XCTest

import VolumePad

private let tolerance = 0.0001

final class SensitivityTests: XCTestCase {

    /// Test case "right edge is coarse": position 1.0 → gain 1.0.
    func testRightEdgeIsCoarse() {
        XCTAssertEqual(Sensitivity.gain(for: 1.0), 1.0, accuracy: tolerance)
    }

    /// Test case "left edge is fine": position 0.0 → gain 0.2.
    func testLeftEdgeIsFine() {
        XCTAssertEqual(Sensitivity.gain(for: 0.0), 0.2, accuracy: tolerance)
    }

    /// Test case "middle is between": position 0.5 → gain above 0.2 and below 1.0.
    func testMiddleIsBetween() {
        let gain = Sensitivity.gain(for: 0.5)
        XCTAssertGreaterThan(gain, 0.2)
        XCTAssertLessThan(gain, 1.0)
    }

    /// Test case "clamps below range": position -0.5 → gain 0.2.
    func testClampsBelowRange() {
        XCTAssertEqual(Sensitivity.gain(for: -0.5), 0.2, accuracy: tolerance)
    }

    /// Test case "clamps above range": position 1.5 → gain 1.0.
    func testClampsAboveRange() {
        XCTAssertEqual(Sensitivity.gain(for: 1.5), 1.0, accuracy: tolerance)
    }

    /// Test case "rises across the pad": 0.00 to 1.00 in steps of 0.01, each gain
    /// greater than the one before.
    func testRisesAcrossThePad() {
        var previous = Sensitivity.gain(for: 0)
        for step in 1...100 {
            let position = Double(step) / 100
            let gain = Sensitivity.gain(for: position)
            XCTAssertGreaterThan(
                gain,
                previous,
                "gain at \(position) must exceed gain at \(Double(step - 1) / 100)"
            )
            previous = gain
        }
    }
}
