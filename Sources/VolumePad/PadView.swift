// The whole file is behind canImport(SwiftUI) so the package still builds where SwiftUI
// does not exist. Package.swift names no platforms on purpose (Epic A's math must stay
// buildable off-Apple); this is how the views respect that without pinning platforms now.

#if canImport(SwiftUI)

import SwiftUI

/// The square pad: volume level, sensitivity grid and position marker (requirement B1).
///
/// Every mark on screen comes out of a ``PadState`` through ``PadGeometry`` — the view keeps
/// no positions of its own and works none out. It reads no audio, no gesture and no clock:
/// state goes in, drawing comes out, which is why the package stays free of system audio
/// (acceptance criterion 1) and why the geometry is testable. Owning the state and turning
/// events into changes to it is B2 (and D1…D3 for the inputs).
public struct PadView: View {

    /// The state the pad shows.
    public var state: PadState

    /// Length of one side in points. The pad is always square.
    public var side: Double

    /// Size of the marker's circle, and thickness of the level line: the pad's own ink, not
    /// part of the state.
    private let markerDiameter = 16.0
    private let levelLineWidth = 2.0

    public init(state: PadState = PadState(), side: Double = 240) {
        self.state = state
        self.side = side
    }

    public var body: some View {
        // Marks have a size of their own, so the square the state is drawn into sits inside
        // a margin of half the marker: the level line and the marker can then reach the very
        // edges and stay whole. The margin moves no mark relative to any other —
        // ``PadGeometry`` still decides every position.
        let margin = markerDiameter / 2
        let innerSide = max(side - 2 * margin, 0)
        let geometry = PadGeometry(side: innerSide)
        let levelY = geometry.volumeLevelY(for: state.volume)
        let levelHeight = geometry.volumeLevelHeight(for: state.volume)
        let marker = geometry.markerPoint(for: state)

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1)

            // Sensitivity grid: equal steps of pad heights to cross the range, so the lines
            // crowd towards the fine (left) end.
            ForEach(geometry.gridLineXs(), id: \.self) { x in
                Rectangle()
                    .fill(Color.secondary.opacity(0.25))
                    .frame(width: 1, height: innerSide)
                    .position(x: CGFloat(x), y: CGFloat(innerSide / 2))
            }

            // Volume level: a band from the bottom edge up to the level line, and the line.
            Rectangle()
                .fill(Color.blue.opacity(0.15))
                .frame(width: innerSide, height: levelHeight)
                .position(x: CGFloat(innerSide / 2), y: CGFloat(innerSide - levelHeight / 2))

            Rectangle()
                .fill(Color.blue)
                .frame(width: innerSide, height: levelLineWidth)
                .position(x: CGFloat(innerSide / 2), y: CGFloat(levelY))

            // Marker: the position the pad is at.
            Circle()
                .fill(Color.blue)
                .frame(width: markerDiameter, height: markerDiameter)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .position(x: CGFloat(marker.x), y: CGFloat(marker.y))
        }
        .frame(width: CGFloat(innerSide), height: CGFloat(innerSide))
        .frame(width: CGFloat(side), height: CGFloat(side))
    }
}

/// The small harness for the human look (acceptance criterion 4): the same pad at several
/// states at once, so a person can check the grid's crowding, the level's height and the
/// marker's place against the numbers printed under each one.
///
/// The states are chosen so each acceptance criterion is visible: the level at the bottom,
/// the middle and the top; the marker at the left edge, the middle and the right edge; and
/// the left half of any pad showing crowded lines.
public struct PadPreviewHarness: View {

    /// The states on show, left to right.
    public static let states: [PadState] = [
        PadState(volume: 0, sensitivityPosition: 0),
        PadState(volume: 0.5, sensitivityPosition: 0.5),
        PadState(volume: 1, sensitivityPosition: 1),
        PadState(volume: 0.2, sensitivityPosition: 0.25),
        PadState(volume: 0.8, sensitivityPosition: 0.75),
    ]

    /// Side length of each pad in the row.
    private let side: Double

    public init(side: Double = 160) {
        self.side = side
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array(Self.states.enumerated()), id: \.offset) { _, state in
                VStack(spacing: 4) {
                    PadView(state: state, side: side)
                    Text("volume \(String(format: "%.2f", state.volume))")
                    Text("position \(String(format: "%.2f", state.sensitivityPosition))")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

#Preview("Pad at several states") {
    PadPreviewHarness()
}

#Preview("One pad, mid state") {
    PadView(state: PadState(volume: 0.5, sensitivityPosition: 0.5))
        .padding()
}

#endif
