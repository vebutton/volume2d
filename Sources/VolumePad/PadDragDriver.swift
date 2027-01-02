import Foundation

/// Turns a mouse click-and-drag into the events a ``PadControl`` takes (requirement D1).
///
/// This is D1's input logic with no mouse, no window and no clock in it: the caller supplies the
/// pointer positions and the timestamps, the same rule A3 sets for ``MovementEvent``. A test can
/// therefore replay a whole drag, and the real gestures arrive from the view layer with nothing to
/// re-learn. What the driver does is deliberately small:
///
/// - ``press(at:)`` records where the button went down and begins a gesture;
/// - ``drag(to:timestamp:)`` turns a new position into one ``MovementEvent`` — the *movement*
///   since the last position, in pad measures — and feeds it to ``PadControl/handle(_:)``;
/// - ``release()`` ends the gesture.
///
/// Axis lock, sensitivity and volume are B2's, not this type's: it maps positions to deltas and
/// decides nothing about what a delta means (the ticket's "do NOT reimplement B2's logic").
///
/// ### Delta mapping (builder's choice — the item leaves step sizes to the builder)
/// A position is a point in the pad's own space: origin at the top-left, x to the right, y down,
/// one `side` to a corner — the space ``PadGeometry`` draws in and the space a SwiftUI gesture
/// reports in. From the last position the driver acted on to the new one:
///
/// - `dx = (x - lastX) / side`, so `1.0` is one pad width, the unit ``MovementEvent`` asks for;
/// - `dy = -(y - lastY) / side`, **flipped**, because screen y grows downward while
///   ``MovementEvent``'s `dy` is positive *up* — the convention ``VolumeChange`` works in, so
///   moving the pointer up the screen raises the volume.
///
/// Each event carries the movement since the previous position rather than since the press: the
/// press point is only where the gesture began, and ``MovementEvent`` deliberately carries no
/// absolute position. Dividing by ``side`` is what makes the pad's on-screen size irrelevant to
/// the feel — 20 points is a fifth of a 100-point pad and a twentieth of a 400-point pad, and the
/// pad moves the same fraction of the range either way.
///
/// ### Movement outside the pad (builder's choice)
/// A dragged mouse leaves the pad constantly, so the driver pulls every position *into* the pad's
/// square before it works out the movement. That gives three properties:
///
/// - off-pad travel stops counting as movement, so a pointer that wanders 2000 points past the
///   right edge holds sensitivity where it was instead of slamming it to the edge;
/// - a pointer coming back moves from the edge, not from wherever it actually went, so nothing
///   jumps on re-entry;
/// - every event's movement is at most one pad dimension, i.e. `dx` and `dy` are both in `-1…1`
///   however wild the cursor is.
///
/// Values therefore stay in range from both sides: the deltas can never be wild, and
/// ``PadControl`` still clamps volume to 0…1 (through ``VolumeChange``) and sensitivity to 0…1
/// (acceptance criterion 3). The rejected alternative was to let positions run unbounded and rely
/// on B2's clamps alone. That keeps the *values* in range too, but it counts off-pad travel as
/// movement: dragging far off the right edge pins sensitivity at 1.0 and the return trip then has
/// to cross the whole pad before anything happens again. Clamping the position keeps the ratio
/// between hand movement and pad movement honest.
///
/// ### Gesture boundaries (builder's choice)
/// - ``press(at:)`` emits nothing, so pressing without moving changes nothing (acceptance
///   criterion 2). It does reset the control's axis lock, so every press starts a fresh gesture: a
///   lock still holding the *previous* drag's horizontal dwell must not hold back *this* drag's
///   volume.
/// - ``release()`` emits nothing either — lifting the button must not move the volume — and resets
///   the lock again, so nothing is left mid-gesture.
/// - ``drag(to:timestamp:)`` and ``release()`` without a press are ignored: a pad that has not been
///   pressed has no gesture to move, and a stray update must not drive the volume.
/// - ``press(at:)`` inside a press is ignored too, so a duplicated down cannot re-anchor a drag in
///   progress.
/// - A position equal to the last one produces no event at all. A still cursor is not a movement,
///   and feeding zero deltas would keep telling the axis lock that horizontal movement is
///   happening, delaying the volume that follows.
///
/// Like ``PadControl``, an instance is expected to be used from one thread at a time: one pointer,
/// one drag.
public final class PadDragDriver {

    /// The control this drag drives: every event goes to ``PadControl/handle(_:)`` and every
    /// gesture boundary to ``PadControl/reset()``.
    public let control: PadControl

    /// Length of one side of the pad, in the same points positions arrive in. Below 0 acts as 0,
    /// as in ``PadGeometry``, and a pad with no side produces no movement. A pad that changes size
    /// gets a new driver.
    public let side: Double

    /// Whether the button is down, i.e. between ``press(at:)`` and ``release()``.
    public private(set) var isPressed = false

    /// The position the drag last acted on, in the pad's own space and therefore always inside
    /// `0…side`. `nil` when no press is in progress.
    public private(set) var lastPosition: CGPoint?

    /// Creates a driver for one pad.
    ///
    /// - Parameters:
    ///   - control: the control the drags drive (B2).
    ///   - side: the pad's side length in points, the divisor that turns pointer movement into
    ///     pad measures.
    public init(control: PadControl, side: Double) {
        self.control = control
        self.side = max(side, 0)
    }

    /// The button went down at `location`, beginning a gesture.
    ///
    /// Nothing is fed to the control: a press carries no movement, so a press with no drag after
    /// it changes neither volume nor sensitivity (acceptance criterion 2). The control's axis lock is
    /// reset, which is what makes this press the start of a new gesture — including when whatever
    /// ended the last gesture, or something else feeding the same control, left the lock part-way.
    public func press(at location: CGPoint) {
        guard !isPressed else { return }
        isPressed = true
        lastPosition = inside(location)
        control.reset()
    }

    /// The pointer reached `location`, one step of the gesture in progress.
    ///
    /// - Parameters:
    ///   - location: the new position, in the same points as ``side`` — the caller's coordinate
    ///     space, so anywhere the pointer reaches, including outside the pad.
    ///   - timestamp: when this position arrived, in the caller's clock. The driver never reads a
    ///     clock of its own; the axis lock's dwell is measured from these timestamps alone.
    /// - Returns: the event fed to the control, or `nil` when nothing was fed — no press in
    ///   progress, a pad with no side, or a position that has not moved. Callers normally ignore
    ///   it; it is here so a caller can check what a position pair turned into.
    @discardableResult
    public func drag(to location: CGPoint, timestamp: TimeInterval) -> MovementEvent? {
        guard isPressed, let last = lastPosition, side > 0 else { return nil }

        let position = inside(location)
        let dx = Double(position.x - last.x) / side
        let dy = -Double(position.y - last.y) / side
        guard dx != 0 || dy != 0 else { return nil }

        // The clamped position becomes the reference for the next step, which is what makes a
        // re-entry from outside the pad move from the edge instead of jumping.
        lastPosition = position
        let event = MovementEvent(dx: dx, dy: dy, timestamp: timestamp)
        control.handle(event)
        return event
    }

    /// The button came up, ending the gesture. No movement is emitted, so releasing cannot change
    /// the volume; the axis lock goes back to its inactive state, ready for the next press.
    public func release() {
        guard isPressed else { return }
        isPressed = false
        lastPosition = nil
        control.reset()
    }

    /// Pulls a position into the pad's square, `0…side` on both axes (see the class comment for
    /// why the position, and not the delta, is what gets clamped).
    private func inside(_ location: CGPoint) -> CGPoint {
        let limit = CGFloat(side)
        return CGPoint(x: min(max(location.x, 0), limit), y: min(max(location.y, 0), limit))
    }
}
