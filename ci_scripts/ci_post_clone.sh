#!/bin/bash
set -euo pipefail
: "${CI_PRIMARY_REPOSITORY_PATH:?Xcode Cloud repository path is missing}"
: "${CI_BUILD_NUMBER:?Xcode Cloud build number is missing}"
TASK_ROOT="$CI_PRIMARY_REPOSITORY_PATH"
source "$TASK_ROOT/scripts/release-common.sh"
tuttofare_require_mac
tuttofare_select_xcode
tuttofare_python
"$TASK_PYTHON" "$TASK_ROOT/scripts/verify-release.py" --root "$TASK_ROOT" --cloud
# A new directory per action avoids reusing an old success report.
TASK_RESULTS_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/tuttofare-ci-tests.XXXXXX")"
"$TASK_ROOT/scripts/run-package-tests.sh" "$TASK_RESULTS_PARENT/results"
printf '%s\n' 'Preflight e test Swift completati. Xcode Cloud può eseguire la propria azione.'
