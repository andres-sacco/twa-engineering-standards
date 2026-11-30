#!/usr/bin/env bash
# make test: los tests de scripts/ con bats (tests/*.bats), con la versión de tools/npm/bats. make lint también los
# corre. Necesita npm, jq, yq y git.
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

cd "$STANDARDS_DIR"
npmtool bats bats tests/
