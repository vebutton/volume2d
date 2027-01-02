// D1 — Click-and-drag tests.
//
// One test per test case in the D1 item, with that item's stated inputs and expected results, then
// one test per acceptance criterion, then the mapping and gesture-boundary rules the driver's
// comment documents (the ticket leaves the step sizes and the outside-pad handling to the builder,
// so what it promises is what is pinned here).
//
// Everything runs through a real ``PadControl``: the driver's job is to produce movements, and the
// interesting question is always what the pad ended up doing with them. No live mouse, no window
// and no waiting — positions and timestamps are supplied here, the same rule A3's tests follow.
//
// The item's last step, "the feel check", is D1-check: a human on a real mouse. It is not, and
// cannot be, automated here.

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

@Suite("PadDragDriver — D1 click-and-drag")
struct PadDragDriverTests {

    // MARK: - Test cases from the item

    /// Test case "Simulated vertical drag: volume changes."
    ///
    /// 200-point pad, sensitivity at the right edge (gain 1.0), three steps of 20 points up the
    /// screen. Each step is a tenth of the pad, so each raises the volume by 0.1.
    @Test("Simulated vertical drag: volume changes")
    func verticalDragChangesVolume() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 100, y: 150))
        driver.drag(to: CGPoint(x: 100, y: 130), timestamp: 0.016)
        driver.drag(to: CGPoint(x: 100, y: 110), timestamp: 0.032)
        driver.drag(to: CGPoint(x: 100, y: 90), timestamp: 0.048)
        driver.release()

        #expect(isClose(control.volume, 0.8))
        #expect(isClose(rec.volumes, [0.6, 0.7, 0.8]))
        #expect(rec.sensitivities.isEmpty) // straight up moves nothing sideways
        #expect(isClose(control.sensitivityPosition, 1.0))
    }

    /// Test case "Simulated horizontal drag: sensitivity changes, volume does not."
    ///
    /// The same 200-point pad, dragged across its middle in three 40-point steps: each is a fifth of
    /// the pad's width, so sensitivity climbs 0.2 at a time from the fine (left) edge.
    @Test("Simulated horizontal drag: sensitivity changes, volume does not")
    func horizontalDragChangesSensitivityButNotVolume() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 50, y: 100))
        driver.drag(to: CGPoint(x: 90, y: 100), timestamp: 0.000)
        driver.drag(to: CGPoint(x: 130, y: 100), timestamp: 0.016)
        driver.drag(to: CGPoint(x: 170, y: 100), timestamp: 0.032)
        driver.release()

        #expect(isClose(control.sensitivityPosition, 0.6))
        #expect(isClose(rec.sensitivities, [0.2, 0.4, 0.6]))
        #expect(rec.volumes.isEmpty) // horizontal events never report a volume (B2 criterion 5)
        #expect(isClose(control.volume, 0.5)) // ... and never change it either
    }

    /// Test case "Press without movement: nothing changes."
    ///
    /// A press records the start point and reports nothing; the updates a still button keeps
    /// delivering repeat that same point, and a position that has not moved is not a movement.
    @Test("Press without movement: nothing changes")
    func pressWithoutMovementChangesNothing() {
        let control = PadControl(volume: 0.3, sensitivityPosition: 0.4)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 120, y: 60))
        #expect(driver.isPressed)
        #expect(driver.lastPosition == CGPoint(x: 120, y: 60)) // the start point is recorded

        #expect(driver.drag(to: CGPoint(x: 120, y: 60), timestamp: 0.016) == nil)
        #expect(driver.drag(to: CGPoint(x: 120, y: 60), timestamp: 0.032) == nil)
        driver.release()

        #expect(!driver.isPressed)
        #expect(driver.lastPosition == nil)
        #expect(isClose(control.volume, 0.3))
        #expect(isClose(control.sensitivityPosition, 0.4))
        #expect(rec.volumes.isEmpty)
        #expect(rec.sensitivities.isEmpty)
    }

    /// Test case "Drag past each edge: values stay in range."
    ///
    /// One drag per edge, each one far enough past it that an unclamped mapping would have gone
    /// well outside 0…1. The volume is clamped by B2 (through ``VolumeChange``); the sensitivity
    /// is kept in range by the driver clamping the *position*, so the overshoot never becomes a
    /// delta at all.
    @Test("Drag past each edge: values stay in range")
    func dragPastEachEdgeKeepsValuesInRange() {
        // Past the top edge: counted as half a pad up, so 0.9 + 0.5 = 1.4 before B2's clamp.
        let top = PadControl(volume: 0.9, sensitivityPosition: 1.0)
        let topRec = Recorder()
        top.onVolumeChange = { topRec.volumes.append($0) }
        let up = PadDragDriver(control: top, side: 100)
        up.press(at: CGPoint(x: 50, y: 50))
        up.drag(to: CGPoint(x: 50, y: -400), timestamp: 0.016)
        up.drag(to: CGPoint(x: 50, y: -900), timestamp: 0.032)
        up.release()
        #expect(isClose(top.volume, 1.0))
        #expect(topRec.volumes.allSatisfy { (0...1).contains($0) })

        // Past the bottom edge: half a pad down, so 0.2 - 0.5 = -0.3 before the clamp.
        let bottom = PadControl(volume: 0.2, sensitivityPosition: 1.0)
        let bottomRec = Recorder()
        bottom.onVolumeChange = { bottomRec.volumes.append($0) }
        let down = PadDragDriver(control: bottom, side: 100)
        down.press(at: CGPoint(x: 50, y: 50))
        down.drag(to: CGPoint(x: 50, y: 600), timestamp: 0.016)
        down.drag(to: CGPoint(x: 50, y: 900), timestamp: 0.032)
        down.release()
        #expect(isClose(bottom.volume, 0.0))
        #expect(bottomRec.volumes.allSatisfy { (0...1).contains($0) })

        // Past the left edge: half a pad left, so 0.1 - 0.5 = -0.4 before the clamp.
        let left = PadControl(volume: 0.5, sensitivityPosition: 0.1)
        let leftRec = Recorder()
        left.onSensitivityChange = { leftRec.sensitivities.append($0) }
        let west = PadDragDriver(control: left, side: 100)
        west.press(at: CGPoint(x: 50, y: 50))
        west.drag(to: CGPoint(x: -400, y: 50), timestamp: 0.016)
        west.drag(to: CGPoint(x: -900, y: 50), timestamp: 0.032)
        west.release()
        #expect(isClose(left.sensitivityPosition, 0.0))
        #expect(leftRec.sensitivities.allSatisfy { (0...1).contains($0) })

        // Past the right edge: half a pad right, so 0.9 + 0.5 = 1.4 before the clamp.
        let right = PadControl(volume: 0.5, sensitivityPosition: 0.9)
        let rightRec = Recorder()
        right.onSensitivityChange = { rightRec.sensitivities.append($0) }
        let east = PadDragDriver(control: right, side: 100)
        east.press(at: CGPoint(x: 50, y: 50))
        east.drag(to: CGPoint(x: 600, y: 50), timestamp: 0.016)
        east.drag(to: CGPoint(x: 900, y: 50), timestamp: 0.032)
        east.release()
        #expect(isClose(right.sensitivityPosition, 1.0))
        #expect(rightRec.sensitivities.allSatisfy { (0...1).contains($0) })
    }

    // MARK: - Acceptance criteria

    /// Criterion 1: dragging sideways changes sensitivity, dragging vertically changes volume,
    /// with the axis lock between them.
    ///
    /// A sweep right with a little upward drift, then a turn straight up *while the sweep is still
    /// moving*, then the same upward drag after a pause. Only the last step moves the volume: the
    /// sideways steps are labelled sensitivity, the turn that follows immediately is still held off
    /// by the dwell, and the step after the pause is the lock's held-back first volume decision. So
    /// the volume is reported exactly once, at 0.5 + 0.2 — which also proves it did not move during
    /// the sideways phase at all.
    @Test("Criterion 1: sideways changes sensitivity, vertical changes volume, with axis lock")
    func sidewaysThenVerticalRespectsTheAxisLock() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 100)

        driver.press(at: CGPoint(x: 20, y: 80))
        driver.drag(to: CGPoint(x: 40, y: 79), timestamp: 0.000) // right, slight up: sensitivity
        driver.drag(to: CGPoint(x: 60, y: 78), timestamp: 0.016) // right, slight up: sensitivity
        driver.drag(to: CGPoint(x: 70, y: 60), timestamp: 0.032) // turns upward, still moving right
        driver.drag(to: CGPoint(x: 70, y: 40), timestamp: 0.500) // straight up, after a pause
        driver.drag(to: CGPoint(x: 70, y: 20), timestamp: 0.516) // straight up again
        driver.release()

        #expect(isClose(rec.sensitivities, [0.7, 0.9, 1.0])) // every sideways step landed
        #expect(isClose(rec.volumes, [0.7])) // one volume report, after the pause
        #expect(isClose(control.sensitivityPosition, 1.0))
        #expect(isClose(control.volume, 0.7)) // 0.5 + 0.2 pad heights at the right edge's gain
    }

    /// Criterion 2: pressing the mouse button without moving changes nothing. A button held down
    /// keeps reporting the same position, and a report of a position that has not moved feeds no
    /// movement to the control, so nothing happens between the press and the release.
    @Test("Criterion 2: pressing without moving changes nothing")
    func pressingWithoutMovingChangesNothing() {
        let control = PadControl(volume: 0.6, sensitivityPosition: 0.2)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 30, y: 30))
        driver.drag(to: CGPoint(x: 30, y: 30), timestamp: 0.016)
        driver.drag(to: CGPoint(x: 30, y: 30), timestamp: 0.300)
        driver.release()

        #expect(rec.volumes.isEmpty)
        #expect(rec.sensitivities.isEmpty)
        #expect(isClose(control.volume, 0.6))
        #expect(isClose(control.sensitivityPosition, 0.2))
    }

    /// Criterion 3: a cursor that runs wild — far outside the pad in every direction, in and out —
    /// keeps both values in range after *every* step, and no single step is worth more than one
    /// pad dimension.
    @Test("Criterion 3: a wild cursor keeps both values in range at every step")
    func wildCursorKeepsValuesInRangeAtEveryStep() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let driver = PadDragDriver(control: control, side: 100)
        let path: [CGPoint] = [
            CGPoint(x: -800, y: -600), CGPoint(x: 1200, y: -900), CGPoint(x: 1500, y: 800),
            CGPoint(x: -900, y: 700), CGPoint(x: -30, y: 45), CGPoint(x: 55, y: -10),
            CGPoint(x: 999, y: 999), CGPoint(x: 0, y: 0), CGPoint(x: 40, y: 1200),
        ]

        driver.press(at: CGPoint(x: 50, y: 50))
        for (step, point) in path.enumerated() {
            if let event = driver.drag(to: point, timestamp: Double(step) * 0.02) {
                #expect(abs(event.dx) <= 1) // one step is never worth more than the pad
                #expect(abs(event.dy) <= 1)
            }
            #expect((0...1).contains(control.volume))
            #expect((0...1).contains(control.sensitivityPosition))
        }
        driver.release()
    }

    // MARK: - The mapping the driver defines

    /// Deltas come out in pad measures (`1.0` = one pad dimension), with `dy` positive **up**:
    /// screen y grows downward, so a pointer moving up the screen has to be negated to mean
    /// "raise the volume" to ``VolumeChange``.
    @Test("Deltas are in pad measures and up is positive")
    func deltasAreInPadMeasuresWithUpPositive() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 60, y: 160))

        // 50 points right and 100 points up on a 200-point pad: a quarter across, half up.
        #expect(
            driver.drag(to: CGPoint(x: 110, y: 60), timestamp: 0.016)
                == MovementEvent(dx: 0.25, dy: 0.5, timestamp: 0.016)
        )
        // Back down the same 100 points: the same size, negative, so volume lowers.
        #expect(
            driver.drag(to: CGPoint(x: 110, y: 160), timestamp: 0.032)
                == MovementEvent(dx: 0, dy: -0.5, timestamp: 0.032)
        )
        #expect(driver.lastPosition == CGPoint(x: 110, y: 160))
        driver.release()
    }

    /// Each event is the movement since the previous position, not since the press: a drag that
    /// goes right and then back left produces opposite deltas, so the pad ends where it started.
    @Test("Each delta is measured from the previous position, not the press point")
    func eachDeltaIsRelativeToThePreviousPosition() {
        let control = PadControl(volume: 0.4, sensitivityPosition: 0.5)
        let driver = PadDragDriver(control: control, side: 100)

        driver.press(at: CGPoint(x: 50, y: 50))
        #expect(driver.drag(to: CGPoint(x: 70, y: 50), timestamp: 0.016)?.dx == 0.2)
        #expect(driver.drag(to: CGPoint(x: 30, y: 50), timestamp: 0.032)?.dx == -0.4)
        #expect(driver.drag(to: CGPoint(x: 50, y: 50), timestamp: 0.048)?.dx == 0.2)
        driver.release()

        #expect(isClose(control.sensitivityPosition, 0.5)) // out 0.2, back 0.4, out 0.2
        #expect(isClose(control.volume, 0.4)) // sideways the whole way: the volume never moved
    }

    /// The side length is what makes the feel independent of the pad's size: the same 20-point
    /// drag is a tenth of a 200-point pad and a twentieth of a 400-point pad.
    @Test("The side length normalises the movement")
    func sideLengthNormalisesTheMovement() {
        let small = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let smallDriver = PadDragDriver(control: small, side: 200)
        smallDriver.press(at: CGPoint(x: 100, y: 150))
        #expect(smallDriver.drag(to: CGPoint(x: 100, y: 130), timestamp: 0.016)?.dy == 0.1)
        smallDriver.release()

        let large = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let largeDriver = PadDragDriver(control: large, side: 400)
        largeDriver.press(at: CGPoint(x: 200, y: 300))
        #expect(largeDriver.drag(to: CGPoint(x: 200, y: 280), timestamp: 0.016)?.dy == 0.05)
        largeDriver.release()

        #expect(isClose(small.volume, 0.6))
        #expect(isClose(large.volume, 0.55))
    }

    // MARK: - Movement outside the pad

    /// Off-pad travel holds the values where they were, and a pointer coming back moves from the
    /// edge rather than jumping to wherever the cursor actually went.
    @Test("Off-pad travel holds the values and re-entry moves from the edge")
    func offPadTravelHoldsThenReEntersFromTheEdge() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        let driver = PadDragDriver(control: control, side: 100)

        driver.press(at: CGPoint(x: 50, y: 50))
        driver.drag(to: CGPoint(x: 50, y: -200), timestamp: 0.016) // to the top edge: 0.5 up
        #expect(driver.lastPosition == CGPoint(x: 50, y: 0)) // the edge, not the cursor, is the base
        #expect(isClose(control.volume, 1.0))

        // Further off the pad is not further up the pad: nothing is emitted, so nothing moves.
        #expect(driver.drag(to: CGPoint(x: 50, y: -900), timestamp: 0.032) == nil)
        #expect(isClose(control.volume, 1.0))
        #expect(isClose(rec.volumes, [1.0]))

        // Back in: the movement counts from the top edge, so the volume comes down by half a pad.
        driver.drag(to: CGPoint(x: 50, y: 50), timestamp: 0.048)
        driver.release()

        #expect(isClose(control.volume, 0.5))
        #expect(isClose(rec.volumes, [1.0, 0.5]))
    }

    /// A pad with no width has no measures to divide by, so it produces no movement at all. Below 0
    /// acts as 0, as in ``PadGeometry``.
    @Test("A pad with no side produces no movement")
    func aPadWithNoSideProducesNoMovement() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let driver = PadDragDriver(control: control, side: 0)
        #expect(driver.side == 0)
        #expect(PadDragDriver(control: control, side: -50).side == 0)

        driver.press(at: CGPoint(x: 5, y: 5))
        #expect(driver.drag(to: CGPoint(x: 100, y: 100), timestamp: 0.016) == nil)
        driver.release()

        #expect(isClose(control.volume, 0.5))
        #expect(isClose(control.sensitivityPosition, 0.5))
    }

    // MARK: - Gesture boundaries

    /// A press begins a fresh gesture, so the dwell left over from the previous drag cannot hold
    /// back this one's volume: ``release()`` ends a gesture and ``press(at:)`` starts one, and each
    /// puts the axis lock back where a gesture begins (the two tests after this one pin each half).
    /// Without those resets the vertical step below — 0.048, only 0.032 after the last horizontal
    /// step at 0.016, inside A3's 0.1 dwell — would be labelled sensitivity and the volume would
    /// stay at 0.5.
    @Test("A press begins a fresh gesture")
    func pressBeginsAFreshGesture() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 100)

        driver.press(at: CGPoint(x: 20, y: 50))
        driver.drag(to: CGPoint(x: 50, y: 50), timestamp: 0.000)
        driver.drag(to: CGPoint(x: 80, y: 50), timestamp: 0.016)
        driver.release() // end of the first gesture

        driver.press(at: CGPoint(x: 80, y: 50))
        driver.drag(to: CGPoint(x: 80, y: 30), timestamp: 0.048) // straight up, right away
        driver.release()

        #expect(isClose(rec.sensitivities, [0.8, 1.0])) // the sideways gesture
        #expect(isClose(rec.volumes, [0.7])) // the new gesture's first vertical step reports
        #expect(isClose(control.volume, 0.7))
    }

    /// The press half of that, on its own: a pad control can be fed by more than one input (D3's
    /// arrow keys land on the same control), so a press clears a lock left active by something else.
    /// Without the press's reset this drag's first vertical step is inside the other input's dwell
    /// and reports nothing.
    @Test("A press resets a lock another input left active")
    func pressResetsALockAnotherInputLeftActive() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        // Straight to the control, bypassing the driver: horizontal movement, so the lock is now
        // active and pointing at the horizontal axis.
        control.handle(MovementEvent(dx: 0.3, dy: 0, timestamp: 0.0))

        driver.press(at: CGPoint(x: 100, y: 150))
        driver.drag(to: CGPoint(x: 100, y: 130), timestamp: 0.016) // 0.016 later: inside that dwell
        driver.release()

        #expect(isClose(rec.volumes, [0.6])) // the press cleared the lock, so the volume moved
        #expect(isClose(control.volume, 0.6))
    }

    /// The release half: letting go leaves the lock at its start, so the next thing to move the pad
    /// — another input, or a press much later — is not measured against the drag's last sideways
    /// step. Without the release's reset the vertical event below reports nothing.
    @Test("A release leaves the lock ready for whatever comes next")
    func releaseLeavesTheLockReady() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.7)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 100, y: 150))
        driver.drag(to: CGPoint(x: 130, y: 150), timestamp: 0.000) // sideways: the lock goes horizontal
        driver.drag(to: CGPoint(x: 160, y: 150), timestamp: 0.016)
        driver.release()

        control.handle(MovementEvent(dx: 0, dy: 0.1, timestamp: 0.032)) // another input, straight up

        #expect(isClose(rec.sensitivities, [0.85, 1.0])) // the drag tuned sensitivity to the edge
        #expect(isClose(rec.volumes, [0.6])) // and the vertical event moved the volume from there
    }

    /// A drag with no press in progress is ignored: a stray pointer update must not drive the
    /// volume, and a release with nothing in progress changes nothing either.
    @Test("A drag without a press is ignored")
    func dragWithoutAPressIsIgnored() {
        let control = PadControl(volume: 0.3, sensitivityPosition: 0.4)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        control.onSensitivityChange = { rec.sensitivities.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.release() // nothing to end
        #expect(!driver.isPressed)
        #expect(driver.drag(to: CGPoint(x: 190, y: 20), timestamp: 0.016) == nil)
        driver.release()

        #expect(rec.volumes.isEmpty)
        #expect(rec.sensitivities.isEmpty)
        #expect(isClose(control.volume, 0.3))
        #expect(isClose(control.sensitivityPosition, 0.4))
    }

    /// A press inside a press is ignored, so a duplicated mouse-down cannot re-anchor a drag that
    /// is already under way.
    @Test("A press inside a press does not re-anchor the drag")
    func pressInsideAPressDoesNotReanchor() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 100, y: 150))
        driver.press(at: CGPoint(x: 20, y: 20)) // ignored: the gesture is already going
        #expect(driver.lastPosition == CGPoint(x: 100, y: 150))

        // Measured from the real press point, so a tenth of the pad up, not three quarters.
        #expect(
            driver.drag(to: CGPoint(x: 100, y: 130), timestamp: 0.016)
                == MovementEvent(dx: 0, dy: 0.1, timestamp: 0.016)
        )
        driver.release()
    }

    /// Releasing emits nothing: coming off the button leaves the volume where the last drag step
    /// put it, and a release that arrives twice is still nothing.
    @Test("Releasing moves nothing")
    func releasingMovesNothing() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        control.onVolumeChange = { rec.volumes.append($0) }
        let driver = PadDragDriver(control: control, side: 200)

        driver.press(at: CGPoint(x: 100, y: 150))
        driver.drag(to: CGPoint(x: 100, y: 130), timestamp: 0.016)
        #expect(isClose(rec.volumes, [0.6]))

        driver.release()
        driver.release()

        #expect(isClose(rec.volumes, [0.6])) // no report from letting go
        #expect(isClose(control.volume, 0.6))
        #expect(!driver.isPressed)
        #expect(driver.lastPosition == nil)
    }
}
