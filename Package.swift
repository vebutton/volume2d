// swift-tools-version: 6.0

import PackageDescription

/// The reusable 2-D volume pad component (requirement docs/requirements.md, Epics A and B)
/// and the thin macOS menu bar app that shows it (Epic C).
///
/// No platform is declared on purpose: Epic A is pure math and must stay buildable
/// off-Apple, and Epic B pins the UI platforms when its views land. The app shell is
/// macOS-only the same way the pad view is — its AppKit code sits behind
/// `#if canImport(AppKit)`, so `swift build` still succeeds where AppKit does not exist.
let package = Package(
    name: "VolumePad",
    products: [
        .library(name: "VolumePad", targets: ["VolumePad"]),
        // The menu bar app. Built from the command line with `swift build --product
        // VolumePadApp` (or Scripts/build-app.sh) and run with `swift run VolumePadApp`.
        .executable(name: "VolumePadApp", targets: ["VolumePadApp"]),
    ],
    targets: [
        .target(name: "VolumePad"),

        // Epic C: the Mac app shell — the menu bar icon and the drop-down that shows the pad.
        // A library rather than part of the executable so its open-vs-close decisions are
        // testable: a test target cannot import an executable target.
        .target(name: "AppShell", dependencies: ["VolumePad"]),
        .executableTarget(name: "VolumePadApp", dependencies: ["AppShell"]),

        .testTarget(name: "VolumePadTests", dependencies: ["VolumePad"]),
        .testTarget(name: "AppShellTests", dependencies: ["AppShell"]),
    ]
)
