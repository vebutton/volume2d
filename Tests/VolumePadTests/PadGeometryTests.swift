// B1 — Pad view tests.
//
// One test per test case in the B1 item, then one test per acceptance criterion a test can
// reach. They test the state and geometry the pad view draws from, which is the whole of
// what the view shows: ``PadView`` positions every mark with ``PadGeometry`` and works none
// out itself. What a test cannot check — ink, colour, whether the crowding reads well — is
// for a human, at ``PadPreviewHarness``.
//
// Criterion 1 ("lives in the package and has no system audio dependency") is shown by these
// tests running at all: they are in the package's own test target and reach the pad through
// the module, which imports nothing but Foundation (and SwiftUI in the view file).

import XCTest

import VolumePad

private let tolerance = 0.0001

/// A pad size with easy halves, big enough to be a real pad.
private let side = 200.0

final class PadGeometryTests: XCTestCase {

    // MARK: - Test cases from the item

    /// Test case "grid spacing gets smaller at every step from right to left": every gap
    /// between neighbouring lines is smaller than the gap to the right of it.
    func testGridSpacingGetsSmallerTowardTheLeft() {
        let positions = SensitivityGrid.positions
        XCTAssertGreaterThan(positions.count, 5, "the grid needs enough lines to speak of spacing")

        // Walk from the right edge leftwards, comparing each gap with the one before it.
        var previousGap = positions[positions.count - 1] - positions[positions.count - 2]
        for index in stride(from: positions.count - 2, to: 0, by: -1) {
            let gap = positions[index] - positions[index - 1]
            XCTAssertLessThan(
                gap,
                previousGap,
                "gap ending at position \(positions[index]) (\(gap)) must be smaller than the "
                    + "gap to its right (\(previousGap))"
            )
            previousGap = gap
        }
    }

    /// Test case "volume 0, 0.5 and 1 place the level at the bottom, middle and top".
    func testVolumePlacesTheLevelAtTheBottomMiddleAndTop() {
        let pad = PadGeometry(side: side)
        XCTAssertEqual(
            pad.volumeLevelY(for: 0),
            side,
            accuracy: tolerance,
            "volume 0 must put the level on the bottom edge"
        )
        XCTAssertEqual(
            pad.volumeLevelY(for: 0.5),
            side / 2,
            accuracy: tolerance,
            "volume 0.5 must put the level in the middle"
        )
        XCTAssertEqual(
            pad.volumeLevelY(for: 1),
            0,
            accuracy: tolerance,
            "volume 1 must put the level on the top edge"
        )
    }

    /// Test case "positions 0 and 1 place the marker at the left and right edges".
    func testPositionsPlaceTheMarkerAtTheEdges() {
        let pad = PadGeometry(side: side)
        XCTAssertEqual(
            pad.markerPoint(for: PadState(volume: 0.5, sensitivityPosition: 0)).x,
            0,
            accuracy: tolerance,
            "position 0 must put the marker on the left edge"
        )
        XCTAssertEqual(
            pad.markerPoint(for: PadState(volume: 0.5, sensitivityPosition: 1)).x,
            side,
            accuracy: tolerance,
            "position 1 must put the marker on the right edge"
        )
    }

    // MARK: - Acceptance criteria

    /// Criterion 2: the crowding comes from A1's curve, not from a second curve written in
    /// the grid. Each line stands where crossing the range takes that many pad heights at
    /// its position, and those values step evenly across the pad.
    func testGridLinesSitOnTheSensitivityCurve() {
        let padHeights = SensitivityGrid.linePadHeights
        let positions = SensitivityGrid.positions
        XCTAssertEqual(padHeights.count, positions.count, "every line needs a position")
        XCTAssertGreaterThan(padHeights.count, 1, "the grid needs more than one line")

        for index in 0..<padHeights.count {
            XCTAssertEqual(
                1 / Sensitivity.gain(for: positions[index]),
                padHeights[index],
                accuracy: tolerance,
                "the line at position \(positions[index]) must be where the range takes "
                    + "\(padHeights[index]) pad heights"
            )
            guard index > 0 else { continue }
            XCTAssertEqual(
                padHeights[index - 1] - padHeights[index],
                SensitivityGrid.padHeightStep,
                accuracy: tolerance,
                "neighbouring lines must be one step apart in pad heights"
            )
        }
    }

    /// Criterion 2, read off the pad: the grid runs from the left edge to the right edge in
    /// order, and its drawn positions are the fractions scaled by the pad's side.
    func testGridSpansThePad() {
        let positions = SensitivityGrid.positions
        XCTAssertFalse(positions.isEmpty)
        XCTAssertEqual(positions[0], 0, accuracy: tolerance, "a line must sit on the left edge")
        XCTAssertEqual(
            positions[positions.count - 1],
            1,
            accuracy: tolerance,
            "a line must sit on the right edge"
        )
        for index in 1..<positions.count {
            XCTAssertGreaterThan(
                positions[index],
                positions[index - 1],
                "lines must run left to right without crossing"
            )
        }

        let lines = PadGeometry(side: side).gridLineXs()
        XCTAssertEqual(lines.count, positions.count, "one drawn line per grid position")
        for index in 0..<lines.count {
            XCTAssertEqual(
                lines[index],
                positions[index] * side,
                accuracy: tolerance,
                "drawn line \(index) must be its fraction of the side"
            )
        }
    }

    /// Criterion 3: the level and the marker match the state they are given, along a sweep
    /// of states across the pad.
    func testLevelAndMarkerMatchTheState() {
        let pad = PadGeometry(side: side)
        for step in 0...20 {
            let volume = Double(step) / 20
            let position = Double(20 - step) / 20
            let state = PadState(volume: volume, sensitivityPosition: position)
            let marker = pad.markerPoint(for: state)

            XCTAssertEqual(
                pad.volumeLevelY(for: volume),
                (1 - volume) * side,
                accuracy: tolerance,
                "level for volume \(volume)"
            )
            XCTAssertEqual(
                pad.volumeLevelHeight(for: volume),
                volume * side,
                accuracy: tolerance,
                "filled height for volume \(volume)"
            )
            XCTAssertEqual(
                pad.volumeLevelY(for: volume) + pad.volumeLevelHeight(for: volume),
                side,
                accuracy: tolerance,
                "the band under the level must fill the pad exactly at volume \(volume)"
            )
            XCTAssertEqual(
                marker.x,
                position * side,
                accuracy: tolerance,
                "marker x for sensitivity position \(position)"
            )
            XCTAssertEqual(
                marker.y,
                (1 - volume) * side,
                accuracy: tolerance,
                "the marker must ride the level line at volume \(volume)"
            )
        }
    }

    /// Criterion 3: each mark reads only its own half of the state. Moving sideways along a
    /// level must not move the level, and changing the volume must not move the marker
    /// across the pad.
    func testEachMarkReadsOnlyItsOwnPartOfTheState() {
        let pad = PadGeometry(side: side)
        for step in 0...10 {
            let position = Double(step) / 10
            XCTAssertEqual(
                pad.markerPoint(for: PadState(volume: 0.4, sensitivityPosition: position)).y,
                pad.volumeLevelY(for: 0.4),
                accuracy: tolerance,
                "the level moved while only the sensitivity position changed to \(position)"
            )

            let volume = Double(step) / 10
            XCTAssertEqual(
                pad.markerPoint(for: PadState(volume: volume, sensitivityPosition: 0.7)).x,
                pad.markerX(forSensitivityPosition: 0.7),
                accuracy: tolerance,
                "the marker moved across the pad while only the volume changed to \(volume)"
            )
        }
    }

    /// Criterion 3, off the ends of the range: a state outside 0…1 still draws on the pad,
    /// clamped the way A1 clamps a position and A2 clamps a volume.
    func testOutOfRangeStateDrawsOnThePad() {
        let pad = PadGeometry(side: side)
        XCTAssertEqual(
            pad.volumeLevelY(for: 2),
            0,
            accuracy: tolerance,
            "a volume above 1 must act as the top edge"
        )
        XCTAssertEqual(
            pad.volumeLevelY(for: -1),
            side,
            accuracy: tolerance,
            "a volume below 0 must act as the bottom edge"
        )
        XCTAssertEqual(
            pad.markerPoint(for: PadState(volume: 0.5, sensitivityPosition: -1)).x,
            0,
            accuracy: tolerance,
            "a position below 0 must act as the left edge"
        )
        XCTAssertEqual(
            pad.markerPoint(for: PadState(volume: 0.5, sensitivityPosition: 2)).x,
            side,
            accuracy: tolerance,
            "a position above 1 must act as the right edge"
        )
    }
}
