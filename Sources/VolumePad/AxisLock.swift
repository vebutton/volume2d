import Foundation

/// Axis-lock gesture classifier (requirement A3).
///
/// A pure state machine over ``MovementEvent``s that labels each event ``AxisLabel/volume``
/// or ``AxisLabel/sensitivity`` so horizontal movement never changes the volume:
/// - horizontal-dominant movement labels ``AxisLabel/sensitivity`` and holds the volume lock
///   off, so a diagonal jitter during a horizontal move produces no volume change;
/// - volume changes resume only after the horizontal movement has settled — no horizontal
///   event for ``horizontalDwell`` — and the first volume-labelled event of a gesture is held
///   back (labelled ``AxisLabel/sensitivity``) so a move that is still settling never nudges
///   the volume;
/// - once released, further vertical events in the gesture label ``AxisLabel/volume``.
///
/// ``reset()`` returns the machine to the inactive state (``isActive`` false), which is where
/// a gesture begins. ``classify`` is the only thing that mutates it.
///
/// ### A3 lives here because B2 needs it
/// B2 (``PadControl``) applies A3 before A2 (acceptance criterion 6), so it needs this
/// classifier. Requirement A3 was not yet present in the package when the B2 control was
/// written (it was still the `Draft` item in `docs/session-state.md`), so the classifier is
/// implemented here to the A3 acceptance in `docs/requirements.md`. The dwell and the
/// dominance rule are builder's choices, not fixed by the requirement, and A3 is "the item
/// most likely to need tuning at the feel check."
public struct AxisLockStateMachine {

    /// How long horizontal movement must be quiet before volume changes resume, in the same
    /// clock as ``MovementEvent/timestamp``. A builder's choice for the feel check.
    public static let horizontalDwell: TimeInterval = 0.1

    /// Whether a gesture is in progress. False after ``reset()``; true from the first
    /// classified event of a gesture until the next ``reset()``.
    public private(set) var isActive = false

    /// Which axis the lock currently points at, or ``LockedAxis/none`` before a gesture.
    private enum LockedAxis {
        case none, horizontal, volume
    }

    private var lock: LockedAxis = .none

    /// Timestamp of the most recent horizontal-dominant event, for the dwell check.
    private var lastHorizontalTimestamp: TimeInterval = 0

    /// Whether this gesture has already had its first volume-labelled event held back.
    private var hasReleasedVolume = false

    public init() {}

    /// Returns to the inactive state a gesture starts from.
    public mutating func reset() {
        isActive = false
        lock = .none
        lastHorizontalTimestamp = 0
        hasReleasedVolume = false
    }

    /// Labels one event and advances the lock.
    public mutating func classify(_ event: MovementEvent) -> AxisLabel {
        if !isActive {
            // First event of a gesture: engage the lock with nothing locked yet.
            isActive = true
            lock = .none
            hasReleasedVolume = false
            lastHorizontalTimestamp = event.timestamp
        }

        if abs(event.dx) >= abs(event.dy) {
            // Horizontal-dominant: sensitivity, and the volume lock is held off from here.
            lock = .horizontal
            lastHorizontalTimestamp = event.timestamp
            return .sensitivity
        }

        // Vertical-dominant.
        if lock == .horizontal, event.timestamp - lastHorizontalTimestamp < Self.horizontalDwell {
            // Jitter while, or only just after, horizontal movement: still no volume change.
            return .sensitivity
        }

        if !hasReleasedVolume {
            // The first volume-labelled event of the gesture is held back so a movement that
            // is only just settling never nudges the volume; volume flows from the next one.
            hasReleasedVolume = true
            return .sensitivity
        }

        lock = .volume
        return .volume
    }
}
