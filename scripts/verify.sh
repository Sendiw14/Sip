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
# StoreKitTest gives no products to the first test process after an install (main too, 2026-12-22). This run only wakes
# it; its result does not count, and the same tests must pass in the SipTests step.
step "StoreKitTest warm-up"; xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD \
    -only-testing:SipTests/StoreTests/testProductsLoadAndNothingIsOwned > build/verify-warmup.log 2>&1 || true
if [[ "$mode" == "full" ]]; then
    # Allows Health on the simulator first; without it the tests that write to the real Health store are skipped.
    step "Health access"; run xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipUITests/HealthAccessTests
fi
step "SipTests"; run xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipTests

if [[ "$mode" == "full" ]]; then
    ! grep -q "Allow Sip to write water in Health first" "$log" || { echo "FAILED: the Health tests were skipped (see $log)"; exit 1; }
    step "SipWatch build"; run xcodebuild build -scheme SipWatch -destination 'generic/platform=watchOS Simulator' -derivedDataPath $DD
    step "SipUITests"; run xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipUITests \
        -skip-testing:SipUITests/AccessibilityAuditTests -skip-testing:SipUITests/TextBoxExportTests -skip-testing:SipUITests/HealthAccessTests
    # The audit suite fails on main too (a known backlog, D-35): it gates as a ratchet on the issue count.
    step "accessibility audit (ratchet)"
    audit=build/verify-audit.log
    xcodebuild test -scheme Sip -destination "id=$SIM" -derivedDataPath $DD -only-testing:SipUITests/AccessibilityAuditTests \
        -skip-testing:SipUITests/AccessibilityAuditTests/testScreenshots -skip-testing:SipUITests/AccessibilityAuditTests/testScreenshotsExtra > "$audit" 2>&1 || true
    grep -q "Executed .* tests" "$audit" || { echo "FAILED: audit suite did not run (see $audit)"; exit 1; }
    count=$(grep -oE 'AUDIT\|[^"]*' "$audit" | sort -u | wc -l | tr -d ' ')
    limit=$(head -1 docs/evidence/sip2/audit-baseline.txt)
    echo "audit issues: $count (limit $limit)"
    (( count <= limit )) || { echo "FAILED: audit issues rose above $limit"; exit 1; }
    step "design pack"; run python3 -I scripts/check_pack.py
    step "evidence"; run python3 -I scripts/evidence.py --sip2
fi
echo "verify $mode: passed"
