#!/usr/bin/env bash
# Check `Renovate automerge` de java-ci.yml, solo en los PRs de Renovate (ramas renovate/*): falla si un control con
# `blocksAutomerge: true` en config/controls.yml (SEC-03, SEC-05, DKR-03) encontró algo, aunque esté en warn. Un patch
# que trae una vulnerabilidad o una licencia no permitida no se mergea solo.
# No es un check requerido: una persona puede mergear el PR igual. Renovate mergea solo con todos los checks del PR en
# verde (platformAutomerge: false en renovate/default.json), así que este check rojo lo frena.
# Sin resultados (twa-results no se pudo subir o bajar) también falla: si no se sabe, no se mergea solo.
# Uso: renovate-automerge.sh TWA_RESULTS_JSON
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

results="$1"

if [[ ! -s "$results" ]]; then
  echo "::error title=Renovate automerge::No llegó twa-results (¿cuota de artifacts?): sin resultados, Renovate no mergea solo. Revisar el PR y mergearlo a mano"
  exit 1
fi

blocking="$(yq -o=json -I=0 '[.controls | to_entries | .[] | select(.value.blocksAutomerge == true) | .key]' "$CATALOG")"
mapfile -t found < <(jq -r --argjson ids "$blocking" \
  '.controls[] | select(.id as $id | $ids | index($id)) | select(.result == "fail") | "\(.id): \(.detail)"' "$results")

summary "## Renovate automerge"
summary ""
if ((${#found[@]} == 0)); then
  summary "Sin hallazgos en $(jq -r 'join(", ")' <<<"$blocking"): Renovate puede mergear solo si el resto de los checks está en verde."
  echo "Sin hallazgos en los controles que frenan el automerge ($(jq -r 'join(", ")' <<<"$blocking"))"
  exit 0
fi

summary "Renovate **no** mergea solo este PR: estos controles encontraron algo (aunque estén en warn)."
summary ""
for f in "${found[@]}"; do
  summary "* ${f//|/\\|}"
  echo "::error title=Renovate automerge::${f}"
done
summary ""
summary "Si el hallazgo ya estaba en la rama principal (no lo trae este PR), se puede mergear a mano."
exit 1
