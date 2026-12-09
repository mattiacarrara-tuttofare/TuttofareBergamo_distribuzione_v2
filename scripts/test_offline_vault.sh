#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Uso: bash scripts/test_offline_vault.sh CARTELLA_RISULTATI" >&2
    exit 2
fi
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "I test della copia locale richiedono macOS, Xcode e il Portachiavi Apple." >&2
    exit 2
fi
xcrun --find swift >/dev/null
task_python="${TASK_PYTHON:-/usr/bin/python3}"
"$task_python" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else "Serve Python 3.9 o successivo per verificare le dipendenze.")'

source_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
mkdir -p -- "$1"
results_dir="$(cd -- "$1" && pwd -P)"
report="$results_dir/offline-vault-tests.xml"
if [[ -e "$report" ]]; then
    echo "Il rapporto offline-vault-tests.xml esiste già: usa una nuova cartella risultati." >&2
    exit 2
fi

harness_dir="$(mktemp -d "${TMPDIR:-/tmp}/tuttofare-offline-tests.XXXXXX")"
trap 'rm -rf -- "$harness_dir"' EXIT
mkdir -p "$harness_dir/Sources/OfflineVaultTestSupport" "$harness_dir/Tests/OfflineVaultRegressionTests"

# Compile the production implementation itself, not a rewritten policy or mock.
cp "$source_root/App/OfflineStore.swift" "$harness_dir/Sources/OfflineVaultTestSupport/OfflineStore.swift"
cp "$source_root/Tests/OfflineVaultRegressionTests.swift" "$harness_dir/Tests/OfflineVaultRegressionTests/OfflineVaultRegressionTests.swift"
cp "$source_root/Package.resolved" "$harness_dir/Package.resolved"
cp "$source_root/Package.resolved" "$harness_dir/Expected-Package.resolved"

# Quote the local dependency path as a Swift string literal. No source code or
# user keychain configuration is modified by this harness.
source_literal="${source_root//\\/\\\\}"
source_literal="${source_literal//\"/\\\"}"
source_literal="${source_literal//$'\n'/\\n}"
source_literal="${source_literal//$'\r'/\\r}"
source_literal="${source_literal//$'\t'/\\t}"
cat > "$harness_dir/Package.swift" <<SWIFT
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OfflineVaultRegressionHarness",
    platforms: [.macOS(.v14)],
    dependencies: [.package(name: "TuttofareSource", path: "$source_literal")],
    targets: [
        .target(name: "OfflineVaultTestSupport", dependencies: [
            .product(name: "TuttofareCore", package: "TuttofareSource"),
            // Keep the original cloud dependency graph reachable so SwiftPM
            // cannot prune the lockfile pins while building this test harness.
            .product(name: "TuttofareCloud", package: "TuttofareSource")
        ]),
        .testTarget(name: "OfflineVaultRegressionTests", dependencies: [
            "OfflineVaultTestSupport",
            .product(name: "TuttofareCore", package: "TuttofareSource")
        ])
    ]
)
SWIFT

verify_pins() {
    "$task_python" - "$harness_dir/Expected-Package.resolved" "$harness_dir/Package.resolved" "$source_root/Package.resolved" <<'PY'
import json
import pathlib
import sys

expected, temporary, original = map(pathlib.Path, sys.argv[1:])
if original.read_bytes() != expected.read_bytes():
    raise SystemExit("Il lockfile originale è cambiato durante il collaudo: verifica il progetto prima di continuare.")

def pins(path):
    value = json.loads(path.read_text(encoding="utf-8"))
    entries = value.get("pins")
    if not isinstance(entries, list):
        raise SystemExit("Formato lockfile non riconosciuto.")
    indexed = {}
    for item in entries:
        identity = item.get("identity")
        if not isinstance(identity, str) or identity in indexed:
            raise SystemExit("Identità dipendenza assente o duplicata nel lockfile.")
        indexed[identity] = item
    return indexed

if pins(expected) != pins(temporary):
    raise SystemExit("Il pacchetto di collaudo ha modificato le dipendenze bloccate: test interrotto.")
PY
}

# Resolve only the disposable package, then check every pin before compiling.
# Its manifest has its own identity/hash; the source lockfile is never rewritten.
xcrun swift package --package-path "$harness_dir" resolve
verify_pins

# xcrun respects the DEVELOPER_DIR selected by the local or Xcode Cloud runner.
# Keychain tests use a unique test-only service and temporary directory per case.
xcrun swift test --package-path "$harness_dir" --force-resolved-versions \
    --parallel --num-workers 1 --xunit-output "$report"
verify_pins
if [[ ! -s "$report" ]]; then
    echo "Il collaudo non ha prodotto un rapporto XCTest valido." >&2
    exit 1
fi
