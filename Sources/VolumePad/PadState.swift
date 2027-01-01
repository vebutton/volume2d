import Foundation

/// What the pad view draws (requirement B1).
///
/// The pad view holds no positions of its own: it is drawn entirely from this struct, via
/// ``PadGeometry``. Keeping the state separate from the view is what lets `swift test`
/// check the drawing (acceptance criterion 1) and what lets B2 drive the pad without a
/// window.
///
/// The state knows nothing about audio, gestures or timestamps — it is two numbers: how
/// loud the pad is, and where across the pad it is. Holding them and turning events into
/// changes to them is B2's job.
///
/// Values outside 0…1 are allowed in and pulled into range where they are drawn, in
/// ``PadGeometry``, the same way A1 clamps a position and A2 clamps a volume.
public struct PadState: Equatable, Sendable {

    /// Volume the level shows, 0…1: 0 is the bottom edge of the pad, 1 the top edge.
    public var volume: Double

    /// Horizontal position the marker shows, where 0 is the left edge (fine) and 1 is the
    /// right edge (coarse) — the same position ``Sensitivity`` maps to a gain.
    public var sensitivityPosition: Double

    public init(volume: Double = 0, sensitivityPosition: Double = 0.5) {
        self.volume = volume
        self.sensitivityPosition = sensitivityPosition
    }
}
