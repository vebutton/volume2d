import Foundation

/// Applies a vertical movement to a volume (requirement A2).
///
/// Volume runs from 0 to 1. A movement is measured in pad heights — 1.0 is one full pad
/// height — with up as positive, so the change it produces is the movement times the
/// gain at the finger's horizontal position (requirement A1). The result is clamped to
/// 0…1.
///
/// The mapping is relative: the horizontal position only scales the movement, it never
/// picks a volume. A finger at the right edge is not "loud" and one at the left edge is
/// not "quiet"; an unchanged movement at either edge leaves the volume where it was
/// (acceptance criterion 3). That is what stops the volume jumping when a finger slides
/// sideways while tuning sensitivity.
///
/// Whether a movement counts as vertical is decided elsewhere (A3); this function trusts
/// the delta it is given.
public enum VolumeChange {

    /// Volume after a vertical movement at a horizontal position.
    ///
    /// - Parameters:
    ///   - currentVolume: volume the movement starts from, 0…1. Values outside that
    ///     range are pulled into it by the clamp on the result.
    ///   - verticalDelta: movement in pad heights, up positive.
    ///   - sensitivityPosition: horizontal position, 0 = left edge (fine), 1 = right
    ///     edge (coarse). Its gain comes from ``Sensitivity``; no gain constants are
    ///     repeated here (acceptance criterion 5).
    /// - Returns: the new volume, never below 0 or above 1.
    public static func newVolume(
        currentVolume: Double,
        verticalDelta: Double,
        sensitivityPosition: Double
    ) -> Double {
        let change = verticalDelta * Sensitivity.gain(for: sensitivityPosition)
        return min(max(currentVolume + change, 0), 1)
    }
}
