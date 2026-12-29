// swift-tools-version: 6.0

import PackageDescription

/// The reusable 2-D volume pad component (requirement docs/requirements.md, Epics A and B).
///
/// No platform is declared on purpose: Epic A is pure math and must stay buildable
/// off-Apple, and Epic B pins the UI platforms when its views land.
let package = Package(
    name: "VolumePad",
    products: [
        .library(name: "VolumePad", targets: ["VolumePad"])
    ],
    targets: [
        .target(name: "VolumePad"),
        .testTarget(name: "VolumePadTests", dependencies: ["VolumePad"]),
    ]
)
