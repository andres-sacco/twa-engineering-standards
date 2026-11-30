#!/usr/bin/env bash
# SEC-02 (Semgrep CE): análisis estático de seguridad del código fuente con las reglas de semgrep/semgrep-rules en el
# commit fijado en lib.sh (SEMGREP_RULES_REF): las carpetas de params.semgrepRules (default java). params.semgrepConfigs
# suma otras reglas (del registry, p/…, o archivos del repo): esas no quedan fijadas. No mira los tests (src/test). Cuenta los hallazgos de severidad media o
# más (ERROR/WARNING, o HIGH/MEDIUM en las versiones nuevas); los informativos no cuentan.
# Un falso positivo se suprime con un comentario `// nosemgrep: <id de la regla>` en la línea, con la razón al lado.
# Uso: check-sast.sh SEVERIDAD PARAMS_JSON (en working-directory)
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

severity="$1"
params="$2"
[[ "$severity" == "off" ]] && exit 0

reports="$(reports_dir)"
commit="${SEMGREP_RULES_REF#*@}"
rules_dir="${RUNNER_TEMP:-${HOME}/.cache}/twa-semgrep-rules/${commit}"

# Las reglas en ese commit, una vez por máquina (en CI, una por job)
if [[ ! -d "${rules_dir}/java" ]]; then
  mkdir -p "$rules_dir"
  if ! curl -fsSL "https://codeload.github.com/semgrep/semgrep-rules/tar.gz/${commit}" |
    tar -xz -C "$rules_dir" --strip-components=1; then
    rm -rf "$rules_dir"
    report SEC-02 "$severity" fail "No se pudieron bajar las reglas de Semgrep (semgrep-rules@${commit:0:7}): ver el log de este step"
    exit $?
  fi
fi

mapfile -t packs < <(jq -r '."SEC-02".semgrepRules // ["java"] | .[]' <<<"$params")
mapfile -t extra < <(jq -r '."SEC-02".semgrepConfigs // [] | .[]' <<<"$params")
args=()
configs=()
for p in "${packs[@]}"; do
  if [[ ! -d "${rules_dir}/${p}" ]]; then
    report SEC-02 "$severity" fail "semgrepRules: ${p} no es una carpeta de semgrep-rules@${commit:0:7}"
    exit $?
  fi
  args+=(--config "${rules_dir}/${p}")
  configs+=("semgrep-rules@${commit:0:7}/${p}")
done
for c in "${extra[@]}"; do
  args+=(--config "$c")
  configs+=("$c")
done

if ! pytool semgrep semgrep scan "${args[@]}" --metrics=off --quiet \
  --exclude '**/src/test/**' --json-output "${reports}/semgrep.json" --sarif-output "${reports}/semgrep.sarif" .; then
  report SEC-02 "$severity" fail "Semgrep no pudo correr: ver el log de este step"
  exit $?
fi

findings='[.results[] | select(.extra.severity | IN("INFO", "LOW") | not)]'
count="$(jq "${findings} | length" "${reports}/semgrep.json")"
jq -r "${findings} | .[:20][] | [.check_id, .path, .start.line, (.extra.message | gsub(\"[\\r\\n]+\"; \" \"))] | @tsv" \
  "${reports}/semgrep.json" |
  while IFS=$'\t' read -r rule file line message; do
    annotate "$severity" "SEC-02 Semgrep" "${rule##*.}: ${message}" "$file" "$line"
  done

if ((count == 0)); then
  report SEC-02 "$severity" ok "Semgrep (${configs[*]}): sin hallazgos"
else
  rules="$(jq -r "${findings} | map(.check_id | split(\".\") | last) | unique | join(\", \")" "${reports}/semgrep.json")"
  report SEC-02 "$severity" fail "Semgrep encontró ${count} (${rules}): ver las anotaciones y el artifact security-reports"
fi
