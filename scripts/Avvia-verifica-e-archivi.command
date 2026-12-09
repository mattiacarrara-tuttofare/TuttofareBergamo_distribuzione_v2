#!/bin/bash
TASK_SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
"$TASK_SCRIPT_DIR/prepare-archives.sh" "$@"
TASK_STATUS=$?
if [ -t 0 ]; then
    printf '\nPremi Invio per chiudere questa finestra.\n'
    read -r TASK_DISMISS
fi
exit "$TASK_STATUS"
