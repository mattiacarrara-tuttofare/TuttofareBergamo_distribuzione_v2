#!/bin/bash
set -euo pipefail
TASK_SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TASK_ROOT="$(cd "$TASK_SCRIPT_DIR/.." && pwd)"
source "$TASK_SCRIPT_DIR/release-common.sh"
tuttofare_require_mac
tuttofare_select_xcode
tuttofare_python
if [ "$#" -ne 1 ]; then
    printf '%s\n' 'Uso: run-package-tests.sh CARTELLA_RISULTATI_NUOVA' >&2
    exit 2
fi
TASK_RESULTS="$1"
if [ -e "$TASK_RESULTS" ]; then
    printf '%s\n' 'La cartella risultati esiste già; non sovrascrivo risultati precedenti.' >&2
    exit 2
fi
mkdir -p "$TASK_RESULTS"
TASK_RESULTS="$(cd "$TASK_RESULTS" && pwd)"
"$TASK_PYTHON" "$TASK_SCRIPT_DIR/verify-release.py" --root "$TASK_ROOT"
# SwiftPM's XCTest XML writer uses its parallel runner. One worker preserves
# sequential execution; Swift Testing remains enabled and has its own report.
# https://github.com/swiftlang/swift-package-manager/issues/4752
/usr/bin/xcrun swift test --package-path "$TASK_ROOT" \
    --scratch-path "$TASK_RESULTS/SwiftPM" --force-resolved-versions \
    --parallel --num-workers 1 \
    --xunit-output "$TASK_RESULTS/package-tests.xml" 2>&1 | tee "$TASK_RESULTS/package-tests.log"
"$TASK_PYTHON" "$TASK_SCRIPT_DIR/check-test-results.py" "$TASK_RESULTS/package-tests.xml"
bash "$TASK_SCRIPT_DIR/test_offline_vault.sh" "$TASK_RESULTS" 2>&1 | tee "$TASK_RESULTS/offline-vault-tests.log"
"$TASK_PYTHON" "$TASK_SCRIPT_DIR/check-test-results.py" "$TASK_RESULTS/offline-vault-tests.xml" --suite offline-vault
