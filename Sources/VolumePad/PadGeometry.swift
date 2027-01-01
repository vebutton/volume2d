import Foundation

/// Turns a ``PadState`` into positions on a square pad (requirement B1).
///
/// This is the only place the pad's drawing is worked out, and the view reads every mark
/// it draws from here, which is what lets a test check what the pad will look like without
/// a window. Positions are in the pad's own coordinate space, in the same units as ``side``:
/// origin at the top-left, x growing to the right and y growing down — the space SwiftUI
/// draws in. So volume 1 (the top of the range) is y = 0 and volume 0 is y = ``side``.
///
/// **Level and marker (acceptance criterion 3):** the level line sits at
/// ``volumeLevelY(for:)`` — the bottom edge at volume 0, the middle at 0.5, the top edge at
/// 1 — and the marker sits at the sensitivity position horizontally, on the level line
/// vertically. The marker rides the level because the vertical axis is relative (A2): a
/// height on the pad is a change of volume, not a volume, so the state has no vertical
/// finger position to draw. The marker marks where the pad *is* — across at the sensitivity
/// position, up and down at the level — not where the finger last was.
///
/// Positions outside 0…1 are pulled into range before they are scaled, as in A1 and A2, so
/// any state draws on the pad.
public struct PadGeometry: Equatable, Sendable {

    /// Length of one side of the square pad, in the units every position here is returned
    /// in. Below 0 acts as 0.
    public let side: Double

    public init(side: Double) {
        self.side = max(side, 0)
    }

    /// Y of the volume level line: the top edge at volume 1, the bottom edge at volume 0.
    public func volumeLevelY(for volume: Double) -> Double {
        (1 - clamped(volume)) * side
    }

    /// Height of the filled area under the level line: nothing at volume 0, the whole pad
    /// at volume 1. Always ``side`` minus ``volumeLevelY(for:)`` for the same volume.
    public func volumeLevelHeight(for volume: Double) -> Double {
        clamped(volume) * side
    }

    /// X of the marker for a horizontal sensitivity position: the left edge at 0, the right
    /// edge at 1.
    public func markerX(forSensitivityPosition position: Double) -> Double {
        clamped(position) * side
    }

    /// Centre of the marker for a state: across at its sensitivity position, up and down on
    /// its volume level line.
    public func markerPoint(for state: PadState) -> CGPoint {
        CGPoint(
            x: markerX(forSensitivityPosition: state.sensitivityPosition),
            y: volumeLevelY(for: state.volume)
        )
    }

    /// X of every sensitivity grid line, left to right, both edges included.
    ///
    /// The lines themselves come from ``SensitivityGrid``, which reads A1's gain; this only
    /// scales them, so there is no second grid curve to keep in step.
    public func gridLineXs() -> [Double] {
        SensitivityGrid.positions.map { $0 * side }
    }

    /// A value forced into 0…1, matching ``Sensitivity/gain(for:)``'s clamping.
    private func clamped(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
