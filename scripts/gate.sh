#!/usr/bin/env bash
# El resultado del job twa-standards (el check que se exige): falla si falló o se canceló algún job (un control en
# block falla su job), o si un control en block quedó sin evaluar porque un paso anterior en warn falló y lo salteó
# (salida `unevaluated` de summary.sh). Un job salteado (todos sus controles en off) no cuenta.
# Uso: gate.sh NEEDS_JSON [UNEVALUATED]. NEEDS_JSON: toJSON(needs) del job twa-standards.
set -euo pipefail

needs="$1"
unevaluated="${2:-}"

failed="$(jq -r 'to_entries[] | select(.value.result == "failure" or .value.result == "cancelled") | .key' <<<"$needs")"
if [[ -n "$failed" ]]; then
  echo "::error::Fallaron: $(tr '\n' ' ' <<<"$failed")(los controles en block; ver el resumen de este job)"
  exit 1
fi
if [[ -n "$unevaluated" ]]; then
  echo "::error::En block y sin evaluar: ${unevaluated} (un paso anterior falló y los salteó; ver el resumen de este job)"
  exit 1
fi
echo "Todos los controles en block pasaron. Los avisos (warn) están en el resumen de este job."
