// Booting the menu bar app (requirement C1).
//
// Guarded like the rest of the shell, so the module still compiles where AppKit does not
// exist (see Package.swift).

#if canImport(AppKit)

import AppKit

/// Builds the menu bar icon and keeps it alive (requirement C1).
///
/// There is no scene, no window and no main menu here: an accessory application has no Dock
/// icon and nothing to show until the icon is clicked, and the drop-down is
/// ``PadDropDown``'s business. That is also why the app can be a plain command-line
/// executable rather than an app bundle — see `main.swift` for the activation policy that
/// stands in for the Info.plist key a bundle would carry.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {

    /// Held for the application's lifetime: letting go of it takes the menu bar icon with it.
    private var dropDown: PadDropDown?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Set again here, after `main.swift` has set it before the run loop started, so the
        // icon is out of the Dock whichever of the two gets there first (acceptance
        // criterion 2). Nothing else in the app changes the policy.
        NSApp.setActivationPolicy(.accessory)
        dropDown = PadDropDown()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        dropDown?.removeStatusItem()
        dropDown = nil
    }
}

#endif
