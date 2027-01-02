import Foundation

/// One of the four arrow keys, as the pad uses it (requirement D3's input).
///
/// The raw values are the virtual key codes AppKit reports in `NSEvent.keyCode` — left 123, right
/// 124, down 125, up 126 — kept here because they are four plain numbers and nothing else: the view
/// layer can hand over `PadArrowKey(rawValue: event.keyCode)` and decide nothing, and the mapping is
/// testable without AppKit, which is what the window-less core is for. A code that is not one of the
/// four arrows maps to `nil`, so every other key (escape, space, return) is left to whoever else is
/// listening.
public enum PadArrowKey: UInt16, CaseIterable, Sendable {

    /// ↑ — raises the volume.
    case up = 126

    /// ↓ — lowers the volume.
    case down = 125

    /// ← — steps sensitivity toward the left (fine) edge.
    case left = 123

    /// → — steps sensitivity toward the right (coarse) edge.
    case right = 124
}

/// Turns arrow keys into the events a ``PadControl`` takes (requirement D3).
///
/// This is D3's input logic with no window, no view and no clock in it, in the shape D1's
/// ``PadDragDriver`` and D2's ``PadScrollDriver`` give their inputs: the caller says which key went
/// down and when, so a test can replay a whole key session while the real key events arrive from the
/// view layer with nothing to re-learn. What the driver does is deliberately one thing:
///
/// - ``press(_:timestamp:)`` turns one arrow key into one ``MovementEvent`` — `±volumeStep` on the
///   vertical axis for up and down, `±sensitivityStep` on the horizontal axis for left and right —
///   and feeds it to ``PadControl/handle(_:)``.
///
/// The axis lock, the sensitivity, the volume and both clamps are B2's, not this type's: it maps
/// keys to movements and decides nothing about what a movement means (the ticket's "feed it events,
/// never reimplement its logic"). It does not even decide the sign of a step: the deltas use
/// ``MovementEvent``'s own conventions, up and right positive, so the pad's existing rules do the
/// rest — a vertical-dominant delta raises or lowers the volume through A2, a horizontal one retunes
/// sensitivity and never reports a volume (B2 criterion 5).
///
/// ### Volume steps are scaled by sensitivity, and not here (acceptance criterion 2)
/// The driver feeds the *same* `dy` whatever the sensitivity is, because ``VolumeChange`` already
/// multiplies a vertical delta by ``Sensitivity/gain(for:)`` at the current position. The step a key
/// produces is therefore ``volumeStep`` × the gain there: 0.01 of the volume range at the left edge,
/// 0.05 at the right, and the ratio between them is exactly A1's `coarseGain / fineGain`. Two things
/// follow from leaving the scaling to A1 rather than multiplying here: the keys can never drift from
/// the curve the pad draws its grid from, and E1's adjustable gains reach the keys with no change to
/// this file.
///
/// ### Step sizes (builder's choice — the item leaves them to the builder)
/// Both are fractions of the pad itself, in the units ``MovementEvent`` measures movement in, so
/// neither depends on the pad's on-screen size — the same freedom D1's and D2's drivers get by
/// dividing by the side.
///
/// - ``volumeStep`` is a twentieth of a pad height. At the coarse (right) edge that is a twentieth
///   of the volume range, so 20 presses cross it: enough that a level is easy to trim and hard to
///   overshoot by accident, which is what keys are for, while a swipe across the pad stays the fast
///   way to cross the whole range. At the fine edge the same press is a hundredth of the range,
///   which is what the fine end of the pad is for.
/// - ``sensitivityStep`` is a twentieth of a pad width, so 20 presses cross the pad, matching the
///   volume axis rather than racing it. A1's gain is geometric in the position, so a constant step of
///   this size multiplies the current gain by 5^0.05 ≈ 1.08 wherever the marker is: every press is
///   the same *proportion* of sensitivity, fine end and coarse end alike, which is what makes a held
///   key feel even instead of accelerating toward the right edge.
///
/// ### Steps stop at the ends (acceptance criterion 3)
/// No clamp is written here, because both ranges are already clamped where B2 applies them:
/// ``VolumeChange`` holds volume to 0…1 and ``PadControl`` holds the sensitivity position to 0…1. A
/// press at an end therefore moves nothing past it and repeated presses are harmless. Two details
/// come with that, both B2's existing behaviour rather than D3's: a sensitivity press at an edge
/// reports nothing (``PadControl`` reports only a position it actually changed) and a volume press at
/// the top or bottom re-reports the held value, which a downstream writer such as
/// ``SystemVolumeConnection`` answers by writing the level it already has.
///
/// ### Each press is its own gesture (builder's choice)
/// The control's axis lock is reset on both sides of every event it is fed. A keystroke carries no
/// sideways jitter to filter, which is what A3's dwell is for, so holding a gesture open across
/// presses would only ever do harm: after a left press, the first up press that arrived inside the
/// dwell would be swallowed whole, and a user alternating between the two axes — the normal way to
/// drive a pad with the keyboard — would find some presses doing nothing. Resetting makes each press
/// one complete single-axis gesture: A3 still labels it (a horizontal press can still never change
/// the volume), but it is never measured against the press before it or against a drag that someone
/// left half-open. See the tests for both halves of this.
///
/// Like ``PadControl``, an instance is expected to be used from one thread at a time: one key
/// window, one driver.
public final class PadKeyDriver {

    /// The control these key presses drive: every event goes to ``PadControl/handle(_:)`` and every
    /// press boundary to ``PadControl/reset()``.
    public let control: PadControl

    /// How far one up or down key press moves the vertical delta, in pad heights: the step A2 then
    /// scales by the gain at the current sensitivity position (see the class comment).
    public static let volumeStep = 0.05

    /// How far one left or right key press moves the horizontal delta, in pad widths: sensitivity is
    /// a position, not a gain, so this is not scaled — the step it produces in *gain* is
    /// proportional wherever it is taken, because A1's curve is geometric.
    public static let sensitivityStep = 0.05

    /// Creates a driver for one pad's keys.
    ///
    /// - Parameter control: the control the key presses drive (B2).
    public init(control: PadControl) {
        self.control = control
    }

    /// One arrow key went down, one step of the pad.
    ///
    /// Up and down step the volume, left and right step the sensitivity, each by the constants above
    /// and each in the direction the arrow points: up raises the volume, down lowers it, left moves
    /// the sensitivity position toward 0 (fine) and right toward 1 (coarse). A press always feeds
    /// exactly one event — a keystroke is never a zero delta to be thrown away — and at the ends of
    /// either ranges B2's clamps hold the value there.
    ///
    /// macOS repeats `keyDown` while a key is held, so a held arrow key arrives here as a stream of
    /// presses at the system's repeat rate and steps the pad at that rate: nothing about a repeat is
    /// special, and the driver keeps no key state of its own to remember one by.
    ///
    /// - Parameters:
    ///   - key: which arrow key went down.
    ///   - timestamp: when it went down, in the caller's clock. The driver never reads a clock of its
    ///     own, as D1's and D2's drivers do not; the event carries the timestamp for whoever reads it
    ///     back, and since each press is a gesture of one event, the dwell A3 measures between events
    ///     never sees two presses to compare.
    /// - Returns: the event fed to the control. It is here so a caller can check what a key turned
    ///   into, which is what the tests assert the sign and size of.
    @discardableResult
    public func press(_ key: PadArrowKey, timestamp: TimeInterval = 0) -> MovementEvent {
        let event: MovementEvent
        switch key {
        case .up:
            event = MovementEvent(dx: 0, dy: Self.volumeStep, timestamp: timestamp)
        case .down:
            event = MovementEvent(dx: 0, dy: -Self.volumeStep, timestamp: timestamp)
        case .right:
            event = MovementEvent(dx: Self.sensitivityStep, dy: 0, timestamp: timestamp)
        case .left:
            event = MovementEvent(dx: -Self.sensitivityStep, dy: 0, timestamp: timestamp)
        }

        // The press, alone in a gesture: see the class comment's gesture section for why the lock is
        // put back at its start on both sides of it rather than left open.
        control.reset()
        control.handle(event)
        control.reset()
        return event
    }
}
