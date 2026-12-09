#!/bin/bash
set -euo pipefail

TASK_ALLOW_PROVISIONING=0
case "${1:-}" in
    --allow-provisioning-updates) TASK_ALLOW_PROVISIONING=1; shift ;;
    --help)
        printf '%s\n' 'Verifica sorgenti, esegue i test e prepara archivi iOS e Mac 1.0 (33).'
        printf '%s\n' 'Non installa app e non carica build su Apple.'
        printf '%s\n' 'Opzione: --allow-provisioning-updates consente a Xcode di creare/aggiornare profili e certificati nel team aziendale.'
        exit 0 ;;
esac
if [ "$#" -ne 0 ]; then
    printf '%s\n' 'Argomento non riconosciuto. Usa --help.' >&2
    exit 2
fi

TASK_SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TASK_ROOT="$(cd "$TASK_SCRIPT_DIR/.." && pwd)"
source "$TASK_SCRIPT_DIR/release-common.sh"
tuttofare_require_mac
tuttofare_select_xcode
tuttofare_python
"$TASK_PYTHON" "$TASK_SCRIPT_DIR/verify-release.py" --root "$TASK_ROOT"

mkdir -p "$TASK_ROOT/output-rilascio"
TASK_OUTPUT="$(mktemp -d "$TASK_ROOT/output-rilascio/verifica-$(date -u +%Y%m%dT%H%M%SZ).XXXXXX")"
trap 'TASK_STATUS=$?; if [ "$TASK_STATUS" -ne 0 ]; then printf "\nVerifica interrotta. Risultati conservati in: %s\n" "$TASK_OUTPUT" >&2; printf "%s\n" "Nessuna app installata o caricata. Invia il log del passaggio non riuscito." >&2; fi' EXIT
printf 'Cartella risultati: %s\n' "$TASK_OUTPUT"
/usr/bin/xcrun xcodebuild -version | tee "$TASK_OUTPUT/xcode-version.txt"
/usr/bin/xcrun swift --version | tee "$TASK_OUTPUT/swift-version.txt"
"$TASK_SCRIPT_DIR/run-package-tests.sh" "$TASK_OUTPUT/tests"

for TASK_PLATFORM in ios macos; do
    if [ "$TASK_PLATFORM" = ios ]; then
        TASK_DESTINATION='generic/platform=iOS'
    else
        TASK_DESTINATION='generic/platform=macOS'
    fi
    TASK_ARCHIVE="$TASK_OUTPUT/Tuttofare-$TASK_PLATFORM.xcarchive"
    printf '\nPreparazione archivio %s…\n' "$TASK_PLATFORM"
    TASK_XCODE_ARGS=(archive \
        -project "$TASK_ROOT/Tuttofare.xcodeproj" \
        -scheme Tuttofare-Distribuzione -configuration AppStore \
        -destination "$TASK_DESTINATION" \
        -derivedDataPath "$TASK_OUTPUT/DerivedData-$TASK_PLATFORM" \
        -clonedSourcePackagesDirPath "$TASK_OUTPUT/Packages-$TASK_PLATFORM" \
        -archivePath "$TASK_ARCHIVE" \
        -resultBundlePath "$TASK_OUTPUT/Archive-$TASK_PLATFORM.xcresult" \
        -onlyUsePackageVersionsFromResolvedFile)
    if [ "$TASK_ALLOW_PROVISIONING" -eq 1 ]; then
        TASK_XCODE_ARGS+=(-allowProvisioningUpdates)
    fi
    /usr/bin/xcrun xcodebuild "${TASK_XCODE_ARGS[@]}" 2>&1 | tee "$TASK_OUTPUT/archive-$TASK_PLATFORM.log"
    "$TASK_PYTHON" "$TASK_SCRIPT_DIR/verify-archive.py" "$TASK_ARCHIVE" "$TASK_PLATFORM" \
        | tee "$TASK_OUTPUT/archive-$TASK_PLATFORM-verification.json"
done
"$TASK_PYTHON" "$TASK_SCRIPT_DIR/verify-release.py" --root "$TASK_ROOT" \
    | tee "$TASK_OUTPUT/source-verification.json"
printf '\nVerifica completata: test superati e due archivi firmati per il team aziendale.\n'
printf '%s\n' 'Gli archivi devono ancora essere validati/esportati e inviati ad Apple. Nessuna pubblicazione è avvenuta.'
printf 'Risultati: %s\n' "$TASK_OUTPUT"
/usr/bin/open "$TASK_OUTPUT"
