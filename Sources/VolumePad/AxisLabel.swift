import Foundation

/// Which axis a movement event is attributed to once the axis lock has had its say
/// (requirement A3).
///
/// The axis lock (``AxisLockStateMachine``) labels each event with one of these, and B2
/// (``PadControl``) uses the label to decide whether the event touches volume
/// (``.volume``) or sensitivity (``.sensitivity``). Keeping the two apart is what stops
/// horizontal movement changing the volume (the axis-lock rule in the requirement doc).
public enum AxisLabel: Equatable, Sendable {

    /// The event is a volume change: feed the vertical delta to ``VolumeChange`` (A2).
    case volume

    /// The event is a sensitivity change, or is held off from being a volume change: touch
    /// the horizontal position only, never the volume.
    case sensitivity
}
