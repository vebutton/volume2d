// D3 — Arrow-key tests.
//
// One test per test case in the D3 item, with that item's stated inputs and expected results, then
// one test per acceptance criterion, then the step sizes and the gesture rule the driver's comment
// documents (the item leaves the step sizes to the builder, so what it promises is what is pinned
// here).
//
// Everything runs through a real ``PadControl``: the driver's job is to turn a key into a movement,
// and the interesting question is always what the pad ended up doing with it — which is also the
// only way to check that a volume step is scaled by sensitivity, since that scaling is A1's and A2's
// and lives in the control, not in the driver. No window, no key event and no first responder: a
// press is a call, the same rule D1's and D2's tests follow, and the AppKit layer that turns an
// `NSEvent` into one is compiled but not exercised here.
//
// Expected values are written out rather than computed from the constants, so a changed step size
// shows up as a failing expectation instead of a test that agrees with itself. Sensitive steps are
// products of A1's geometric gain, so they are compared with `isClose` rather than `==`; the values
// B2 clamps to an end are compared exactly, because an end is exactly 0 or 1.
//
// The item's last step, the feel check, is a human on a real keyboard: whether the pad takes the
// keys when it opens, and whether a held key repeats at a sane rate. Neither is automatable here.

import Foundation
import Testing

@testable import VolumePad

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

private func isClose(_ a: [Double], _ b: [Double]) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { isClose($0, $1) }
}

/// Collects what the control reports so a test can assert the whole sequence at once.
private final class Recorder {
    var volumes: [Double] = []
    var sensitivities: [Double] = []
}

private func record(_ control: PadControl, _ rec: Recorder) {
    control.onVolumeChange = { rec.volumes.append($0) }
    control.onSensitivityChange = { rec.sensitivities.append($0) }
}

/// Sets up a pad at a known volume and sensitivity with a key driver on it.
private func pad(
    volume: Double,
    sensitivity position: Double
) -> (control: PadControl, recorder: Recorder, driver: PadKeyDriver) {
    let control = PadControl(volume: volume, sensitivityPosition: position)
    let rec = Recorder()
    record(control, rec)
    return (control, rec, PadKeyDriver(control: control))
}

@Suite("PadKeyDriver — D3 arrow keys")
struct PadKeyDriverTests {

    // MARK: - Test cases from the item

    /// Test case "One up step at the left edge is smaller than one at the right edge."
    ///
    /// Two pads at the same volume, one tuned to the fine (left) edge and one to the coarse (right)
    /// edge, each given a single up press. The scaling is A1's, applied by A2 inside the control, so
    /// the fine step is the driver's step at the left edge's gain of 0.2 and the coarse step is that
    /// same step at the right edge's gain of 1.0 — which makes the coarse one five times the fine
    /// one, the ratio the pad's own gain curve is defined by.
    @Test("One up step at the left edge is smaller than one at the right edge")
    func upStepIsSmallerAtTheLeftEdge() {
        let fine = pad(volume: 0.5, sensitivity: 0.0)
        let coarse = pad(volume: 0.5, sensitivity: 1.0)

        fine.driver.press(.up)
        coarse.driver.press(.up)

        let fineStep = fine.control.volume - 0.5
        let coarseStep = coarse.control.volume - 0.5

        #expect(fineStep < coarseStep) // the item's assertion
        #expect(isClose(fineStep, 0.01)) // 0.05 of a pad height at a gain of 0.2
        #expect(isClose(coarseStep, 0.05)) // ... and at a gain of 1.0
        #expect(isClose(coarseStep / fineStep, Sensitivity.coarseGain / Sensitivity.fineGain))

        // The keys went up, not sideways: neither pad's sensitivity moved or reported.
        #expect(isClose(fine.control.sensitivityPosition, 0.0))
        #expect(isClose(coarse.control.sensitivityPosition, 1.0))
        #expect(fine.recorder.sensitivities.isEmpty)
        #expect(coarse.recorder.sensitivities.isEmpty)
    }

    /// Test case "Up at volume 1 stays at 1."
    ///
    /// Started at the very top, at the coarse edge where a step is biggest, so the clamp is doing the
    /// work rather than the step being small.
    @Test("Up at volume 1 stays at 1")
    func upAtVolumeOneStaysAtOne() {
        let session = pad(volume: 1.0, sensitivity: 1.0)

        session.driver.press(.up)

        #expect(session.control.volume == 1.0)
    }

    /// Test case "Left at position 0 stays at 0."
    ///
    /// Started at the fine edge already. B2 reports only a position it actually changed, so a press
    /// at the edge moves nothing *and* announces nothing.
    @Test("Left at position 0 stays at 0")
    func leftAtPositionZeroStaysAtZero() {
        let session = pad(volume: 0.5, sensitivity: 0.0)

        session.driver.press(.left)

        #expect(session.control.sensitivityPosition == 0.0)
        #expect(session.recorder.sensitivities.isEmpty)
    }

    // MARK: - Acceptance criteria

    /// Criterion 1, first half: "Left and right step the sensitivity."
    ///
    /// Four presses from the middle of the pad, two each way: the position walks out and back by one
    /// twentieth of the pad's width a press. A horizontal press never reports a volume and never
    /// changes it either (B2 criterion 5).
    @Test("Criterion 1: left and right step the sensitivity")
    func leftAndRightStepSensitivity() {
        let session = pad(volume: 0.5, sensitivity: 0.5)

        #expect(isClose(session.driver.press(.right).dx, 0.05))
        #expect(isClose(session.control.sensitivityPosition, 0.55))
        session.driver.press(.right)
        #expect(isClose(session.control.sensitivityPosition, 0.6))
        session.driver.press(.left)
        #expect(isClose(session.control.sensitivityPosition, 0.55))
        session.driver.press(.left)
        #expect(isClose(session.control.sensitivityPosition, 0.5))

        #expect(isClose(session.recorder.sensitivities, [0.55, 0.6, 0.55, 0.5]))
        #expect(session.recorder.volumes.isEmpty) // sideways steps report no volume
        #expect(isClose(session.control.volume, 0.5)) // ... and move none
    }

    /// Criterion 1, second half: "up and down step the volume."
    ///
    /// At the coarse edge, where a step is worth 0.05 of the range: up walks the volume 0.5 → 0.55 →
    /// 0.6, down walks it back. Each new volume is reported, and the sensitivity axis is left alone.
    @Test("Criterion 1: up and down step the volume")
    func upAndDownStepVolume() {
        let session = pad(volume: 0.5, sensitivity: 1.0)

        #expect(isClose(session.driver.press(.up).dy, 0.05)) // up is positive, as MovementEvent has it
        #expect(isClose(session.control.volume, 0.55))
        session.driver.press(.up)
        #expect(isClose(session.control.volume, 0.6))
        session.driver.press(.down)
        #expect(isClose(session.control.volume, 0.55))
        session.driver.press(.down)
        #expect(isClose(session.control.volume, 0.5))

        #expect(isClose(session.recorder.volumes, [0.55, 0.6, 0.55, 0.5]))
        #expect(session.recorder.sensitivities.isEmpty) // up and down move nothing sideways
        #expect(isClose(session.control.sensitivityPosition, 1.0))
    }

    /// Criterion 2: "Volume steps are scaled by sensitivity, so they are smaller at the left edge."
    ///
    /// One up press at each of five positions on an otherwise identical pad. The step grows with
    /// the position, and each one is the driver's step at that position's own gain — read from A1
    /// rather than written out again, which is the point: the driver does no scaling of its own, so
    /// the keys cannot drift from the curve the pad draws its grid from.
    @Test("Criterion 2: volume steps are scaled by sensitivity")
    func volumeStepsScaleWithSensitivity() {
        let positions = [0.0, 0.25, 0.5, 0.75, 1.0]
        var steps: [Double] = []

        for position in positions {
            let session = pad(volume: 0.5, sensitivity: position)
            session.driver.press(.up)
            let step = session.control.volume - 0.5
            steps.append(step)
            #expect(isClose(step, PadKeyDriver.volumeStep * Sensitivity.gain(for: position)))
        }

        // Monotonically bigger going right, from a hundredth of the range to a twentieth.
        #expect(steps == steps.sorted())
        #expect(isClose(steps[0], 0.01))
        #expect(isClose(steps[4], 0.05))
        #expect(steps[0] < steps[1] && steps[1] < steps[4])
    }

    /// Criterion 3: "Steps stop at the ends of each range."
    ///
    /// All four ends, each pressed several times — a press at an end must not overshoot and repeated
    /// presses must not creep past it. Volume is held by ``VolumeChange`` and sensitivity by
    /// ``PadControl``, both inside B2; the driver writes no clamp of its own, which is why pressing
    /// past an end is simply harmless.
    @Test("Criterion 3: steps stop at the ends of each range")
    func stepsStopAtTheEndsOfEachRange() {
        let top = pad(volume: 1.0, sensitivity: 1.0)
        for _ in 0..<5 { top.driver.press(.up) }
        #expect(top.control.volume == 1.0)
        // A press at an end is still a volume event, so B2 re-reports the held value: expected, and
        // what C2 answers by writing the level the device already has.
        #expect(top.recorder.volumes.allSatisfy { $0 == 1.0 })

        let bottom = pad(volume: 0.0, sensitivity: 1.0)
        for _ in 0..<5 { bottom.driver.press(.down) }
        #expect(bottom.control.volume == 0.0)
        #expect(bottom.recorder.volumes.allSatisfy { $0 == 0.0 })

        let right = pad(volume: 0.5, sensitivity: 1.0)
        for _ in 0..<5 { right.driver.press(.right) }
        #expect(right.control.sensitivityPosition == 1.0)
        #expect(right.recorder.sensitivities.isEmpty) // an unchanged position is not announced

        let left = pad(volume: 0.5, sensitivity: 0.0)
        for _ in 0..<5 { left.driver.press(.left) }
        #expect(left.control.sensitivityPosition == 0.0)
        #expect(left.recorder.sensitivities.isEmpty)
    }

    /// Criterion 3, across a whole range: enough presses in one direction reach the end and hold
    /// there, without any reported value leaving 0…1 on the way.
    ///
    /// Twenty presses is twenty twentieths of the range at the coarse edge, so the volume arrives at
    /// the top on the twentieth and stays there; the same at the bottom going down.
    @Test("Criterion 3: a long run of presses reaches an end and holds it")
    func aLongRunHoldsAtTheEnd() {
        let session = pad(volume: 0.0, sensitivity: 1.0)
        for _ in 0..<40 { session.driver.press(.up) }

        #expect(session.control.volume == 1.0)
        #expect(session.recorder.volumes.count == 40)
        #expect(session.recorder.volumes.allSatisfy { $0 >= 0 && $0 <= 1 })
        #expect(isClose(session.recorder.volumes[19], 1.0)) // the twentieth press fills the range

        session.recorder.volumes.removeAll()
        for _ in 0..<40 { session.driver.press(.down) }
        #expect(session.control.volume == 0.0)
        #expect(session.recorder.volumes.allSatisfy { $0 >= 0 && $0 <= 1 })

        // Neither axis left its range at any point in the whole run.
        #expect(session.control.sensitivityPosition == 1.0)
    }

    // MARK: - What one key becomes (the mapping the driver documents)

    /// The four keys, one event each, in the directions the arrows point.
    ///
    /// Up is `+dy` and down `-dy`, the convention ``VolumeChange`` works in, so up raises the volume;
    /// right is `+dx` and left `-dx`, so left walks the position toward 0 (fine) and right toward 1
    /// (coarse). The timestamp on the event is the one the caller supplied — the driver reads no
    /// clock of its own.
    @Test("One press feeds one event, in the direction the arrow points")
    func eachKeyFeedsOneEventInItsOwnDirection() {
        let session = pad(volume: 0.5, sensitivity: 0.5)

        #expect(session.driver.press(.up, timestamp: 1.0) == MovementEvent(dx: 0, dy: 0.05, timestamp: 1.0))
        #expect(session.driver.press(.down, timestamp: 2.0) == MovementEvent(dx: 0, dy: -0.05, timestamp: 2.0))
        #expect(session.driver.press(.right, timestamp: 3.0) == MovementEvent(dx: 0.05, dy: 0, timestamp: 3.0))
        #expect(session.driver.press(.left, timestamp: 4.0) == MovementEvent(dx: -0.05, dy: 0, timestamp: 4.0))

        // A press is never a zero delta and is never dropped: four keys in, four events out.
        #expect(session.recorder.volumes.count == 2)
        #expect(session.recorder.sensitivities.count == 2)
    }

    /// The key codes AppKit reports, listed in the pure core so the mapping is testable at all: left
    /// 123, right 124, down 125, up 126 — see ``PadArrowKey``. Anything else is not an arrow key,
    /// which is what lets the view layer hand escape, space and return back up the responder chain
    /// instead of swallowing them.
    @Test("Only the four arrow key codes are pad keys")
    func arrowKeyCodesMapAndNothingElseDoes() {
        #expect(PadArrowKey(rawValue: 126) == .up)
        #expect(PadArrowKey(rawValue: 125) == .down)
        #expect(PadArrowKey(rawValue: 123) == .left)
        #expect(PadArrowKey(rawValue: 124) == .right)

        #expect(PadArrowKey(rawValue: 53) == nil) // escape
        #expect(PadArrowKey(rawValue: 49) == nil) // space
        #expect(PadArrowKey(rawValue: 122) == nil) // F2, just below the arrow block
        #expect(Set(PadArrowKey.allCases.map(\.rawValue)) == [123, 124, 125, 126])
    }

    // MARK: - Gesture boundaries (the driver's own choice)

    /// Alternating axes works, which is the reason each press is fed as a gesture of one event.
    ///
    /// A left press leaves A3 locked on the horizontal axis, and a vertical press that arrives inside
    /// ``AxisLockStateMachine/horizontalDwell`` — here, the same instant — would be labelled
    /// ``AxisLabel/sensitivity`` and change nothing if the press were part of one long gesture. It is
    /// not, so the up press moves the volume the moment it is pressed. A person driving the pad with
    /// arrow keys alternates axes constantly; this is the test that pins what they get.
    @Test("Switching axes between presses loses no step")
    func alternatingAxesKeepsEveryStep() {
        let session = pad(volume: 0.5, sensitivity: 0.5)

        session.driver.press(.left, timestamp: 0.0)
        session.driver.press(.up, timestamp: 0.0) // same instant: inside the dwell, were there one
        session.driver.press(.right, timestamp: 0.0)
        session.driver.press(.down, timestamp: 0.0)

        #expect(isClose(session.recorder.sensitivities, [0.45, 0.5]))
        #expect(isClose(session.recorder.volumes, [
            0.5 + 0.05 * Sensitivity.gain(for: 0.45), // the up step, taken while the pad was fine
            0.5 + 0.05 * Sensitivity.gain(for: 0.45) - 0.05 * Sensitivity.gain(for: 0.5), // the down step, coarser
        ]))
        // Every press did its work. The sensitivity round trip is exact; the volume one is not,
        // because the two steps were taken at different gains — which is criterion 2, not a stray
        // step lost to the lock.
        #expect(isClose(session.control.sensitivityPosition, 0.5))
        #expect(session.recorder.volumes.count == 2)
        #expect(session.recorder.volumes[0] > 0.5)
        #expect(session.control.volume < 0.5)
    }

    /// A press leaves the control's axis lock back at its start, so an input that arrives without a
    /// gesture boundary of its own is not measured against the key press that came before it.
    ///
    /// The one here is a raw vertical event fed straight to the control, at the same instant as a left
    /// press that would still be holding the lock horizontal if the driver left its own gesture open.
    /// Every real input has a boundary — D1's ``PadDragDriver/press(at:)`` and D2's
    /// ``PadScrollDriver/begin()`` both reset — so this is the safety the second reset buys, not a
    /// path the app is expected to take.
    @Test("A press leaves the lock ready for whatever comes next")
    func aPressLeavesTheLockAtItsStart() {
        let session = pad(volume: 0.5, sensitivity: 0.5)

        session.driver.press(.left, timestamp: 0.0)
        session.control.handle(MovementEvent(dx: 0, dy: 0.05, timestamp: 0.0))

        #expect(isClose(session.control.sensitivityPosition, 0.45)) // the press did its work
        #expect(session.recorder.volumes.count == 1) // and the event after it was a volume event
        #expect(isClose(
            session.control.volume,
            0.5 + 0.05 * Sensitivity.gain(for: 0.45)
        ))
    }

    /// A driver reads no state from the control it was not given and holds no key state of its own, so
    /// a held key — which macOS delivers as repeated presses — steps the pad once per repeat, in
    /// whatever direction is being held, with nothing to settle between repeats.
    ///
    /// Twenty ups from the bottom at the coarse edge is the whole range, one step at a time.
    @Test("A held key repeats as steps, one per press")
    func heldKeyRepeatsAsSteps() {
        let session = pad(volume: 0.0, sensitivity: 1.0)

        for press in 0..<20 {
            session.driver.press(.up, timestamp: Double(press) * 0.02)
        }

        #expect(session.recorder.volumes.count == 20)
        #expect(isClose(session.recorder.volumes[0], 0.05))
        #expect(isClose(session.recorder.volumes[9], 0.5))
        #expect(isClose(session.control.volume, 1.0))
        #expect(session.recorder.sensitivities.isEmpty)
    }
}
