#!/usr/bin/env bash
# Backwards-compatible wrapper; canonical script lives in skills/haddock/scripts/locate-dep.sh.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
exec "${SCRIPT_DIR}/../skills/haddock/scripts/locate-dep.sh" "$@"
