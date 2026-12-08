#!/usr/bin/env bash
# Created by Chris Zelazo on 11/3/26.
# Usage: Scripts/validate.sh 'platform=iOS Simulator,id=<UDID>'
#        Scripts/validate.sh 'platform=macOS,variant=Mac Catalyst'
set -euo pipefail

if [[ $# -ne 1 ]]; then
    printf 'Pass one explicit xcodebuild destination (a simulator UDID or Mac Catalyst).\n' >&2
    exit 2
fi
command -v xcbeautify >/dev/null
validation_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$validation_root"
mkdir -p ValidationArtifacts
validation_output="$(mktemp -d "$validation_root/ValidationArtifacts/run.XXXXXX")"
printf 'Validation artifacts: %s\n' "$validation_output"

xcodebuild -scheme ChidoriMenu -destination "$1" \
    -derivedDataPath "$validation_output/DerivedData" \
    -resultBundlePath "$validation_output/Tests.xcresult" \
    SWIFT_STRICT_CONCURRENCY=complete -only-testing:ChidoriMenuTests test \
    2>&1 | tee "$validation_output/tests.log" | xcbeautify

xcodebuild -workspace Example/ChidoriMenuExample.xcworkspace \
    -scheme ChidoriMenuExample -destination "$1" \
    -derivedDataPath "$validation_output/DerivedData" \
    SWIFT_STRICT_CONCURRENCY=complete CODE_SIGNING_ALLOWED=NO build \
    2>&1 | tee "$validation_output/example.log" | xcbeautify
