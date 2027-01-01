// The menu bar icon and the drop-down that shows the pad (requirement C1).
//
// Guarded like the pad view is, so the module still compiles where AppKit does not exist
// (see Package.swift).

#if canImport(AppKit)

import AppKit
import SwiftUI

/// Owns the status bar item and the drop-down panel, and shows ``PadPane`` in it.
///
/// This type decides nothing. ``DropDownController`` answers every click with open, close or
/// nothing, and this type carries that answer out on screen — which is what lets a test check
/// acceptance criterion 1 ("clicking the icon opens the pad; clicking outside closes it")
/// without a window, and what keeps the answer a test checks the same answer the app acts on.
///
/// **Who closes the panel.** AppKit does it, through `NSPopover`'s `.transient` behaviour: a
/// click anywhere outside the panel — another application's window, the desktop, this app's
/// own menu bar icon — ends it, with no event monitoring of our own and so no Accessibility
/// permission asked of the operator. `popoverDidClose` then brings the controller's state in
/// line with what closed it, which is what makes the icon's own click safe in both orders:
/// - if AppKit's close reaches us before the click does, the controller already says closed,
///   and the ``dismissalGrace`` guard below stops that same click from opening the pad again;
/// - if the click reaches us first, the controller still says open, and closing is all the
///   click asks for.
@MainActor
public final class PadDropDown: NSObject, NSPopoverDelegate {

    /// How long after a dismissal a click on the icon is still taken to be the click that
    /// caused it.
    ///
    /// Only AppKit's own ordering can put a click this close behind a dismissal: the panel
    /// closes on the mouse-down and the button's action follows in the same press. Without the
    /// guard the pad reopens under a click whose whole meaning was "close". A person clicking
    /// the icon twice inside this window loses the second click, which is the cheaper mistake
    /// by far — the pad is there for the asking either way.
    private static let dismissalGrace = 0.3

    /// Uptime of the last dismissal, for ``dismissalGrace``. `nil` until the panel has closed
    /// once.
    private var lastDismissal: Double?

    /// What the icon is named, for accessibility and as its tool tip.
    private static let iconLabel = "Volume pad"

    /// The menu bar icon: a speaker, described for accessibility.
    ///
    /// `speaker.wave.2.fill` has been in the symbol set since macOS 11, the oldest system this
    /// app builds for, so the icon always loads.
    private static func icon(named name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: iconLabel)
    }

    /// The icon in the menu bar. Held for the app's lifetime: releasing it removes the icon.
    private let statusItem = NSStatusBar.system.statusItem(
        withLength: NSStatusItem.squareLength
    )

    /// The panel the pad is shown in, anchored below the icon.
    private let popover = NSPopover()

    /// Open-or-closed and what each click means: the single source of truth for both.
    private var controller = DropDownController()

    /// The window the pad is drawn in, while it is on screen.
    private var popoverWindow: NSWindow? {
        popover.contentViewController?.view.window
    }

    public override init() {
        super.init()

        if let button = statusItem.button {
            button.image = Self.icon(named: "speaker.wave.2.fill")
            button.image?.isTemplate = true
            button.toolTip = Self.iconLabel
            button.target = self
            button.action = #selector(iconClicked)
        }

        // The pad comes from the package (acceptance criterion 3): this only hosts the view.
        popover.contentViewController = NSHostingController(rootView: PadPane())
        popover.behavior = .transient
        popover.delegate = self
    }

    /// Takes the icon out of the menu bar, for when the application is finishing.
    public func removeStatusItem() {
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    // MARK: - Events

    /// A click on the menu bar icon (acceptance criterion 1).
    @objc private func iconClicked() {
        if !controller.isOpen, isFreshDismissal { return }
        apply(controller.handleIconClick())
    }

    /// The panel has gone, whoever sent it: AppKit's transient behaviour, our own
    /// ``DropDownAction/close``, or the application finishing.
    public func popoverDidClose(_ notification: Notification) {
        controller.noteClosedBySystem()
        lastDismissal = ProcessInfo.processInfo.systemUptime
    }

    /// Whether a dismissal happened so recently that any click now is the one that caused it.
    private var isFreshDismissal: Bool {
        guard let lastDismissal else { return false }
        return ProcessInfo.processInfo.systemUptime - lastDismissal < Self.dismissalGrace
    }

    // MARK: - Carrying out a decision

    /// Carries out an answer from the controller. Neither branch below changes any state of
    /// its own: open-or-closed was decided once, by the click that got us here.
    private func apply(_ action: DropDownAction) {
        switch action {
        case .open: presentPad()
        case .close: dismissPad()
        case .none: break
        }
    }

    private func presentPad() {
        guard !popover.isShown, let button = statusItem.button else { return }

        // Become active so clicks inside the panel reach it — Quit above all. Activating an
        // accessory application puts nothing in the Dock and shows no menu bar of its own, so
        // acceptance criterion 2 is unaffected: the policy is never changed here, only which
        // application is frontmost.
        activateApplication()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popoverWindow?.makeKey()

        // If the panel did not appear after all, say so: the controller must not go on
        // believing a pad is on screen, because the next click would spend itself closing a
        // pad that is not there.
        if !popover.isShown { controller.noteClosedBySystem() }
    }

    private func dismissPad() {
        guard popover.isShown else { return }
        popover.performClose(nil)
    }

    /// Brings this application frontmost. macOS 14 replaced the ignoring-other-apps form with
    /// plain `activate()`; the older form is what a system before 14 has.
    private func activateApplication() {
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

#endif
