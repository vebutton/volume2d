import Foundation

/// The pad's control state and output (requirement B2).
///
/// ``PadControl`` holds the current volume and sensitivity, takes ``MovementEvent``s, and
/// reports each new volume to whoever is watching. It knows nothing about system audio,
/// gestures or views, so it drives the pad with no UI (acceptance criterion 2): feed events
/// in, read volume out.
///
/// For every event it applies **A3 (the axis lock) before A2 (the volume function)**
/// (acceptance criterion 6): ``AxisLockStateMachine`` decides which axis the event belongs to
/// first, and ``VolumeChange`` is consulted only once the event is known to be a volume
/// change. From that ordering fall the three rules this control is written to:
///
/// - **Volume reports immediately while the lock is inactive** (criterion 3). The lock holds
///   back the first volume-labelled event of a gesture, but that hold-back belongs to input
///   wiring, not to the control. So while the lock is inactive a vertical event changes the
///   volume and reports it on its very first occurrence. Once the lock is active (mid
///   gesture) the control reports only for events the lock labels ``AxisLabel/volume``.
/// - **No volume is reported while sensitivity changes.** If one event both moves sensitivity
///   and carries a vertical delta, the sensitivity outcome is decided first and the call then
///   reports no volume.
/// - **Horizontal events change sensitivity and never report a volume** (criterion 5).
///
/// Reported volumes always stay within 0…1 (criterion 4): they are produced by
/// ``VolumeChange``, which clamps to that range.
public final class PadControl {

    /// Current volume, 0…1. The starting value is the one passed to `init`
    /// (acceptance criterion 1).
    public private(set) var volume: Double

    /// Current sensitivity as a horizontal position, 0 = left edge (fine), 1 = right edge
    /// (coarse) — the same position ``Sensitivity`` maps to a gain.
    public private(set) var sensitivityPosition: Double

    /// Called with each new volume, always 0…1, after a vertical movement changes it.
    public var onVolumeChange: ((Double) -> Void)?

    /// Called with the new sensitivity position each time a horizontal movement changes it.
    public var onSensitivityChange: ((Double) -> Void)?

    /// The axis lock (A3) this control applies before A2.
    private var stateMachine = AxisLockStateMachine()

    /// Creates a control at a starting volume and sensitivity.
    ///
    /// - Parameters:
    ///   - volume: starting volume, accepted as given (criterion 1); the reported volumes it
    ///     later emits are clamped to 0…1.
    ///   - sensitivityPosition: starting horizontal position, 0 = left edge, 1 = right edge.
    public init(volume: Double = 0, sensitivityPosition: Double = 0.5) {
        self.volume = volume
        self.sensitivityPosition = sensitivityPosition
    }

    /// Ends any gesture in progress, returning the axis lock to its inactive start state. The
    /// held volume and sensitivity are kept.
    public func reset() {
        stateMachine.reset()
    }

    /// Applies one movement event: A3 first, then — for a volume change — A2, reporting the
    /// new volume if and only if the event is a volume change that does not also move
    /// sensitivity.
    public func handle(_ event: MovementEvent) {
        // A3 first (criterion 6): the axis lock labels the event and advances its state. Its
        // label is authoritative while a gesture is active.
        let wasActive = stateMachine.isActive
        let decision = stateMachine.classify(event)

        // While the lock is inactive, a vertical-dominant event is a volume event from its very
        // first occurrence, before the lock's held-back initial decision (criterion 3). While
        // active, only events the lock labels `.volume` are volume events.
        let isVolumeEvent: Bool
        if wasActive {
            isVolumeEvent = decision == .volume
        } else {
            isVolumeEvent = AxisMapping.label(for: event) == .volume
        }

        if isVolumeEvent {
            // The sensitivity outcome is decided before any volume report is emitted: if this
            // same event moves the sensitivity, it is a sensitivity change and reports no volume.
            if changeSensitivity(byHorizontalDelta: event.dx) {
                return
            }

            // A2, only now that the event is known to be a volume change. The result is clamped
            // to 0…1, so reported volumes are always in range (criterion 4).
            let newVolume = VolumeChange.newVolume(
                currentVolume: volume,
                verticalDelta: event.dy,
                sensitivityPosition: sensitivityPosition
            )
            volume = newVolume
            onVolumeChange?(newVolume)
        } else {
            // Sensitivity axis: horizontal movement tunes sensitivity and never reports a
            // volume (criterion 5).
            changeSensitivity(byHorizontalDelta: event.dx)
        }
    }

    /// Moves the sensitivity by a horizontal delta, clamped to 0…1.
    ///
    /// - Returns: `true` if the position actually changed (so the caller must not report a
    ///   volume for the same event), `false` if the delta moved nothing (a zero delta, or a
    ///   delta already pinned at an edge).
    @discardableResult
    private func changeSensitivity(byHorizontalDelta dx: Double) -> Bool {
        let updated = min(max(sensitivityPosition + dx, 0), 1)
        guard updated != sensitivityPosition else { return false }
        sensitivityPosition = updated
        onSensitivityChange?(updated)
        return true
    }
}
