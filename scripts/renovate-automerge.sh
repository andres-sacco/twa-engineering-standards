#!/usr/bin/env bash
# Check `Renovate automerge` de java-ci.yml, solo en los PRs de Renovate (ramas renovate/*): pasa solo si todo el
# pipeline quedó en verde, sin avisos. Falla si algún control encontró algo, aunque esté en warn (⚠️), o si alguno que
# corre no se pudo evaluar (sin resultado). Los apagados (off) no cuentan.
# No es un check requerido: una persona puede mergear el PR igual. Renovate mergea solo con todos los checks del PR en
# verde (platformAutomerge: false en renovate/default.json), así que este check rojo lo frena. Un aviso que ya estaba
# en la rama principal también lo frena: hasta que se arregle o se suprima, los PRs de Renovate se mergean a mano.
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

# Una línea por control que no quedó en verde: "ID (severidad): detalle"
mapfile -t found < <(jq -r '.controls[] | select(.result != "off" and .result != "ok")
  | "\(.id) (\(.severity)): \(if .result == "fail" then (.detail | if . == "" then "falló" else . end)
     else "sin evaluar" end)"' "$results")

summary "## Renovate automerge"
summary ""
if ((${#found[@]} == 0)); then
  summary "Todos los controles en verde, sin avisos: Renovate puede mergear solo si el resto de los checks también lo está."
  echo "Todos los controles en verde, sin avisos"
  exit 0
fi

summary "Renovate **no** mergea solo este PR: estos controles no quedaron en verde (también cuentan los avisos en warn)."
summary ""
for f in "${found[@]}"; do
  summary "* ${f//|/\\|}"
  echo "::error title=Renovate automerge::${f}"
done
summary ""
summary "Si el aviso ya estaba en la rama principal (no lo trae este PR), se puede mergear a mano."
exit 1
