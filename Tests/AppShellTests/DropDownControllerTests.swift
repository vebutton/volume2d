// C1 — menu bar app tests.
//
// One test per thing the item's acceptance criteria ask of the app's own logic, plus the
// opening state the drop-down shows. What these tests cover is the decision "this click opens
// the pad / closes it", which `PadDropDown` reads and carries out on screen; what they cannot
// cover is ink, focus and whether the dismissal reads as expected, which is the operator's
// hand check of criteria 1, 2 and 4 (`PadDropDown`, `AppDelegate`, `main.swift`).
//
// The app building at all is a command-line check: `swift build` compiles every target in the
// package, `swift test` does the same before running this suite, and Scripts/build-app.sh
// names the app product and where its binary came out. The app's AppKit code is therefore
// compiled by this run, through the module imported below.

import XCTest

import VolumePad

@testable import AppShell

/// A pad size big enough to be a real pad, for the one test here that measures a drawing.
private let side = 200.0

final class DropDownControllerTests: XCTestCase {

    // MARK: - Acceptance criterion 1: clicking the icon opens the pad

    /// A click on the icon of an app whose pad is hidden opens it.
    func testIconClickOpensThePad() {
        var dropDown = DropDownController()
        XCTAssertFalse(dropDown.isOpen, "the pad starts hidden")
        XCTAssertEqual(dropDown.handleIconClick(), .open, "the click must open the pad")
        XCTAssertTrue(dropDown.isOpen)
    }

    /// A second click on the icon hides it again, so the pad is never trapped on screen.
    func testIconClickClosesAnOpenPad() {
        var dropDown = DropDownController(isOpen: true)
        XCTAssertEqual(dropDown.handleIconClick(), .close, "the click must close the pad")
        XCTAssertFalse(dropDown.isOpen)
    }

    // MARK: - Acceptance criterion 1: clicking outside closes it

    /// A click elsewhere while the pad is open closes it.
    func testClickOutsideClosesThePad() {
        var dropDown = DropDownController(isOpen: true)
        XCTAssertEqual(dropDown.handleOutsideClick(), .close, "the click must close the pad")
        XCTAssertFalse(dropDown.isOpen)
    }

    /// Once the pad is closed, clicks outside it do nothing — in particular they must not open
    /// it again, which is what happens if a dismissal and the click that follows it share one
    /// state rather than two.
    func testClickOutsideAClosedPadDoesNothing() {
        var dropDown = DropDownController(isOpen: true)
        XCTAssertEqual(dropDown.handleOutsideClick(), .close)
        XCTAssertEqual(dropDown.handleOutsideClick(), .none, "a second such click is nothing")
        XCTAssertFalse(dropDown.isOpen)
    }

    /// The whole sequence of the operator's hand check, one click per line: open, click away,
    /// open again.
    func testDismissalThenIconClickOpensThePadAgain() {
        var dropDown = DropDownController()
        XCTAssertEqual(dropDown.handleIconClick(), .open)
        XCTAssertEqual(dropDown.handleOutsideClick(), .close)
        XCTAssertEqual(
            dropDown.handleIconClick(),
            .open,
            "the icon must still open a pad that was dismissed"
        )
        XCTAssertTrue(dropDown.isOpen)
    }

    // MARK: - Dismissal AppKit performs on its own

    /// `NSPopover`'s transient behaviour closes the panel without asking us. The controller
    /// must follow it, or the next icon click "closes" a pad that is already gone.
    func testSystemCloseLeavesThePadClosed() {
        var dropDown = DropDownController(isOpen: true)
        dropDown.noteClosedBySystem()
        XCTAssertFalse(dropDown.isOpen)
        XCTAssertEqual(dropDown.handleIconClick(), .open, "the icon must reopen it")
    }

    /// Noting a close that already happened changes nothing: a repeated notification cannot
    /// pile up closings, so no click is spent on a pad that is not there.
    func testSystemCloseIsIdempotent() {
        var dropDown = DropDownController()
        dropDown.noteClosedBySystem()
        dropDown.noteClosedBySystem()
        XCTAssertFalse(dropDown.isOpen)
        XCTAssertEqual(dropDown.handleOutsideClick(), .none)
    }

    // MARK: - The state the drop-down opens with

    /// The pad opens showing a real state: both numbers inside 0…1, so both marks land on the
    /// pad rather than clamped to an edge. The drawing is B1's, tested in B1's own suite.
    func testThePadOpensOnADrawableState() {
        let state = PadPane.openingState
        let pad = PadGeometry(side: side)
        let marker = pad.markerPoint(for: state)

        XCTAssertGreaterThan(state.volume, 0, "a level on the bottom edge is barely visible")
        XCTAssertLessThan(state.volume, 1, "a level on the top edge is barely visible")
        XCTAssertGreaterThan(marker.x, 0, "the marker must not sit on an edge")
        XCTAssertLessThan(marker.x, side, "the marker must not sit on an edge")
    }
}
