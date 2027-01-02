// B2 — Control state and output tests.
//
// One test per test case in the B2 item, with that item's stated inputs and expected values,
// then one test per acceptance criterion, then the three rules from the review follow-up:
// volume reports immediately while the axis lock is inactive, no volume is reported while
// sensitivity changes, and A3 is applied before A2.
//
// A3's axis-lock classifier (AxisLockStateMachine) is the input the control applies first;
// the "A3's first sequence" case drives it through its documented held-back-then-release
// behaviour, so the volume-report sequence below is what that classifier produces.

import Foundation
import Testing

@testable import VolumePad

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

/// Collects what the control reports so a test can assert the whole sequence at once.
private final class Recorder {
    var volumes: [Double] = []
    var sensitivities: [Double] = []
}

@Suite("PadControl — B2 control state and output")
struct PadControlTests {

    // MARK: - Test cases from the item

    /// Test case "start at 0.5, sensitivity at the right edge, vertical +0.1: reports 0.6."
    @Test("Start at 0.5, sensitivity at the right edge, vertical +0.1: reports 0.6")
    func rightEdgeVerticalReports06() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }

        control.handle(MovementEvent(dx: 0, dy: 0.1))

        #expect(rec.volumes.count == 1)
        #expect(isClose(rec.volumes[0], 0.6))
        #expect(isClose(control.volume, 0.6))
    }

    /// Test case "horizontal events only: sensitivity changes and no new volume is reported."
    @Test("Horizontal events only: sensitivity changes, no volume reported")
    func horizontalEventsOnlyChangeSensitivity() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }

        for step in 0..<3 {
            control.handle(MovementEvent(dx: 0.2, dy: 0, timestamp: Double(step) * 0.016))
        }

        #expect(rec.volumes.isEmpty)
        #expect(rec.sensitivities.count == 3)
        #expect(isClose(control.sensitivityPosition, 0.6))
        #expect(isClose(control.volume, 0.5)) // volume untouched by horizontal events
    }

    /// Test case "A3's first sequence: volume is reported only after the pause."
    ///
    /// A sweep from top-right to far-left-middle is horizontal, so no volume is reported.
    /// After a clear pause the drag turns downward; the first downward event is A3's held-back
    /// volume decision, so volume is reported only after that — i.e. only after the pause.
    @Test("A3's first sequence: volume reported only after the pause")
    func a3FirstSequenceReportsVolumeOnlyAfterPause() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }

        // Horizontal sweep: top-right across to the far-left edge. No volume.
        control.handle(MovementEvent(dx: -0.3, dy: 0.0, timestamp: 0.00))
        control.handle(MovementEvent(dx: -0.3, dy: 0.0, timestamp: 0.02))
        #expect(rec.volumes.isEmpty)

        // A clear pause, then a downward drag. The first downward event is the held-back first
        // volume decision of the gesture, so it too reports nothing.
        control.handle(MovementEvent(dx: 0.0, dy: -0.1, timestamp: 0.50))
        #expect(rec.volumes.isEmpty)

        // Only now, after the pause, does the drag report volume. The sweep left the sensitivity
        // at the left edge (0.0), so the fine gain 0.2 scales each -0.1 down by 0.02.
        control.handle(MovementEvent(dx: 0.0, dy: -0.1, timestamp: 0.52))
        control.handle(MovementEvent(dx: 0.0, dy: -0.1, timestamp: 0.54))
        #expect(rec.volumes.count == 2)
        #expect(isClose(rec.volumes[0], 0.48))
        #expect(isClose(rec.volumes[1], 0.46))
    }

    // MARK: - Correction rules from the review

    /// A purely vertical drag from the inactive state reports its FIRST event immediately and
    /// continues reporting every following event (no event held back to the control).
    @Test("A vertical drag from the inactive state reports its first event immediately")
    func verticalDragReportsFromTheFirstEvent() {
        let control = PadControl(volume: 0.0, sensitivityPosition: 1.0) // right edge: +0.1 raises by 0.1
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }

        for step in 0..<3 {
            control.handle(MovementEvent(dx: 0, dy: 0.1, timestamp: Double(step) * 0.016))
        }

        #expect(rec.volumes.count == 3) // first event included, not held back
        #expect(isClose(rec.volumes[0], 0.1))
        #expect(isClose(rec.volumes[1], 0.2))
        #expect(isClose(rec.volumes[2], 0.3))
    }

    /// An event that changes sensitivity reports no volume even when the same event carries a
    /// vertical delta.
    @Test("An event that changes sensitivity reports no volume, even with a vertical delta")
    func sensitivityChangeSuppressesVolumeReport() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }

        // Vertical-dominant (|dy| > |dx|) but dx is large enough to move sensitivity: the
        // sensitivity outcome wins the call and no volume is reported.
        control.handle(MovementEvent(dx: 0.2, dy: 0.3, timestamp: 0))

        #expect(rec.volumes.isEmpty)
        #expect(isClose(control.sensitivityPosition, 0.7)) // sensitivity did change
        #expect(isClose(control.volume, 0.5))              // volume stayed put
    }

    /// The same vertical delta scales with the edge gain, and a sensitivity position never sets
    /// the volume — it only scales the change.
    ///
    /// Right edge is the item's stated test case (0.6). The left-edge value here is 0.52, the
    /// value the accepted A1/A2 work produces (`VolumeChangeTests.testUpAtLeftEdge` = 0.52,
    /// `Sensitivity.fineGain` = 0.2); `Sensitivity` is frozen accepted work this control must not
    /// contradict.
    @Test("sensitivityDoesNotAffectTheCurrentVolume")
    func sensitivityDoesNotAffectTheCurrentVolume() {
        let right = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rightRec = Recorder()
        right.onVolumeChange = { rightRec.volumes.append($0) }
        right.handle(MovementEvent(dx: 0, dy: 0.1))
        #expect(rightRec.volumes.count == 1)
        #expect(isClose(rightRec.volumes[0], 0.6))

        let left = PadControl(volume: 0.5, sensitivityPosition: 0.0)
        let leftRec = Recorder()
        left.onVolumeChange = { leftRec.volumes.append($0) }
        left.handle(MovementEvent(dx: 0, dy: 0.1))
        #expect(leftRec.volumes.count == 1)
        #expect(isClose(leftRec.volumes[0], 0.52))
    }

    // MARK: - Acceptance criteria

    /// Criterion 1: accepts a starting volume, readable before any event is fed in.
    @Test("Accepts a starting volume")
    func acceptsAStartingVolume() {
        #expect(isClose(PadControl(volume: 0.75).volume, 0.75))
        #expect(isClose(PadControl(volume: 0.0).volume, 0.0))
    }

    /// Criterion 4: reported volumes always stay within 0 to 1, clamped at both ends.
    @Test("Reported volumes stay within 0 to 1")
    func reportedVolumesStayInRange() {
        let top = PadControl(volume: 0.9, sensitivityPosition: 1.0)
        let topRec = Recorder()
        top.onVolumeChange = { topRec.volumes.append($0) }
        top.handle(MovementEvent(dx: 0, dy: 5.0)) // would be 5.9 uncapped
        #expect(topRec.volumes == [1.0])
        #expect(top.volume == 1.0)

        let bottom = PadControl(volume: 0.1, sensitivityPosition: 1.0)
        let bottomRec = Recorder()
        bottom.onVolumeChange = { bottomRec.volumes.append($0) }
        bottom.handle(MovementEvent(dx: 0, dy: -5.0)) // would be -4.9 uncapped
        #expect(bottomRec.volumes == [0.0])
        #expect(bottom.volume == 0.0)
    }
}
