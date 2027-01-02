// The whole file is behind canImport(SwiftUI) so the package still builds where SwiftUI does not
// exist, the same arrangement as PadView.swift.

#if canImport(SwiftUI)

import SwiftUI

/// Puts a mouse click-and-drag on a view and points it at a pad control (requirement D1).
///
/// This is all of D1's UI layer: the gesture reports positions in the view's own space and hands
/// them to ``PadDragDriver``, which does the mapping and feeds ``PadControl``. No behaviour lives
/// here, so nothing about the behaviour is untested — the tests drive the driver with exactly the
/// positions a ``DragGesture`` produces.
///
/// Two things to know when using it:
/// - the pad's side length is fixed when the modifier is created, because the driver's is; a pad
///   that resizes gets a new modifier;
/// - a driver holds the control it drives, so if the control is replaced — as
///   ``SystemVolumeConnection`` does when it re-reads the device — create the modifier again.
public struct PadDragGestureModifier: ViewModifier {

    /// The tested driver, kept across redraws so a drag in progress survives the view being
    /// rebuilt under it.
    @State private var driver: PadDragDriver

    /// - Parameters:
    ///   - control: the control the drag drives (B2).
    ///   - side: the side length of the square being dragged, in the points the gesture reports —
    ///     the divisor the driver turns pointer movement into pad measures with.
    public init(control: PadControl, side: Double) {
        _driver = State(initialValue: PadDragDriver(control: control, side: side))
    }

    public func body(content: Content) -> some View {
        content.gesture(
            // `minimumDistance: 0` so the gesture begins at the mouse-down: the first update is the
            // press, and a button pressed without moving produces updates at that same position,
            // which the driver ignores (acceptance criterion 2).
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    if driver.isPressed {
                        driver.drag(to: value.location, timestamp: Self.clock())
                    } else {
                        driver.press(at: value.location)
                    }
                }
                .onEnded { value in
                    // The up position is offered as a movement in case the button came up somewhere
                    // no update reported; a position already reported moves nothing. Then the gesture
                    // ends, which moves nothing of its own.
                    driver.drag(to: value.location, timestamp: Self.clock())
                    driver.release()
                }
        )
    }

    /// The clock the timestamps come from: a monotonic one, so a clock correction or a wake from
    /// sleep can never look like a settled pause in the middle of a drag — ``AxisLockStateMachine``
    /// measures its dwell from these timestamps and nothing else.
    private static func clock() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}

public extension View {
    /// Drives `control` from a click-and-drag over this view (D1). See ``PadDragGestureModifier``.
    func padDragGesture(control: PadControl, side: Double) -> some View {
        modifier(PadDragGestureModifier(control: control, side: side))
    }
}

#endif
