#!/usr/bin/env bash
# make test: los tests de scripts/ con bats (tests/*.bats), con la versión fijada acá. make lint también los corre.
# Necesita npx, jq, yq y git.
set -euo pipefail

# renovate: datasource=npm depName=bats
BATS_VERSION="1.13.0"

cd "$(dirname "${BASH_SOURCE[0]}")/.."
echo "bats ${BATS_VERSION}"
npx --yes --quiet --package "bats@${BATS_VERSION}" -- bats tests/
