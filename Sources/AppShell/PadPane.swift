// The app's own SwiftUI chrome: the pad from the package, and the way out of the app.
//
// Guarded the same way ``PadView`` is, so the module still compiles where these frameworks do
// not exist (see Package.swift).

#if canImport(AppKit) && canImport(SwiftUI)

import AppKit
import SwiftUI

import VolumePad

/// What the drop-down shows: ``PadView`` from the package, with a Quit control under it.
///
/// Not one pixel of the pad is drawn here (acceptance criterion 3): the pad is the package's
/// view, given a state. Everything in this file is the app's own frame around it.
///
/// C1 has no system audio — that is C2 — and no input handling, which is B2's state and API
/// with the gestures in D1…D3. So the pad here shows a fixed opening state and takes no
/// gestures: it proves the package's view lives in a real drop-down, at the size and with the
/// chrome the app will keep.
struct PadPane: View {

    /// The state the pad opens with: audible, and halfway along the sensitivity range.
    ///
    /// C2 replaces the volume with the default output device's. Whether the sensitivity
    /// position persists between openings is the operator's call at the D1 feel check.
    ///
    /// `nonisolated` because this is the app's choice rather than anything the main actor
    /// guards, which is also what lets a test read it without a window.
    nonisolated static let openingState = PadState(volume: 0.5, sensitivityPosition: 0.5)

    /// The state the pad shows. The pad view is drawn entirely from it, so this is the whole
    /// of what the drop-down says about volume.
    private let state: PadState

    init(state: PadState = PadPane.openingState) {
        self.state = state
    }

    var body: some View {
        VStack(spacing: 10) {
            PadView(state: state)

            // Acceptance criterion 4. An accessory application has no main menu, so this
            // control, and its key equivalent while the panel is key, is how the app is quit.
            Button("Quit VolumePad") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(12)
    }
}

#endif
