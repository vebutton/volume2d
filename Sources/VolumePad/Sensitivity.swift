import Foundation

/// Maps the pad's horizontal position to a sensitivity gain (requirement A1).
///
/// A gain is the volume change one full pad height produces, where volume runs from 0
/// to 1. A gain of 1.0 means one pad height covers the whole volume range.
///
/// The coarse and fine gains are the only tuning constants here and are each named once,
/// in this file. Anything that needs them reads them from here (E1 will use them as its
/// defaults).
public enum Sensitivity {

    /// Gain at the right edge: one pad-height swipe covers the full volume range.
    public static let coarseGain = 1.0

    /// Gain at the left edge: one pad-height swipe covers a fifth of the range.
    public static let fineGain = 0.2

    /// Gain for a horizontal position, where 0 is the left edge (fine) and 1 is the
    /// right edge (coarse).
    ///
    /// Positions below 0 act as 0 and positions above 1 act as 1.
    ///
    /// **Curve shape (builder's choice):** geometric interpolation between the two edge
    /// gains, so gain grows by a constant *factor* per unit of travel rather than a
    /// constant amount: `fineGain * (coarseGain / fineGain) ^ position`.
    ///
    /// Rejected alternatives were linear (`0.2 … 1.0`) and a curve concave in the
    /// position. Reasons for geometric:
    /// - Half of a linear map's travel would be spent on gains above 0.6, where the pad
    ///   is already coarse, squeezing the fine region into a sliver of the pad. The fine
    ///   end is the delicate task, so it should get real pad travel: under this curve
    ///   the left half of the pad covers gains 0.2…0.45.
    /// - Equal drags always multiply the gain by the same factor (√5 per half pad), so
    ///   the response feels the same whatever end you start from.
    /// - Grid lines drawn at equal steps of "pad heights needed to cross the range"
    ///   (1, 2, 3 … 5 swipes) come out closer together toward the left, which is the
    ///   on-pad feedback the design asks for.
    ///
    /// Shape is a feel decision and gets checked by a human at the D1/D2 feel checks.
    public static func gain(for position: Double) -> Double {
        fineGain * pow(coarseGain / fineGain, clampedPosition(position))
    }

    /// Position forced into 0…1.
    private static func clampedPosition(_ position: Double) -> Double {
        min(max(position, 0), 1)
    }
}
