// A2 — Volume change function tests.
//
// One test per test case in the A2 item, with that item's expected values and tolerance
// unchanged, then one test per acceptance criterion.

import XCTest

import VolumePad

private let tolerance = 0.0001

final class VolumeChangeTests: XCTestCase {

    // MARK: - Test cases from the item

    /// Test case "up at right edge": 0.5, +0.1 at position 1.0 → 0.60.
    func testUpAtRightEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: 0.1, sensitivityPosition: 1.0),
            0.60,
            accuracy: tolerance
        )
    }

    /// Test case "up at left edge": 0.5, +0.1 at position 0.0 → 0.52.
    func testUpAtLeftEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: 0.1, sensitivityPosition: 0.0),
            0.52,
            accuracy: tolerance
        )
    }

    /// Test case "down at right edge": 0.5, -0.1 at position 1.0 → 0.40.
    func testDownAtRightEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: -0.1, sensitivityPosition: 1.0),
            0.40,
            accuracy: tolerance
        )
    }

    /// Test case "down at left edge": 0.5, -0.1 at position 0.0 → 0.48.
    func testDownAtLeftEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: -0.1, sensitivityPosition: 0.0),
            0.48,
            accuracy: tolerance
        )
    }

    /// Test case "no movement, left": 0.5, 0 at position 0.0 → 0.50.
    func testNoMovementAtLeftEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: 0, sensitivityPosition: 0.0),
            0.50,
            accuracy: tolerance
        )
    }

    /// Test case "no movement, right": 0.5, 0 at position 1.0 → 0.50.
    func testNoMovementAtRightEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: 0, sensitivityPosition: 1.0),
            0.50,
            accuracy: tolerance
        )
    }

    /// Test case "full swipe, right edge": 0.0, +1.0 at position 1.0 → 1.00.
    func testFullSwipeAtRightEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.0, verticalDelta: 1.0, sensitivityPosition: 1.0),
            1.00,
            accuracy: tolerance
        )
    }

    /// Test case "full swipe, left edge": 0.0, +1.0 at position 0.0 → 0.20.
    func testFullSwipeAtLeftEdge() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.0, verticalDelta: 1.0, sensitivityPosition: 0.0),
            0.20,
            accuracy: tolerance
        )
    }

    /// Test case "clamps at top": 0.9, +0.5 at position 1.0 → 1.00.
    func testClampsAtTop() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.9, verticalDelta: 0.5, sensitivityPosition: 1.0),
            1.00,
            accuracy: tolerance
        )
    }

    /// Test case "clamps at bottom": 0.1, -0.5 at position 1.0 → 0.00.
    func testClampsAtBottom() {
        XCTAssertEqual(
            VolumeChange.newVolume(currentVolume: 0.1, verticalDelta: -0.5, sensitivityPosition: 1.0),
            0.00,
            accuracy: tolerance
        )
    }

    /// Test case "up then down returns to start": 0.5, +0.1 then -0.1 at position 0.3 → 0.50.
    func testUpThenDownReturnsToStart() {
        let afterUp = VolumeChange.newVolume(
            currentVolume: 0.5,
            verticalDelta: 0.1,
            sensitivityPosition: 0.3
        )
        let afterDown = VolumeChange.newVolume(
            currentVolume: afterUp,
            verticalDelta: -0.1,
            sensitivityPosition: 0.3
        )
        XCTAssertEqual(afterDown, 0.50, accuracy: tolerance)
    }

    // MARK: - Acceptance criteria

    /// Criterion 1: moving up raises the volume and moving down lowers it, at every
    /// horizontal position and with room either side.
    func testUpRaisesAndDownLowers() {
        for step in 0...10 {
            let position = Double(step) / 10
            let raised = VolumeChange.newVolume(
                currentVolume: 0.5,
                verticalDelta: 0.05,
                sensitivityPosition: position
            )
            let lowered = VolumeChange.newVolume(
                currentVolume: 0.5,
                verticalDelta: -0.05,
                sensitivityPosition: position
            )
            XCTAssertGreaterThan(raised, 0.5, "up must raise the volume at position \(position)")
            XCTAssertLessThan(lowered, 0.5, "down must lower the volume at position \(position)")
        }
    }

    /// Criterion 2: the same movement at the left edge changes the volume 0.2 times as
    /// much as at the right edge.
    func testLeftEdgeChangesAFifthAsMuchAsRightEdge() {
        let movement = 0.05
        let left = VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: movement, sensitivityPosition: 0.0)
        let right = VolumeChange.newVolume(currentVolume: 0.5, verticalDelta: movement, sensitivityPosition: 1.0)
        XCTAssertEqual(
            left - 0.5,
            (right - 0.5) * Sensitivity.fineGain / Sensitivity.coarseGain,
            accuracy: tolerance
        )
    }

    /// Criterion 3: zero movement leaves an in-range volume unchanged at any horizontal
    /// position.
    func testZeroMovementLeavesVolumeUnchanged() {
        for volumeStep in 0...10 {
            let currentVolume = Double(volumeStep) / 10
            for positionStep in 0...10 {
                let position = Double(positionStep) / 10
                XCTAssertEqual(
                    VolumeChange.newVolume(
                        currentVolume: currentVolume,
                        verticalDelta: 0,
                        sensitivityPosition: position
                    ),
                    currentVolume,
                    accuracy: tolerance,
                    "zero movement changed \(currentVolume) at position \(position)"
                )
            }
        }
    }

    /// Criterion 4: the result is never below 0 or above 1, whatever comes in.
    func testResultStaysInRange() {
        let volumes = [-1.0, 0.0, 0.25, 0.5, 0.75, 1.0, 2.0]
        let movements = [-10.0, -1.0, -0.001, 0, 0.001, 1.0, 10.0]
        let positions = [-1.0, 0.0, 0.3, 0.5, 1.0, 1.5]
        for volume in volumes {
            for movement in movements {
                for position in positions {
                    let result = VolumeChange.newVolume(
                        currentVolume: volume,
                        verticalDelta: movement,
                        sensitivityPosition: position
                    )
                    XCTAssertGreaterThanOrEqual(
                        result, 0,
                        "below 0 for volume \(volume), movement \(movement), position \(position)"
                    )
                    XCTAssertLessThanOrEqual(
                        result, 1,
                        "above 1 for volume \(volume), movement \(movement), position \(position)"
                    )
                }
            }
        }
    }

    /// Criterion 5: the gain is A1's. Every position's change must equal the movement
    /// times ``Sensitivity/gain(for:)`` at that position, so this function cannot carry
    /// its own gain curve or constants.
    func testGainComesFromSensitivity() {
        let movement = 0.05
        for step in 0...100 {
            let position = Double(step) / 100
            let result = VolumeChange.newVolume(
                currentVolume: 0.5,
                verticalDelta: movement,
                sensitivityPosition: position
            )
            XCTAssertEqual(
                result,
                0.5 + movement * Sensitivity.gain(for: position),
                accuracy: tolerance,
                "change at position \(position) must follow Sensitivity.gain(for:)"
            )
        }
    }
}
