// The whole file is behind canImport(SwiftUI) and canImport(AppKit), the same arrangement as
// PadView.swift, PadDragGesture.swift and PadScrollGesture.swift: the wiring needs SwiftUI to sit on
// a pad and AppKit to read key events, and neither exists where they cannot be imported.

#if canImport(SwiftUI) && canImport(AppKit)

import AppKit
import SwiftUI

/// The AppKit view that reads arrow keys and hands them to a ``PadKeyDriver`` (D3).
///
/// It decides nothing. It turns one ``NSEvent`` into one ``PadKeyDriver/press(_:timestamp:)`` call,
/// by the key code AppKit reports and nothing else, and leaves every other key in the responder
/// chain — escape still closes a pad that is wired to close on it. All of D3's behaviour is in the
/// driver, where it is tested.
///
/// Three things about this type can only be checked on a real machine, which is what the D3 feel
/// check is for:
/// - ``viewDidMoveToWindow()``, which is the one guess here about focus: a pad that opens as a key
///   window's content claims the keys as it is added. A pad that opens some other way — a panel that
///   refuses first responder, a window that hands focus elsewhere after this — needs the same call
///   from whoever shows it;
/// - that ``hitTest(_:)`` returning nil leaves the pointer alone, so the pad underneath still takes
///   D1's drag while this view holds the keys;
/// - the repeat behaviour, because AppKit decides the rate at which a held key comes back to
///   ``keyDown(with:)`` and the pad simply steps once per visit.
public final class PadKeyView: NSView {

    /// The tested driver this view feeds. One pad, one driver, for as long as the view is up: a
    /// control that gets replaced — as ``SystemVolumeConnection`` does when it re-reads the device —
    /// means a new modifier, and so a new view.
    public let driver: PadKeyDriver

    public init(driver: PadKeyDriver) {
        self.driver = driver
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("PadKeyView is not loaded from a nib")
    }

    /// The pad takes the keyboard: a pad you steer with the arrow keys has to be the key view.
    public override var acceptsFirstResponder: Bool { true }

    /// Claims the keys when the view is put in a window, which is the moment the pad opens.
    ///
    /// Nothing is claimed when the view leaves the window, because the window is going away with it.
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window.firstResponder !== self else { return }
        window.makeFirstResponder(self)
    }

    /// One key press: an arrow key goes to the driver and is consumed, anything else goes back up the
    /// responder chain untouched.
    ///
    /// Called once per press and once per repeat of a held key, which is how a held arrow key steps
    /// the pad repeatedly; each visit is one step and the driver holds nothing between them.
    public override func keyDown(with event: NSEvent) {
        guard let key = PadArrowKey(rawValue: event.keyCode) else {
            super.keyDown(with: event)
            return
        }
        driver.press(key, timestamp: Self.clock())
    }

    /// Never claims the pointer.
    ///
    /// The arrow keys arrive through first-responder status, not through a click, so this view has no
    /// use for hits and every mouse event belongs to the pad underneath — D1's drag starts there, and
    /// an overlay that took the click would stop it beginning.
    public override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    /// The clock the timestamps come from: a monotonic one, the same ``PadDragGestureModifier`` and
    /// ``PadScrollAreaView`` use, so all three inputs agree about what "0.05 s ago" means. Nothing in
    /// D3 measures an interval, so this is about the timestamps on the events, not about a decision.
    private static func clock() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}

/// ``PadKeyView`` as a SwiftUI view: a layer that holds the keyboard for whatever it is placed over,
/// without taking the pointer from it.
public struct PadKeyCatcher: NSViewRepresentable {

    /// The driver the key presses go to.
    public let driver: PadKeyDriver

    public init(driver: PadKeyDriver) {
        self.driver = driver
    }

    public func makeNSView(context: Context) -> PadKeyView {
        PadKeyView(driver: driver)
    }

    public func updateNSView(_ nsView: PadKeyView, context: Context) {
        // Nothing to update: the view holds the driver it was made with, and a different control is a
        // different modifier rather than a driver swapped mid-session.
    }
}

/// Puts arrow-key control on a view and points it at a pad control (requirement D3).
///
/// This is all of D3's UI layer, in the shape D1's ``PadDragGestureModifier`` and D2's
/// ``PadScrollGestureModifier`` give their inputs: the events are read here and every decision is
/// ``PadKeyDriver``'s, so nothing about the behaviour is untested — the tests drive that driver with
/// exactly the steps these key presses produce.
///
/// Two things to know when using it, both the same as D1's and D2's:
/// - a driver holds the control it drives, so if the control is replaced — as
///   ``SystemVolumeConnection`` does when it re-reads the device — create the modifier again;
/// - the keys belong to the pad only while the pad is the key window's first responder, which is what
///   ``PadKeyView/viewDidMoveToWindow()`` claims as the pad opens. Whether the arrow keys drive the
///   pad and nothing else is a real-machine question, not a test one.
public struct PadKeyModifier: ViewModifier {

    /// The tested driver, kept across redraws so a run of key presses survives the view being
    /// rebuilt under it.
    @State private var driver: PadKeyDriver

    /// - Parameter control: the control the arrow keys drive (B2).
    public init(control: PadControl) {
        _driver = State(initialValue: PadKeyDriver(control: control))
    }

    public func body(content: Content) -> some View {
        // An overlay, because the pad itself is SwiftUI and this is the AppKit layer that reads the
        // keyboard over it. It draws nothing and never claims a hit, so the pad underneath still
        // takes the pointer (see PadKeyView.hitTest(_:)).
        content.overlay {
            PadKeyCatcher(driver: driver)
        }
    }
}

public extension View {
    /// Drives `control` from the arrow keys while this view is on screen (D3). See ``PadKeyModifier``.
    func padKeys(control: PadControl) -> some View {
        modifier(PadKeyModifier(control: control))
    }
}

#endif
