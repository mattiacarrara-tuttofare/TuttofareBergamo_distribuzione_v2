#!/bin/bash
TASK_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
exec "$TASK_ROOT/scripts/Avvia-verifica-e-archivi.command" "$@"
