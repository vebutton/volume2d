import Foundation

/// Where the pad's sensitivity grid lines go (requirement B1).
///
/// The lines mark equal steps of one measure: how many full pad heights it takes to cross
/// the whole volume range at that horizontal position. That measure is
/// `1 / Sensitivity.gain(for:)` — 1 pad height at the right edge, 5 at the left edge,
/// because A1's gain runs from 1.0 to 0.2. ``linePadHeights`` lists those steps and
/// ``position(forPadHeights:)`` finds each line by searching ``Sensitivity/gain(for:)``
/// itself, so the grid is A1's curve read sideways rather than a second curve written here.
///
/// **Why they bunch up on the left (acceptance criterion 2):** gain grows geometrically
/// with position, so each extra ``padHeightStep`` is worth less and less position as the
/// pad heights grow. The left end needs many pad heights in a short distance, and the gap
/// between lines shrinks at every step going from the right edge to the left edge. That is
/// the on-pad feedback A1's curve shape was chosen for: fine control, fine lines.
///
/// The search assumes gain rises across the pad, which A1 guarantees (and tests).
public enum SensitivityGrid {

    /// Distance in pad heights between neighbouring lines.
    ///
    /// A quarter of a pad height: at the right edge one line is worth a quarter of the
    /// volume range, at the left edge a twentieth, which gives 17 lines across the pad —
    /// enough to read the spacing off the pad without filling it with ink.
    public static let padHeightStep = 0.25

    /// The pad-height value of each line, left to right: 5 pad heights at the left edge
    /// down to 1 at the right edge, ``padHeightStep`` apart.
    public static var linePadHeights: [Double] {
        let leftEdge = padHeights(at: 0)
        let rightEdge = padHeights(at: 1)
        let steps = Int(((leftEdge - rightEdge) / padHeightStep).rounded())
        return (0...steps).map { leftEdge - Double($0) * padHeightStep }
    }

    /// Positions of the grid lines as fractions of the pad's width, left to right: 0 at the
    /// left edge through to 1 at the right edge. Multiply by a width to draw them
    /// (see ``PadGeometry/gridLineXs()``).
    public static var positions: [Double] {
        linePadHeights.map(position(forPadHeights:))
    }

    /// Position of the line where crossing the range takes this many pad heights.
    ///
    /// Fewer pad heights means a coarser position, so the answer falls further right. A
    /// value coarser than the right edge or finer than the left edge acts as that edge.
    public static func position(forPadHeights padHeights: Double) -> Double {
        guard padHeights > 0 else { return 1 }
        let targetGain = 1 / padHeights
        if targetGain >= Sensitivity.coarseGain { return 1 }
        if targetGain <= Sensitivity.fineGain { return 0 }

        // Gain rises with position, so the answer is the single point where the curve
        // crosses the target gain: halve the interval until it is far finer than a pixel.
        var low = 0.0
        var high = 1.0
        for _ in 0..<bisectingSteps {
            let middle = (low + high) / 2
            if Sensitivity.gain(for: middle) < targetGain {
                low = middle
            } else {
                high = middle
            }
        }
        return (low + high) / 2
    }

    /// Pad heights needed to cross the range at a horizontal position.
    private static func padHeights(at position: Double) -> Double {
        1 / Sensitivity.gain(for: position)
    }

    /// Interval halvings per searched position: enough to land within 1e-18 of the true
    /// position, which no pad size can see.
    private static let bisectingSteps = 60
}
