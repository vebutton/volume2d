// The menu bar application's entry point (requirement C1).
//
// Run it with `swift run VolumePadApp`, or build it with Scripts/build-app.sh and run the
// binary it names. It needs a logged-in GUI session: the menu bar is not there over SSH.

#if canImport(AppKit)

import AppKit

import AppShell

let application = NSApplication.shared
let appDelegate = AppDelegate()

// Acceptance criterion 2, no Dock icon. A command-line executable has no Info.plist, so the
// LSUIElement key that normally says this does not exist here and the activation policy does
// the work instead: an accessory application has no Dock icon and no menu bar of its own.
// Set before the run loop starts, so the application is already out of the Dock at the moment
// it comes to life. Nothing else in the app ever changes the policy.
application.setActivationPolicy(.accessory)
application.delegate = appDelegate
application.run()

#else

// The package stays buildable off-Apple (see Package.swift); the menu bar app is not one of
// the parts that runs there.
print("VolumePadApp is a macOS menu bar application: nothing to run where AppKit is absent.")

#endif
