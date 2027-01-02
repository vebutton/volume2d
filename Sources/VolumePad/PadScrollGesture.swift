// The whole file is behind canImport(SwiftUI) and canImport(AppKit), the same arrangement as
// PadView.swift and PadDragGesture.swift: the wiring needs SwiftUI to sit on a pad and AppKit to
// read scroll events, and neither exists where they cannot be imported. SwiftUI has no API for
// two-finger scroll deltas on macOS, so AppKit's `scrollWheel(with:)` is where D2's input arrives.

#if canImport(SwiftUI) && canImport(AppKit)

import AppKit
import SwiftUI

/// The AppKit view that reads two-finger scrolling and hands it to a ``PadScrollDriver`` (D2).
///
/// It decides nothing. It turns one ``NSEvent`` into the calls ``PadScrollDriver`` takes — the
/// gesture's phases into ``PadScrollDriver/begin()``, ``PadScrollDriver/scroll(deltaX:deltaY:momentum:naturalScrolling:timestamp:)``
/// and ``PadScrollDriver/end(timestamp:)``, the momentum phases into the momentum flag and
/// ``PadScrollDriver/settle()`` — and passes the deltas and the inversion flag over untouched. All
/// of D2's behaviour is in the driver, where it is tested.
///
/// Two things about this type can only be checked on a real machine, which is what D2-check is for:
/// - ``hitTest(_:)`` below, which is what lets scrolling land here while clicking and dragging stay
///   with the pad underneath (D1's modifier);
/// - the phase mapping in ``scrollWheel(with:)``, because AppKit documents the phases but a scroll
///   wheel, a Magic Mouse flick and a trackpad swipe each report a different subset of them.
public final class PadScrollAreaView: NSView {

    /// The tested driver this view feeds. One pad, one driver, for as long as the view is up: a
    /// control that gets replaced — as ``SystemVolumeConnection`` does when it re-reads the device —
    /// means a new modifier, and so a new view.
    public let driver: PadScrollDriver

    public init(driver: PadScrollDriver) {
        self.driver = driver
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("PadScrollAreaView is not loaded from a nib")
    }

    /// One scroll event, turned into driver calls and consumed: `super` is not called, so a scroll
    /// over the pad does not also travel up the responder chain and move a scroll view behind it.
    public override func scrollWheel(with event: NSEvent) {
        let stamp = Self.clock()
        let deltaX = Double(event.scrollingDeltaX)
        let deltaY = Double(event.scrollingDeltaY)
        // Apple's own flag for whether these two deltas were inverted for the user's scroll-direction
        // setting, which is what the driver compensates for so fingers up means up (criterion 3).
        let natural = event.isDirectionInvertedFromDevice
        let phase = event.phase
        let momentum = event.momentumPhase

        if phase.contains(.mayBegin) {
            // Fingers down and starting to move, no delta worth the name yet.
            driver.begin()
        }

        // The lift comes before the delta: a flick reports it on the same event as the first tail
        // step (`phase == .ended` with `momentumPhase == .began`), and the driver measures the
        // decay from a lift it has been told about.
        if phase.contains(.ended) {
            driver.end(timestamp: stamp)
        }
        if phase.contains(.cancelled) {
            driver.settle()
        }

        if momentum.contains(.began) || momentum.contains(.changed) {
            driver.scroll(
                deltaX: deltaX,
                deltaY: deltaY,
                momentum: true,
                naturalScrolling: natural,
                timestamp: stamp
            )
        } else if phase.isEmpty || phase.contains(.began) || phase.contains(.changed) {
            // `.began` carries the first real delta as well as the start, and a scroll wheel reports
            // no phases at all — `phase.isEmpty` — so a wheel step arrives here and the driver
            // begins a gesture for a delta that has none.
            driver.scroll(
                deltaX: deltaX,
                deltaY: deltaY,
                naturalScrolling: natural,
                timestamp: stamp
            )
        }

        if momentum.contains(.ended) || momentum.contains(.cancelled) {
            driver.settle() // the tail is over: put the axis lock back at its start
        }
    }

    /// Claims the pointer only while a scroll event is being routed.
    ///
    /// AppKit hit-tests for each event, and `NSApp.currentEvent` is that event, so answering here
    /// only for scroll wheel events leaves every other event to the view underneath — which is how
    /// this view can sit over a pad that D1's ``PadDragGestureModifier`` is dragging. Without it the
    /// overlay would swallow the clicks and the drag would never begin.
    public override func hitTest(_ point: NSPoint) -> NSView? {
        guard NSApp?.currentEvent?.type == .scrollWheel else { return nil }
        return super.hitTest(point)
    }

    /// The clock the timestamps come from: a monotonic one, so a clock correction or a wake from
    /// sleep can never look like a settled pause in the middle of a scroll — both A3's dwell and the
    /// driver's momentum decay are measured from these timestamps and nothing else. The same clock
    /// ``PadDragGestureModifier`` uses, so the two inputs agree about what "0.05 s ago" means.
    private static func clock() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}

/// ``PadScrollAreaView`` as a SwiftUI view: an invisible layer that catches scrolling over whatever
/// it is placed over and points it at a pad driver.
public struct PadScrollArea: NSViewRepresentable {

    /// The driver the scroll events go to.
    public let driver: PadScrollDriver

    public init(driver: PadScrollDriver) {
        self.driver = driver
    }

    public func makeNSView(context: Context) -> PadScrollAreaView {
        PadScrollAreaView(driver: driver)
    }

    public func updateNSView(_ nsView: PadScrollAreaView, context: Context) {
        // Nothing to update: the view holds the driver it was made with, and a different control is
        // a different modifier rather than a driver swapped mid-scroll.
    }
}

/// Puts two-finger scrolling on a view and points it at a pad control (requirement D2).
///
/// This is all of D2's UI layer, in the shape D1's ``PadDragGestureModifier`` gives a drag: the
/// events are read here and every decision is ``PadScrollDriver``'s, so nothing about the behaviour
/// is untested — the tests drive that driver with exactly the deltas and phases ``NSEvent`` reports.
///
/// Two things to know when using it, both the same as D1's:
/// - the pad's side length is fixed when the modifier is created, because the driver's is; a pad
///   that resizes gets a new modifier;
/// - a driver holds the control it drives, so if the control is replaced — as
///   ``SystemVolumeConnection`` does when it re-reads the device — create the modifier again.
public struct PadScrollGestureModifier: ViewModifier {

    /// The tested driver, kept across redraws so a scroll in progress survives the view being
    /// rebuilt under it.
    @State private var driver: PadScrollDriver

    /// - Parameters:
    ///   - control: the control the scrolling drives (B2).
    ///   - side: the side length of the square being scrolled over, in the points AppKit's deltas
    ///     arrive in — the divisor the driver turns scroll deltas into pad measures with.
    public init(control: PadControl, side: Double) {
        _driver = State(initialValue: PadScrollDriver(control: control, side: side))
    }

    public func body(content: Content) -> some View {
        // An overlay, because the pad itself is SwiftUI and this is the AppKit layer that reads the
        // trackpad over it. It draws nothing, and its hit testing lets every non-scroll event
        // through to `content` (see PadScrollAreaView.hitTest(_:)).
        content.overlay {
            PadScrollArea(driver: driver)
        }
    }
}

public extension View {
    /// Drives `control` from two-finger scrolling over this view (D2). See
    /// ``PadScrollGestureModifier``.
    func padScrollGesture(control: PadControl, side: Double) -> some View {
        modifier(PadScrollGestureModifier(control: control, side: side))
    }
}

#endif
