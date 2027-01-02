import Foundation

/// One movement of the finger/pointer on the pad (requirement A3's input).
///
/// Both deltas are in pad measures so the vertical and horizontal axes are comparable:
/// `1.0` is one full pad dimension. `dy` is positive up (the same convention as
/// ``VolumeChange``'s vertical delta); `dx` is positive right. The timestamp lets the axis
/// lock tell a settled pause from continuous movement. It carries no absolute position —
/// only the movement and when it happened, which is all A3 classifies and all B2 applies.
public struct MovementEvent: Equatable, Sendable {

    /// Horizontal movement, right positive, `1.0` = one pad width.
    public let dx: Double

    /// Vertical movement, up positive, `1.0` = one pad height.
    public let dy: Double

    /// When the movement happened, in whatever clock the caller uses.
    public let timestamp: TimeInterval

    public init(dx: Double, dy: Double, timestamp: TimeInterval = 0) {
        self.dx = dx
        self.dy = dy
        self.timestamp = timestamp
    }
}

/// Reads the raw deltas of a ``MovementEvent`` to decide which axis it is dominantly on,
/// before any lock is applied (requirement A3's input mapping).
///
/// This is the un-locked reading: the taller delta wins. A tie counts as horizontal so an
/// ambiguous, mostly-still event never nudges the volume — matching the axis-lock rule that
/// volume only moves on a clear vertical move. ``AxisLockStateMachine`` builds the dwell and
/// lock behaviour on top of this same reading.
public enum AxisMapping {

    /// The dominant axis of an event's raw deltas.
    public static func label(for event: MovementEvent) -> AxisLabel {
        abs(event.dy) > abs(event.dx) ? .volume : .sensitivity
    }
}
