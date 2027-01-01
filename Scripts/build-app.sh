#!/bin/sh
# Builds the menu bar app from the command line (requirement C1's automated test case).
#
# Plain `swift build` already compiles every target in the package, and so does `swift test`,
# so the app is built by the package's own test run. This script names the app product, so the
# check says what it built and where the binary came out.
#
# Any arguments are passed to swift build, e.g. `-c release`.
set -eu

cd "$(dirname "$0")/.."

swift build --product VolumePadApp "$@"
printf 'Built %s/VolumePadApp\n' "$(swift build --product VolumePadApp "$@" --show-bin-path)"
