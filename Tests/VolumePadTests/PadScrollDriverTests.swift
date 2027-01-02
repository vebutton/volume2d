// D2 — Trackpad two-finger scroll tests.
//
// One test per test case in the D2 item, with that item's stated inputs and expected results, then
// one test per acceptance criterion, then the mapping, momentum and boundary rules the driver's
// comment documents (the item leaves the momentum handling and the sign convention to the builder,
// so what it promises is what is pinned here).
//
// Everything runs through a real ``PadControl``: the driver's job is to turn deltas into movements,
// and the interesting question is always what the pad ended up doing with them. No trackpad, no
// window and no waiting — deltas and timestamps are supplied here, the same rule A3's and D1's
// tests follow. Sequences are replayed the way ``PadDragDriverTests`` replays a drag, including the
// lift and the momentum tail, which are ordinary events with a timestamp like any other.
//
// Delta signs are written the way the system delivers them, which is the point of criterion 3:
// AppKit inverts `scrollingDeltaX`/`scrollingDeltaY` when *Scroll direction: natural* is on, and the
// driver undoes that inversion (see `PadScrollDriver`'s comment for what is documented and what is
// assumed). So one finger motion that is up and right arrives as `deltaY = -20, deltaX = -20` with
// the setting **on** (the default every test here uses unless it says otherwise) and as
// `deltaY = +20, deltaX = +20` with it **off**. What the pad does with them must not change, and
// that is what the both-settings tests assert.
//
// A scroll's decay is a product of powers of a half, so its outcomes are exact only to a few
// decimals: momentum expectations use `isClose` rather than `==`.
//
// The item's last step, "the feel check", is D2-check: a human on a real trackpad. It is not, and
// cannot be, automated here.

import Foundation
import Testing

@testable import VolumePad

private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

private func isClose(_ a: [Double], _ b: [Double]) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { isClose($0, $1) }
}

/// A fed step compared by value rather than bit for bit, for the steps a decay has been through.
private func isClose(_ fed: MovementEvent?, _ expected: MovementEvent) -> Bool {
    guard let fed else { return false }
    return isClose(fed.dx, expected.dx) && isClose(fed.dy, expected.dy) && isClose(fed.timestamp, expected.timestamp)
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

@Suite("PadScrollDriver — D2 trackpad scroll")
struct PadScrollDriverTests {

    // MARK: - Test cases from the item

    /// Test case "Vertical scroll sequence: volume changes."
    ///
    /// A 200-point pad with sensitivity at the coarse edge (gain 1.0), scrolled three times 20
    /// points with the fingers moving up — `-20` because natural scrolling has inverted the delta.
    /// Each step is a tenth of the pad's height, so each raises the volume by 0.1 and reports it.
    @Test("Vertical scroll sequence: volume changes")
    func verticalScrollChangesVolume() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // fingers up
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.032)
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.048)
        driver.settle()

        #expect(isClose(control.volume, 0.8))
        #expect(isClose(rec.volumes, [0.6, 0.7, 0.8]))
        #expect(rec.sensitivities.isEmpty) // straight up moves nothing sideways
        #expect(isClose(control.sensitivityPosition, 1.0))
    }

    /// Test case "Horizontal scroll sequence: sensitivity changes, volume does not."
    ///
    /// The same pad scrolled across its middle three times 40 points with the fingers going right,
    /// which is a negative `deltaX` under natural scrolling. Each step is a fifth of the pad's
    /// width, so sensitivity climbs 0.2 at a time from the fine (left) edge while the volume is
    /// neither reported nor moved.
    @Test("Horizontal scroll sequence: sensitivity changes, volume does not")
    func horizontalScrollChangesSensitivityButNotVolume() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: -40, deltaY: 0, timestamp: 0.000) // fingers right
        driver.scroll(deltaX: -40, deltaY: 0, timestamp: 0.016)
        driver.scroll(deltaX: -40, deltaY: 0, timestamp: 0.032)
        driver.settle()

        #expect(isClose(control.sensitivityPosition, 0.6))
        #expect(isClose(rec.sensitivities, [0.2, 0.4, 0.6]))
        #expect(rec.volumes.isEmpty) // horizontal events never report a volume (B2 criterion 5)
        #expect(isClose(control.volume, 0.5)) // ... and never change it either
    }

    /// Test case "Vertical scroll followed by momentum: matches the chosen momentum handling."
    ///
    /// The chosen handling is *applied, damped*: a momentum delta reaches the control at half its
    /// size (``PadScrollDriver/momentumScale``), halving every ``PadScrollDriver/momentumHalfLife``
    /// after the lift, and nothing at or after ``PadScrollDriver/momentumWindow`` reaches it. The
    /// fingers lift at 0.048, so the tail steps below sit one, two, three and four half-lives after
    /// the lift and carry a scale of 0.25, 0.125, 0.0625 and 0.03125; the last two calls are what
    /// the handling throws away, one for each of its two limits.
    @Test("Vertical scroll followed by momentum: matches the chosen momentum handling")
    func verticalScrollThenMomentumIsDamped() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // 0.6
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.032) // 0.7
        driver.end(timestamp: 0.048) // the fingers leave the glass, still moving
        #expect(!driver.isScrolling)
        #expect(driver.isCoasting)

        // The tail: 100 points a half-life after the lift is worth 25 of them, 0.125 of a pad.
        #expect(
            isClose(
                driver.scroll(deltaX: 0, deltaY: -100, momentum: true, timestamp: 0.248),
                MovementEvent(dx: 0, dy: 0.125, timestamp: 0.248)
            )
        )
        #expect(
            isClose(
                driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 0.448),
                MovementEvent(dx: 0, dy: 0.05, timestamp: 0.448)
            )
        )
        #expect(
            isClose(
                driver.scroll(deltaX: 0, deltaY: -40, momentum: true, timestamp: 0.648),
                MovementEvent(dx: 0, dy: 0.0125, timestamp: 0.648)
            )
        )
        // Four half-lives on, 5 points arrive as 0.156 of one — 0.00078 of a pad, under the floor
        // below which nothing is fed at all rather than a change nobody can hear.
        #expect(driver.scroll(deltaX: 0, deltaY: -5, momentum: true, timestamp: 0.848) == nil)
        // And 1.2 s after the lift the window has run out: the tail is over, and the gesture with it.
        #expect(driver.scroll(deltaX: 0, deltaY: -40, momentum: true, timestamp: 1.248) == nil)
        #expect(!driver.isCoasting)
        #expect(!driver.isScrolling)
        driver.settle() // already over: nothing to end

        #expect(isClose(rec.volumes, [0.6, 0.7, 0.825, 0.875, 0.8875]))
        #expect(isClose(control.volume, 0.8875))

        // What the handling promises: some carry-over, and nowhere near all of it. All five tail
        // deltas together are 265 points of travel, 1.325 pad heights, at finger strength.
        let carried = control.volume - 0.7
        #expect(carried > 0) // applied, not ignored
        #expect(carried < 1.325 / 4) // damped, not applied whole

        // The coast never left the vertical axis it started on.
        #expect(rec.sensitivities.isEmpty)
        #expect(isClose(control.sensitivityPosition, 1.0))
    }

    /// Test case "Fingers moving up raise the volume under both scrolling-direction settings."
    ///
    /// One upward finger motion, replayed through two drivers. With *Scroll direction: natural* on
    /// the system has inverted the delta, so fingers up arrives as `-20`; with the setting off the
    /// same motion arrives as `+20`. Both must raise the volume, and both must produce exactly the
    /// same events — the setting may change the numbers AppKit reports, never what the pad does.
    @Test("Fingers moving up raise the volume under both scrolling-direction settings")
    func fingersUpRaiseTheVolumeUnderBothSettings() {
        let natural = PadControl(volume: 0.4, sensitivityPosition: 1.0)
        let naturalRec = Recorder()
        record(natural, naturalRec)
        let legacy = PadControl(volume: 0.4, sensitivityPosition: 1.0)
        let legacyRec = Recorder()
        record(legacy, legacyRec)
        let naturalDriver = PadScrollDriver(control: natural, side: 200)
        let legacyDriver = PadScrollDriver(control: legacy, side: 200)

        var naturalEvents: [MovementEvent] = []
        var legacyEvents: [MovementEvent] = []

        naturalDriver.begin()
        legacyDriver.begin()
        for stamp in [0.016, 0.032, 0.048] {
            // Setting on: fingers up arrives negative, because AppKit inverted it.
            if let event = naturalDriver.scroll(
                deltaX: 0, deltaY: -20, naturalScrolling: true, timestamp: stamp
            ) {
                naturalEvents.append(event)
            }
            // The same fingers-up motion with the setting off: the sign the other way.
            if let event = legacyDriver.scroll(
                deltaX: 0, deltaY: 20, naturalScrolling: false, timestamp: stamp
            ) {
                legacyEvents.append(event)
            }
        }
        naturalDriver.settle()
        legacyDriver.settle()

        #expect(naturalEvents.count == 3)
        #expect(naturalEvents == legacyEvents) // identical events, setting aside
        #expect(naturalEvents.map(\.dy).allSatisfy { $0 > 0 }) // every event points up

        #expect(isClose(natural.volume, 0.7)) // fingers up raised it, both ways round
        #expect(isClose(legacy.volume, 0.7))
        #expect(natural.volume > 0.4)
        #expect(legacy.volume > 0.4)
        #expect(isClose(naturalRec.volumes, legacyRec.volumes))
    }

    /// Criterion 3 again, this time asking the question the other way round: one and the same
    /// delivered `deltaY` must mean opposite finger motions under the two settings, so the same
    /// numbers cannot raise the volume for both. That is what the compensation is for, and a driver
    /// that ignored the flag would fail here rather than pass for the wrong reason.
    @Test("Criterion 3: the same numbers without the compensation would not match")
    func ignoringTheSettingWouldBeWrong() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        // -20 with the setting on is fingers up: the volume rises.
        #expect(isClose(driver.scroll(deltaX: 0, deltaY: -20, naturalScrolling: true, timestamp: 0.016)?.dy ?? 0, 0.1))
        // The identical -20 with the setting off is fingers *down*: it lowers it again.
        #expect(isClose(driver.scroll(deltaX: 0, deltaY: -20, naturalScrolling: false, timestamp: 0.500)?.dy ?? 0, -0.1))
        driver.settle()

        #expect(isClose(rec.volumes, [0.6, 0.5]))
    }

    // MARK: - Acceptance criteria

    /// Criterion 1: two-finger scrolling behaves the same as dragging, axis lock included.
    ///
    /// One physical finger path — right with a little up, then a turn straight up while the sweep is
    /// still moving, then the same upward move after a pause — replayed twice: as positions through
    /// D1's ``PadDragDriver`` and as deltas through this driver. The movements, the reports and the
    /// final state must match exactly, the dwell-held-back step included.
    @Test("Criterion 1: scrolling does what dragging does, axis lock included")
    func scrollingMatchesDragging() {
        let dragControl = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let dragRec = Recorder()
        record(dragControl, dragRec)
        let scrollControl = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let scrollRec = Recorder()
        record(scrollControl, scrollRec)

        let drag = PadDragDriver(control: dragControl, side: 100)
        let scroll = PadScrollDriver(control: scrollControl, side: 100)
        var dragEvents: [MovementEvent] = []
        var scrollEvents: [MovementEvent] = []

        // The finger path as positions for D1, and as the scroll deltas the same motion reports for
        // D2 (natural scrolling: right and up both arrive negative). The two columns describe one
        // finger going the same way at the same time.
        let path: [(position: CGPoint, deltaX: Double, deltaY: Double, stamp: TimeInterval)] = [
            (CGPoint(x: 40, y: 79), -20, -1, 0.000), // right, a little up
            (CGPoint(x: 60, y: 78), -20, -1, 0.016), // still sweeping right
            (CGPoint(x: 70, y: 60), -10, -18, 0.032), // turning, still moving right
            (CGPoint(x: 70, y: 40), 0, -20, 0.500), // straight up, after a pause
            (CGPoint(x: 70, y: 20), 0, -20, 0.516),
        ]

        drag.press(at: CGPoint(x: 20, y: 80))
        scroll.begin()
        for step in path {
            if let event = drag.drag(to: step.position, timestamp: step.stamp) {
                dragEvents.append(event)
            }
            if let event = scroll.scroll(
                deltaX: step.deltaX, deltaY: step.deltaY, timestamp: step.stamp
            ) {
                scrollEvents.append(event)
            }
        }
        drag.release()
        scroll.settle()

        #expect(dragEvents.count == 5)
        #expect(dragEvents == scrollEvents) // the same movements, from two kinds of input
        #expect(isClose(dragRec.sensitivities, [0.7, 0.9, 1.0])) // every sideways step landed
        #expect(isClose(scrollRec.sensitivities, [0.7, 0.9, 1.0]))
        #expect(isClose(dragRec.volumes, [0.7])) // one volume report, after the pause
        #expect(isClose(scrollRec.volumes, [0.7])) // the turn straight up was held back by the dwell
        #expect(isClose(scrollControl.volume, dragControl.volume))
        #expect(isClose(scrollControl.sensitivityPosition, dragControl.sensitivityPosition))
    }

    /// Criterion 2: the momentum handling is a decision, and this pins what it is worth. A hard
    /// flick — three 40-point steps up, then a decaying stream of ten tail events — carries the
    /// volume on, by a shrinking amount at every step, for a total that is a small fraction of the
    /// tail's own travel and never outside the range the control clamps to.
    @Test("Criterion 2: momentum carries on, decaying, and stays a fraction of the tail")
    func momentumIsAppliedDampedAndBounded() {
        let control = PadControl(volume: 0.1, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -40, timestamp: 0.016) // 0.3
        driver.scroll(deltaX: 0, deltaY: -40, timestamp: 0.032) // 0.5
        driver.scroll(deltaX: 0, deltaY: -40, timestamp: 0.048) // 0.7
        driver.end(timestamp: 0.064)

        // A real tail decays in both ways at once: the device reports smaller deltas, and the
        // driver's own scale shrinks with the time since the lift. `points` is how far the fingers
        // would have gone at finger strength; it arrives inverted, so it is fed as a negative delta.
        let tail: [(points: Double, sinceLift: TimeInterval)] = [
            (40, 0.1), (32, 0.2), (26, 0.3), (21, 0.4), (17, 0.5), (13, 0.6),
            (11, 0.7), (9, 0.8), (7, 0.9), (5, 1.2),
        ]
        var carriedSteps: [Double] = []
        for step in tail {
            if let event = driver.scroll(
                deltaX: 0, deltaY: -step.points, momentum: true, timestamp: 0.064 + step.sinceLift
            ) {
                carriedSteps.append(event.dy)
            }
            #expect((0...1).contains(control.volume)) // damped or not, B2 keeps it in range
        }
        driver.settle()

        // Eight of the ten are fed; the ninth is under the floor and the tenth is past the window.
        #expect(carriedSteps.count == tail.count - 2)
        #expect(zip(carriedSteps, carriedSteps.dropFirst()).allSatisfy { $0 > $1 }) // never grows

        let carried = control.volume - 0.7
        let travel = tail.reduce(0) { $0 + $1.points } / 200 // the same deltas at finger strength
        #expect(carried > 0) // applied, not ignored
        #expect(carried < travel / 4) // damped, not applied whole
        // At the coarse edge one pad height is the whole range, so what was carried is exactly the
        // sum of the steps that were fed: no hidden extra, and nothing lost on the way.
        #expect(isClose(carried, carriedSteps.reduce(0, +)))
        #expect(rec.volumes.count == 3 + carriedSteps.count)
    }

    /// Criterion 3, the horizontal half of it: fingers right coarsen the pad under both settings,
    /// and the volume is untouched either way.
    @Test("Criterion 3: fingers right coarsen under both scrolling-direction settings")
    func fingersRightCoarsenUnderBothSettings() {
        let natural = PadControl(volume: 0.5, sensitivityPosition: 0.4)
        let naturalRec = Recorder()
        record(natural, naturalRec)
        let legacy = PadControl(volume: 0.5, sensitivityPosition: 0.4)
        let legacyRec = Recorder()
        record(legacy, legacyRec)
        let naturalDriver = PadScrollDriver(control: natural, side: 200)
        let legacyDriver = PadScrollDriver(control: legacy, side: 200)

        naturalDriver.begin()
        legacyDriver.begin()
        // Fingers right: negative under natural scrolling, positive with the setting off.
        let naturalEvent = naturalDriver.scroll(deltaX: -20, deltaY: 0, naturalScrolling: true, timestamp: 0.016)
        let legacyEvent = legacyDriver.scroll(deltaX: 20, deltaY: 0, naturalScrolling: false, timestamp: 0.016)
        naturalDriver.settle()
        legacyDriver.settle()

        #expect(isClose(naturalEvent?.dx ?? -1, 0.1)) // right is coarser in both
        #expect(naturalEvent?.dx == legacyEvent?.dx)
        #expect(isClose(natural.sensitivityPosition, 0.5))
        #expect(isClose(legacy.sensitivityPosition, 0.5))
        #expect(isClose(naturalRec.sensitivities, legacyRec.sensitivities))
        #expect(naturalRec.volumes.isEmpty)
        #expect(legacyRec.volumes.isEmpty)
    }

    // MARK: - The mapping the driver defines

    /// Deltas come out in pad measures (`1.0` = one pad dimension), with `dy` positive **up** and
    /// `dx` positive right, whatever signs the system delivered them with.
    @Test("Deltas are in pad measures, up and right positive")
    func deltasAreInPadMeasuresWithUpAndRightPositive() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        // 50 points right and 100 points up on a 200-point pad: a quarter across, half up.
        #expect(
            driver.scroll(deltaX: -50, deltaY: -100, timestamp: 0.016)
                == MovementEvent(dx: 0.25, dy: 0.5, timestamp: 0.016)
        )
        // Back the same way: the same sizes, negative, so volume lowers and sensitivity fine-tunes.
        #expect(
            driver.scroll(deltaX: 50, deltaY: 100, timestamp: 0.032)
                == MovementEvent(dx: -0.25, dy: -0.5, timestamp: 0.032)
        )
        driver.settle()
    }

    /// The side length is what makes the feel independent of the pad's size: the same 20-point
    /// scroll is a tenth of a 200-point pad and a twentieth of a 400-point one.
    @Test("The side length normalises the movement")
    func sideLengthNormalisesTheMovement() {
        let small = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let smallDriver = PadScrollDriver(control: small, side: 200)
        smallDriver.begin()
        #expect(smallDriver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016)?.dy == 0.1)
        smallDriver.settle()

        let large = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let largeDriver = PadScrollDriver(control: large, side: 400)
        largeDriver.begin()
        #expect(largeDriver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016)?.dy == 0.05)
        largeDriver.settle()

        #expect(isClose(small.volume, 0.6))
        #expect(isClose(large.volume, 0.55))
    }

    /// One step is worth at most one pad dimension, which is the most a drag can do in a step, and
    /// is what keeps a scroll "behaving the same as dragging" however wild the delta: both values
    /// stay in range at every step.
    @Test("One step is capped at one pad dimension")
    func oneStepIsCappedAtOnePadDimension() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        // 9000 points is 45 pad dimensions; a coalesced burst is not 45 pads of travel.
        #expect(
            driver.scroll(deltaX: -9000, deltaY: -9000, timestamp: 0.016)
                == MovementEvent(dx: 1.0, dy: 1.0, timestamp: 0.016)
        )
        #expect(
            driver.scroll(deltaX: 9000, deltaY: 9000, timestamp: 0.032)
                == MovementEvent(dx: -1.0, dy: -1.0, timestamp: 0.032)
        )
        driver.settle()

        #expect((0...1).contains(control.volume))
        #expect((0...1).contains(control.sensitivityPosition))
    }

    /// A finger at rest is not a movement: nothing is fed for a delta of zero, nor for one under
    /// ``PadScrollDriver/minimumDelta``. Feeding either would keep telling the axis lock that
    /// horizontal movement is happening — a tie counts as horizontal — delaying the volume after it.
    @Test("A resting finger feeds nothing")
    func aRestingFingerFeedsNothing() {
        let control = PadControl(volume: 0.3, sensitivityPosition: 0.4)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        #expect(driver.scroll(deltaX: 0, deltaY: 0, timestamp: 0.016) == nil)
        #expect(driver.scroll(deltaX: 0, deltaY: -0.1, timestamp: 0.032) == nil) // half a thousandth
        driver.settle()

        #expect(rec.volumes.isEmpty)
        #expect(rec.sensitivities.isEmpty)
        #expect(isClose(control.volume, 0.3))
        #expect(isClose(control.sensitivityPosition, 0.4))
    }

    /// A pad with no width has no measures to divide by, so it produces no movement at all. Below 0
    /// acts as 0, as in ``PadGeometry``.
    @Test("A pad with no side produces no movement")
    func aPadWithNoSideProducesNoMovement() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let driver = PadScrollDriver(control: control, side: 0)
        #expect(driver.side == 0)
        #expect(PadScrollDriver(control: control, side: -50).side == 0)

        driver.begin()
        #expect(driver.scroll(deltaX: -100, deltaY: -100, timestamp: 0.016) == nil)
        driver.end(timestamp: 0.032)
        #expect(driver.scroll(deltaX: -100, deltaY: -100, momentum: true, timestamp: 0.048) == nil)
        driver.settle()

        #expect(isClose(control.volume, 0.5))
        #expect(isClose(control.sensitivityPosition, 0.5))
    }

    // MARK: - Momentum

    /// A tail with no gesture in front of it is not momentum, it is nothing: neither a scroll that
    /// never began nor one that has already settled carries the volume anywhere.
    @Test("Momentum without a scroll is ignored")
    func momentumWithoutAScrollIsIgnored() {
        let control = PadControl(volume: 0.3, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        #expect(driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 0.016) == nil)
        #expect(!driver.isCoasting)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.032) // one real step: 0.4
        driver.end(timestamp: 0.048)
        driver.settle()

        // The gesture is over, so anything that still arrives is not its tail.
        #expect(driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 0.064) == nil)
        driver.settle()

        #expect(isClose(rec.volumes, [0.4]))
        #expect(isClose(control.volume, 0.4))
    }

    /// A tail that runs past ``PadScrollDriver/momentumWindow`` is dropped *and* ends the gesture,
    /// so the scroll that follows is a fresh one and not a coasting gesture's second axis.
    @Test("A tail past the window is dropped and ends the gesture")
    func aTailPastTheWindowEndsTheGesture() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // 0.6
        driver.end(timestamp: 0.032)
        #expect(driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 1.200) == nil)
        #expect(!driver.isCoasting)
        #expect(!driver.isScrolling)

        // A scroll afterwards is a new gesture, so its first vertical step reports at once.
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 1.300)
        driver.settle()

        #expect(isClose(rec.volumes, [0.6, 0.7]))
        #expect(isClose(control.volume, 0.7))
    }

    /// The decay is measured from the *first* lift: a lift that arrives twice cannot hold the window
    /// open, so a tail can never coast on for ever by re-opening it.
    @Test("A second lift does not extend the momentum window")
    func aSecondLiftDoesNotExtendTheWindow() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // 0.6
        driver.end(timestamp: 0.032)
        driver.end(timestamp: 0.500) // ignored: 0.032 stays the origin of the decay

        // One half-life after the first lift, so a quarter of the delta: 80 points become 20.
        #expect(
            isClose(
                driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 0.232),
                MovementEvent(dx: 0, dy: 0.1, timestamp: 0.232)
            )
        )
        driver.settle()

        #expect(isClose(rec.volumes, [0.6, 0.7]))
    }

    /// The coast stays inside its gesture, so the axis the scroll chose holds: a vertical tail right
    /// after a horizontal scroll is fed, and A3 is what stops it moving the volume. And a finger
    /// delta that arrives during a tail is a *new* gesture, with the tail dropped rather than
    /// carried into it.
    @Test("A tail keeps its gesture's axis, and a new scroll drops it")
    func aTailKeepsItsAxisAndANewScrollDropsIt() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 100)

        driver.begin()
        driver.scroll(deltaX: -20, deltaY: 0, timestamp: 0.000) // right, to the coarse edge
        driver.scroll(deltaX: -20, deltaY: 0, timestamp: 0.016) // already at the edge: nothing to report
        driver.end(timestamp: 0.032)

        // A vertical tail 0.032 s after the last horizontal step: inside A3's dwell, so no volume.
        let tail = driver.scroll(deltaX: 0, deltaY: -20, momentum: true, timestamp: 0.064)
        #expect(tail != nil) // it is fed — and the axis lock is what stops it moving the volume
        #expect(rec.volumes.isEmpty)
        #expect(isClose(control.volume, 0.5))

        // Fingers down again: a new gesture, tail dropped, so this volume step reports at once.
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.080)
        #expect(driver.isScrolling)
        #expect(!driver.isCoasting)
        driver.settle()

        #expect(isClose(rec.volumes, [0.7]))
        #expect(isClose(control.volume, 0.7))
    }

    /// ``PadScrollDriver/begin()`` during a tail is a fresh gesture — fingers back on the glass — so
    /// it drops the coast rather than letting it bleed into the new scroll. Without that the old
    /// gesture's tail would keep moving the volume underneath a scroll that has its own axis to
    /// choose, and the decay would still be measured from the first lift.
    @Test("A begin during a tail starts a fresh gesture")
    func beginDuringATailDropsTheCoast() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // 0.6
        driver.end(timestamp: 0.032)
        #expect(driver.isCoasting)

        driver.begin() // fingers down again
        #expect(driver.isScrolling)
        #expect(!driver.isCoasting)

        // The tail that follows belongs to a gesture that is over: 80 points of it carry nothing.
        #expect(driver.scroll(deltaX: 0, deltaY: -80, momentum: true, timestamp: 0.100) == nil)
        // The new scroll's own steps do drive the pad, and report at once on a fresh lock.
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.116) // 0.7
        driver.settle()

        #expect(isClose(rec.volumes, [0.6, 0.7])) // no 0.758 from the dropped tail
        #expect(isClose(control.volume, 0.7))
    }

    // MARK: - Gesture boundaries

    /// ``PadScrollDriver/settle()`` ends a gesture, so the dwell left over from the previous scroll
    /// cannot hold back this one's volume. Without that reset the vertical step below — 0.064, only
    /// 0.048 after the last horizontal step at 0.016, inside A3's 0.1 dwell — would be labelled
    /// sensitivity and the volume would stay at 0.5.
    @Test("A scroll after a settled one is a fresh gesture")
    func aScrollAfterASettledOneIsAFreshGesture() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 100)

        driver.begin()
        driver.scroll(deltaX: -30, deltaY: 0, timestamp: 0.000)
        driver.scroll(deltaX: -30, deltaY: 0, timestamp: 0.016)
        driver.end(timestamp: 0.032)
        driver.settle() // end of the first scroll

        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.064) // no begin: straight to the volume
        driver.settle()

        #expect(isClose(rec.sensitivities, [0.8, 1.0])) // the sideways scroll
        #expect(isClose(rec.volumes, [0.7])) // the new gesture's first vertical step reports
        #expect(isClose(control.volume, 0.7))
    }

    /// The begin half of the same rule, on its own: one control can be fed by more than one input
    /// (D1's drag and D3's arrow keys land on the same control), so ``PadScrollDriver/begin()``
    /// clears a lock something else left active. Without that reset this scroll's first vertical
    /// step is inside the other input's dwell and reports nothing.
    @Test("A begin resets a lock another input left active")
    func beginResetsALockAnotherInputLeftActive() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        // Straight to the control, bypassing the driver: horizontal movement, so the lock is now
        // active and pointing at the horizontal axis.
        control.handle(MovementEvent(dx: 0.3, dy: 0, timestamp: 0.0))

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016) // 0.016 later: inside that dwell
        driver.settle()

        #expect(isClose(rec.volumes, [0.6])) // the begin cleared the lock, so the volume moved
        #expect(isClose(control.volume, 0.6))
    }

    /// The settle half: an ended scroll leaves the lock at its start, so the next thing to move the
    /// pad — another input, or a scroll much later — is not measured against this scroll's last
    /// sideways step. Without the settle's reset the vertical event below reports nothing.
    @Test("A settle leaves the lock ready for whatever comes next")
    func settleLeavesTheLockReady() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 100)

        driver.begin()
        driver.scroll(deltaX: -50, deltaY: 0, timestamp: 0.000) // sideways, to the coarse edge
        driver.settle()

        control.handle(MovementEvent(dx: 0, dy: 0.1, timestamp: 0.032)) // another input, straight up

        #expect(isClose(rec.sensitivities, [1.0])) // the scroll tuned sensitivity to the edge
        #expect(isClose(rec.volumes, [0.6])) // and the vertical event moved the volume from there
    }

    /// A `begin` inside a scroll is ignored, so AppKit's `mayBegin` followed by its `began` cannot
    /// restart a gesture that is already going. The rule is visible in the axis lock: a second begin
    /// would clear it, and the vertical step below — still inside the sideways scroll's dwell — would
    /// then move the volume instead of being held back as sideways scroll's continuation.
    @Test("A begin inside a scroll is ignored")
    func beginInsideAScrollIsIgnored() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 0.5)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 100)

        driver.begin()
        driver.scroll(deltaX: -30, deltaY: 0, timestamp: 0.000) // right, twice: the lock is horizontal
        driver.scroll(deltaX: -30, deltaY: 0, timestamp: 0.016)
        driver.begin() // ignored: the scroll is already going
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.048) // 0.032 later: inside the dwell
        driver.settle()

        #expect(isClose(rec.sensitivities, [0.8, 1.0])) // the sideways scroll, to the coarse edge
        #expect(rec.volumes.isEmpty) // and the upward step held back rather than moving the volume
        #expect(isClose(control.volume, 0.5))
    }

    /// A scroll wheel reports no phases at all, so a delta with no gesture in front of it begins one
    /// rather than being thrown away — and that first step reports, because a fresh gesture's first
    /// vertical event is not held back.
    @Test("A delta with no begin still scrolls")
    func aDeltaWithNoBeginStillScrolls() {
        let control = PadControl(volume: 0.5, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        #expect(!driver.isScrolling)
        #expect(isClose(driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016)?.dy ?? 0, 0.1))
        #expect(driver.isScrolling) // the delta began the gesture itself
        driver.settle()

        #expect(isClose(rec.volumes, [0.6]))
    }

    /// Boundaries move nothing: lifting the fingers reports no volume, and an `end` or `settle` that
    /// arrives with no gesture in progress is ignored rather than pretending to close one.
    @Test("Lifting and settling move nothing")
    func liftingAndSettlingMoveNothing() {
        let control = PadControl(volume: 0.6, sensitivityPosition: 1.0)
        let rec = Recorder()
        record(control, rec)
        let driver = PadScrollDriver(control: control, side: 200)

        driver.end(timestamp: 0.0) // nothing to end
        #expect(!driver.isScrolling)
        #expect(!driver.isCoasting)
        driver.settle() // nothing to settle

        driver.begin()
        driver.scroll(deltaX: 0, deltaY: -20, timestamp: 0.016)
        #expect(isClose(rec.volumes, [0.7]))

        driver.end(timestamp: 0.032)
        driver.end(timestamp: 0.048) // ignored: one lift per gesture
        driver.settle()
        driver.settle() // ignored: already over

        #expect(isClose(rec.volumes, [0.7])) // no report from letting go
        #expect(isClose(control.volume, 0.7))
        #expect(!driver.isScrolling)
        #expect(!driver.isCoasting)
    }
}
