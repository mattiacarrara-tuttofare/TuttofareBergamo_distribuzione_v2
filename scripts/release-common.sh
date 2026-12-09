#!/bin/bash
# Shared Mac setup. All variables below are task-specific except DEVELOPER_DIR,
# Apple's documented per-process Xcode selection; xcode-select is never changed.

tuttofare_require_mac() {
    if [ "$(uname -s)" != "Darwin" ]; then
        printf '%s\n' 'Questa verifica richiede un Mac con Xcode. Nessuna compilazione eseguita.' >&2
        return 1
    fi
}

tuttofare_valid_developer_dir() {
    [ -x "$1/usr/bin/xcodebuild" ] && [ -d "$1/Platforms/iPhoneOS.platform" ]
}

tuttofare_select_xcode() {
    local task_candidate task_app task_selected
    if [ -n "${DEVELOPER_DIR:-}" ]; then
        task_candidate="$DEVELOPER_DIR"
        case "$task_candidate" in *.app) task_candidate="$task_candidate/Contents/Developer";; esac
        if ! tuttofare_valid_developer_dir "$task_candidate"; then
            printf '%s\n' 'DEVELOPER_DIR non indica una versione completa di Xcode.' >&2
            return 1
        fi
        export DEVELOPER_DIR="$task_candidate"
        return 0
    fi
    task_selected="$(/usr/bin/xcode-select -p 2>/dev/null || true)"
    if [ -n "$task_selected" ] && tuttofare_valid_developer_dir "$task_selected"; then
        export DEVELOPER_DIR="$task_selected"
        return 0
    fi
    # Prefer the usual locations, then use Spotlight for a renamed/moved Xcode.
    for task_app in /Applications/Xcode.app /Applications/Xcode*.app "$HOME"/Applications/Xcode*.app; do
        task_candidate="$task_app/Contents/Developer"
        if tuttofare_valid_developer_dir "$task_candidate"; then
            export DEVELOPER_DIR="$task_candidate"
            return 0
        fi
    done
    while IFS= read -r task_app; do
        task_candidate="$task_app/Contents/Developer"
        if tuttofare_valid_developer_dir "$task_candidate"; then
            export DEVELOPER_DIR="$task_candidate"
            return 0
        fi
    done < <(/usr/bin/mdfind 'kMDItemCFBundleIdentifier == "com.apple.dt.Xcode"' 2>/dev/null)
    printf '%s\n' 'Non trovo Xcode completo. Apri Xcode, poi riprova; non è stato modificato xcode-select.' >&2
    return 1
}

tuttofare_python() {
    if [ -x /usr/bin/python3 ]; then
        TASK_PYTHON=/usr/bin/python3
    else
        TASK_PYTHON="$(command -v python3 || true)"
    fi
    if [ -z "$TASK_PYTHON" ]; then
        printf '%s\n' 'Python 3 non disponibile. Installa/completa gli strumenti di Xcode prima di continuare.' >&2
        return 1
    fi
    export TASK_PYTHON
    "$TASK_PYTHON" -c 'import sys; assert sys.version_info >= (3, 9), "Python 3.9 o successivo richiesto"'
}
