#!/bin/zsh
# Verification entry point (master prompt; upgrade prompt 11.5).
#   quick: SipCore tests and the app unit tests.
#   full:  quick, the Watch build, the UI tests, the design pack check and the evidence table.
# SIM may name the simulator (UDID or name); the default is the first booted iPhone.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-quick}
SIM=${SIM:-$(xcrun simctl list devices booted | grep -m1 -E "iPhone" | grep -oE "[0-9A-F-]{36}" || true)}
[[ -n "$SIM" ]] || { echo "No booted iPhone simulator; boot one or set SIM"; exit 1; }
DD=build/DerivedData
log=build/verify-$mode.log
mkdir -p build
: > "$log"

step() { echo "== $1"; }
run() { "$@" >> "$log" 2>&1 || { echo "FAILED: $*  (see $log)"; tail -30 "$log"; exit 1; }; }

step "xcodegen"; run xcodegen generate
step "SipCore swift test"; (cd Packages/SipCore && swift test) >> "$log" 2>&1 || { echo "FAILED: SipCore tests (see $log)"; exit 1; }
step "SipTests"; run xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipTests

if [[ "$mode" == "full" ]]; then
    step "SipWatch build"; run xcodebuild build -scheme SipWatch -destination 'generic/platform=watchOS Simulator' -derivedDataPath $DD
    step "SipUITests"; run xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipUITests \
        -skip-testing:SipUITests/AccessibilityAuditTests/testScreenshots -skip-testing:SipUITests/AccessibilityAuditTests/testScreenshotsExtra \
        -skip-testing:SipUITests/TextBoxExportTests
    step "design pack"; run python3 -I scripts/check_pack.py
    step "evidence"; run python3 -I scripts/evidence.py --sip2
fi
echo "verify $mode: passed"
