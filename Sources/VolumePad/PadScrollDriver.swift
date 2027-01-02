import Foundation

/// Turns two-finger trackpad scrolling into the events a ``PadControl`` takes (requirement D2).
///
/// This is D2's input logic with no trackpad, no window and no clock in it, in the shape
/// ``PadDragDriver`` gives D1: the caller supplies the scroll deltas and the timestamps, so a test
/// can replay a whole scroll — the moving fingers, the lift and the momentum tail — and the real
/// events arrive from the view layer with nothing to re-learn. What the driver does is deliberately
/// small:
///
/// - ``begin()`` starts a gesture (the fingers are down and moving);
/// - ``scroll(deltaX:deltaY:momentum:naturalScrolling:timestamp:)`` turns one scroll delta into one
///   ``MovementEvent`` and feeds it to ``PadControl/handle(_:)``;
/// - ``end(timestamp:)`` records the lift, which is what opens the momentum window;
/// - ``settle()`` ends the gesture once nothing more is coming.
///
/// Axis lock, sensitivity and volume are B2's, not this type's: it maps deltas to movements and
/// decides nothing about what a delta means, which is what the task asks for ("do NOT reimplement
/// B2's logic"). The one thing it does decide on its own is momentum, because no other layer knows
/// what a lift means.
///
/// ### Which way the deltas point (acceptance criterion 3)
/// The caller hands over the deltas as the system delivers them: AppKit's `scrollingDeltaX` and
/// `scrollingDeltaY`, in points. Two things are known about those numbers from Apple's own
/// documentation of `isDirectionInvertedFromDevice`: the user "may choose to change the scrolling
/// behavior such that it feels like they are moving the content instead of the scroll bar", that
/// choice is applied to the deltas of a scroll event ("the … values are automatically inverted …
/// according to the user's preferences"), and the documented remedy for a use that should not
/// respect it is to "determine when the event has been inverted and compensate by multiplying by
/// `-1` if needed". The same page is the source of the flag this driver takes per event.
///
/// That is the whole of criterion 3, once the two halves are separated:
///
/// - **The compensation for the setting** is Apple's, applied to both axes at once, and is what
///   makes one finger motion mean one thing to the pad whichever setting is on:
///   - `naturalScrolling: true` (setting on, i.e. `isDirectionInvertedFromDevice`) —
///     `dy = -deltaY / side`, `dx = -deltaX / side`
///   - `naturalScrolling: false` (setting off) — `dy = deltaY / side`, `dx = deltaX / side`
///   Multiplying both axes by the same ±1 leaves their relative sizes alone, so A3 classifies a
///   gesture identically whatever the setting is.
/// - **Which way the un-inverted delta points** is the one assumption here. Apple documents the
///   inversion but not that, so this driver takes the frame that agrees with
///   ``MovementEvent``'s own: with the setting off, a `deltaY` is positive when the fingers went
///   **up** and a `deltaX` positive when they went **right**. The consequence, which is what the
///   ticket asks for, is then automatic: after the compensation a step is positive exactly when the
///   fingers went up or right, whichever setting is on, so **fingers moving up always raise the
///   volume** (criterion 3) and the same finger motion produces the *same* ``MovementEvent`` either
///   way round — which is what the tests replay, once per setting.
///
/// The assumption is one sign in ``feed(deltaX:deltaY:naturalScrolling:timestamp:)``, the tests pin
/// which way round it is, and flipping it flips exactly one line: if D2-check finds the pad answers
/// a real trackpad the wrong way up, that line and the deltas in the tests change together, and
/// nothing else in D2 moves with them.
///
/// macOS can set the horizontal direction independently of the vertical one, while AppKit reports
/// one inversion flag per event; the driver follows AppKit and applies the flag to both axes. If
/// the feel check (D2-check) wants the two axes split, that is one more flag on `scroll`, not a
/// change to anything else here.
///
/// ### Momentum (acceptance criterion 2 — builder's choice)
/// After the fingers leave the glass macOS keeps delivering a decaying stream of scroll events, and
/// what to do with them is the item's open decision. **This driver applies the tail, damped**: a
/// momentum delta reaches the control at ``momentumScale`` of its size, halving every
/// ``momentumHalfLife`` after the ``end(timestamp:)`` that lifted the fingers, and nothing at or
/// after ``momentumWindow`` reaches it at all.
///
/// - Not *applied*: a tail followed at full strength is movement the user can no longer feel or
///   stop. The fingers are off the glass, and volume — unlike a page — has nothing to push back, so
///   a hard flick spends part of the range after the gesture is over and the only way to stop it is
///   to scroll back the other way.
/// - Not *ignored*: the tail is real travel from the same gesture. Dropping it stops a scroll dead
///   at the lift, so identical finger travel changes the volume by different amounts depending on
///   how the user happens to let go.
/// - Damped is the middle: the scroll still flows smoothly as the fingers leave, and the
///   carry-over is a bounded fraction of the tail's own travel (about a fifth for the flick the
///   tests replay), so the volume ends where the fingers left it plus a nudge, not where the flick
///   was heading.
///
/// The tail stays inside the same gesture, so the axis lock keeps the axis the scroll chose: a
/// vertical scroll keeps moving the volume while it coasts and a horizontal one keeps moving
/// sensitivity. ``settle()`` — or the window simply running out — ends the gesture, and a momentum
/// delta with no gesture in front of it is not a tail, it is nothing.
///
/// ### Step size (builder's choice)
/// `dx` and `dy` are the deltas divided by ``side``, so `1.0` is one pad dimension and the pad's
/// on-screen size does not change the feel — the same rule ``PadDragDriver`` divides by. Each one is
/// then held to ``maximumDelta``: a dragged pointer cannot cross more than the pad in a step, which
/// is what criterion 1's "behaves the same as dragging" is worth, so a single scroll step bigger
/// than the pad — a coalesced burst, a wheel delta counted in points it does not have — is capped to
/// the same size. ``PadControl`` clamps the *values* in any case; this keeps single *steps*
/// comparable with a drag's. Below ``minimumDelta`` nothing is fed at all: a delta that small cannot
/// be heard, and feeding it would report a volume for it — the last events of a tail would each
/// write to the output device for a change nobody can notice. A delta of exactly zero is dropped for
/// ``PadDragDriver``'s reason as well: a tie counts as horizontal, so feeding a still finger would
/// hold A3's dwell open against the volume that follows.
///
/// ### Gesture boundaries
/// - ``begin()`` emits nothing and resets the control's axis lock, so every scroll starts a fresh
///   gesture, exactly as ``PadDragDriver/press(at:)`` does. A ``begin()`` during the finger phase is
///   ignored: AppKit reports `mayBegin` and then `began` for one touch-down, and the second must not
///   disturb a scroll in progress. One during a tail is not — fingers back on the glass are a new
///   gesture — and drops the coast with it.
/// - ``end(timestamp:)`` emits nothing — lifting the fingers must not move the volume — and opens
///   the momentum window. A second `end` is ignored, so a repeated lift cannot hold that window open.
/// - ``settle()`` emits nothing and puts the lock back at its start, so whatever comes next — a
///   drag, D3's arrow keys, a scroll much later — is not measured against this gesture's last step.
/// - A `scroll` with no gesture in progress starts one, because a scroll wheel reports no phases at
///   all and its first step must still work. A finger delta that arrives while a tail is running
///   starts a *new* gesture and drops the tail: a flick's carry-over can never leak into the next
///   scroll.
///
/// Like ``PadControl`` and ``PadDragDriver``, an instance is expected to be used from one thread at
/// a time: one pointer, one scroll.
public final class PadScrollDriver {

    /// The control these scrolls drive: every event goes to ``PadControl/handle(_:)`` and every
    /// gesture boundary to ``PadControl/reset()``.
    public let control: PadControl

    /// Length of one side of the pad, in the same points the scroll deltas arrive in. Below 0 acts
    /// as 0, as in ``PadGeometry``, and a pad with no side produces no movement. A pad that changes
    /// size gets a new driver.
    public let side: Double

    /// Whether the finger phase is in progress, i.e. between ``begin()`` and ``end(timestamp:)``.
    public private(set) var isScrolling = false

    /// Whether the momentum window is open: the fingers have lifted and a tail may still arrive.
    public private(set) var isCoasting = false

    /// How much of a momentum delta reaches the control, at the moment of the lift. Less than 1
    /// because the tail is movement the user cannot feel, hold back or stop (see the class
    /// comment's momentum section); more than 0 because it is travel the same gesture made.
    public static let momentumScale = 0.5

    /// How long the momentum scale takes to halve, measured from the lift, in the same clock as
    /// ``MovementEvent/timestamp``. A builder's choice for the feel check, like
    /// ``AxisLockStateMachine/horizontalDwell``.
    public static let momentumHalfLife: TimeInterval = 0.2

    /// How long after the lift a momentum delta still counts. Past it the tail is over whatever the
    /// device says next, which also keeps a stalled stream from holding the gesture open forever.
    public static let momentumWindow: TimeInterval = 1.0

    /// A delta smaller than this, in pad measures, is not fed to the control. See the class
    /// comment's step-size section.
    public static let minimumDelta = 0.001

    /// The most one step is worth on either axis, in pad measures: one pad dimension, the largest
    /// movement a drag can produce in a step.
    public static let maximumDelta = 1.0

    /// When the fingers lifted, the origin of the momentum scale. `nil` when no lift is waiting on
    /// a tail.
    private var liftTimestamp: TimeInterval?

    /// Creates a driver for one pad.
    ///
    /// - Parameters:
    ///   - control: the control the scrolls drive (B2).
    ///   - side: the pad's side length in points, the divisor that turns scroll deltas into pad
    ///     measures.
    public init(control: PadControl, side: Double) {
        self.control = control
        self.side = max(side, 0)
    }

    /// A scroll gesture began: the fingers are on the glass and moving.
    ///
    /// Nothing is fed to the control — a touch-down carries no movement — and the control's axis
    /// lock is reset, which is what makes this scroll a fresh gesture rather than a continuation of
    /// whatever moved the pad last, including another input feeding the same control.
    ///
    /// A `begin` inside a scroll is ignored, so AppKit's `mayBegin` followed by its `began` cannot
    /// restart the gesture in progress and drop its axis lock mid-scroll. One during a tail is not:
    /// fingers back on the glass are a new gesture, so the coast left over from the last one is
    /// dropped rather than carried into it.
    public func begin() {
        guard !isScrolling else { return }
        isScrolling = true
        isCoasting = false
        liftTimestamp = nil
        control.reset()
    }

    /// One scroll delta of the gesture in progress.
    ///
    /// - Parameters:
    ///   - deltaX: the horizontal delta as the system delivered it, in the same points as ``side``
    ///     and with the setting's inversion still applied (see the class comment).
    ///   - deltaY: the vertical delta in the same space and convention: positive for fingers moving
    ///     up with *Scroll direction: natural* off and negative for the same motion with it on.
    ///   - momentum: whether this delta is part of the post-lift tail. Pass `true` for the stream
    ///     AppKit reports in `momentumPhase`; a momentum delta with no gesture in front of it is
    ///     ignored.
    ///   - naturalScrolling: the system's scroll-direction setting — AppKit's
    ///     `isDirectionInvertedFromDevice`. `true` (the default, and macOS's default) means the
    ///     deltas have been inverted so scrolling feels like moving the content; `false` means they
    ///     are the scroll bar's own direction, un-inverted. It is a parameter rather than something
    ///     read once at `init` because the system reports it per event, so a change of setting or a
    ///     second device with its own inversion is answered by the deltas that actually arrived.
    ///   - timestamp: when this delta arrived, in the caller's clock. The driver never reads a clock
    ///     of its own: both A3's dwell and the momentum decay are measured from these timestamps.
    /// - Returns: the event fed to the control, or `nil` when nothing was fed — no gesture for a
    ///   tail to belong to, a tail past ``momentumWindow``, a pad with no side, or a delta under
    ///   ``minimumDelta``. Callers normally ignore it; it is here so a caller can check what a delta
    ///   turned into.
    @discardableResult
    public func scroll(
        deltaX: Double,
        deltaY: Double,
        momentum: Bool = false,
        naturalScrolling: Bool = true,
        timestamp: TimeInterval
    ) -> MovementEvent? {
        guard side > 0 else { return nil }

        if momentum {
            // A tail belongs to the gesture that lifted the fingers, and to nothing else.
            guard isCoasting, let lifted = liftTimestamp else { return nil }
            guard timestamp - lifted < Self.momentumWindow else {
                settle() // the window ran out: this is the end of the gesture, not a step of it
                return nil
            }
            let decay = pow(0.5, max(timestamp - lifted, 0) / Self.momentumHalfLife)
            return feed(
                deltaX: deltaX * Self.momentumScale * decay,
                deltaY: deltaY * Self.momentumScale * decay,
                naturalScrolling: naturalScrolling,
                timestamp: timestamp
            )
        }

        // A finger delta with no gesture in front of it begins one — a scroll wheel reports no
        // phases at all — and one that arrives during a tail begins a *new* gesture, dropping the
        // tail on the way in.
        if !isScrolling { begin() }
        return feed(deltaX: deltaX, deltaY: deltaY, naturalScrolling: naturalScrolling, timestamp: timestamp)
    }

    /// The fingers left the glass, so the finger phase is over and the momentum window is open from
    /// `timestamp`.
    ///
    /// Nothing is fed: letting go is not a movement. The gesture itself stays open, because the tail
    /// that follows is the same gesture — that is what lets the axis lock carry the axis the scroll
    /// chose into the coast. An `end` that arrives a second time is ignored, so the first lift's
    /// timestamp is what the decay is measured from.
    public func end(timestamp: TimeInterval) {
        guard isScrolling else { return }
        isScrolling = false
        isCoasting = true
        liftTimestamp = timestamp
    }

    /// The gesture is over: the tail has finished, or the caller knows nothing more is coming
    /// (AppKit reports `momentumPhase == .ended`, or the pad closed under it).
    ///
    /// Nothing is emitted, and the axis lock goes back to its inactive state, ready for whatever
    /// moves the pad next. A `settle` with no gesture in progress is ignored.
    public func settle() {
        guard isScrolling || isCoasting else { return }
        isScrolling = false
        isCoasting = false
        liftTimestamp = nil
        control.reset()
    }

    /// Turns one delta — already damped, if it is a tail's — into a ``MovementEvent`` and feeds it.
    private func feed(
        deltaX: Double,
        deltaY: Double,
        naturalScrolling: Bool,
        timestamp: TimeInterval
    ) -> MovementEvent? {
        // The setting decides whether the deltas need Apple's `-1` compensation; see the class
        // comment's first section. One sign for both axes, so the two stay comparable for A3.
        let sign = naturalScrolling ? -1.0 : 1.0
        let dx = min(max(sign * deltaX / side, -Self.maximumDelta), Self.maximumDelta)
        let dy = min(max(sign * deltaY / side, -Self.maximumDelta), Self.maximumDelta)
        guard max(abs(dx), abs(dy)) >= Self.minimumDelta else { return nil }

        let event = MovementEvent(dx: dx, dy: dy, timestamp: timestamp)
        control.handle(event)
        return event
    }
}
