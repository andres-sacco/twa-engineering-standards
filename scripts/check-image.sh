#!/usr/bin/env bash
# DKR-03: vulnerabilidades de la imagen que se publica, con Trivy sobre la imagen construida: los paquetes del sistema
# operativo (la imagen base) y las librerías Java del jar que quedó adentro. Cuenta solo las de severidad
# params.severities (default CRITICAL y HIGH) con versión corregida.
# Las librerías también las revisa SEC-03 sobre el SBOM de Maven: una CVE puede salir en los dos. DKR-03 mira lo que de
# verdad llega a la imagen (el Dockerfile recompila el jar), SEC-03 lo que resuelve el pom.
# El mismo escaneo busca secretos en todas las capas (trivy-image.json): los lee DKR-04.
# Una vulnerabilidad aceptada va en .trivyignore.yaml (como SEC-03), con statement y expired_at.
# Uso: check-image.sh SEVERIDAD PARAMS_JSON IMAGEN (en working-directory). Con SEVERIDAD off solo escanea.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

severity="$1"
params="$2"
image="$3"
reports="$(reports_dir)"
levels="$(jq -r '."DKR-03".severities // ["CRITICAL", "HIGH"] | join(",")' <<<"$params")"
ignore=()
for f in .trivyignore.yaml .trivyignore; do
  if [[ -f "$f" ]]; then
    ignore=(--ignorefile "/src/${f}")
    break
  fi
done

trivy() {
  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v "${PWD}:/src:ro" -v "${reports}:/reports" \
    -v twa-trivy-cache:/root/.cache/trivy "aquasec/trivy:${TRIVY_VERSION}" "$@"
}

# Todas las severidades: el filtro de Trivy también se aplicaría a los secretos. Las vulnerabilidades se filtran abajo
if ! trivy image --quiet --scanners vuln,secret --pkg-types os,library --ignore-unfixed "${ignore[@]}" \
  --format json --output /reports/trivy-image.json "$image"; then
  set_output result fail
  [[ "$severity" == "off" ]] || report DKR-03 "$severity" fail "Trivy no pudo escanear la imagen: ver el log de este step"
  exit $?
fi
set_output result ok
trivy convert --quiet --format sarif --output /reports/trivy-image.sarif /reports/trivy-image.json || true
[[ "$severity" == "off" ]] && exit 0

levels_json="$(jq -c '."DKR-03".severities // ["CRITICAL", "HIGH"]' <<<"$params")"
# Una línea por vulnerabilidad: de dónde viene (os: la imagen base; library: un jar) y sus datos
jq -r --argjson levels "$levels_json" '
  [.Results[]? | (if .Class == "os-pkgs" then "os" else "library" end) as $kind | .Target as $target
   | .Vulnerabilities[]? | select(.Severity | IN($levels[]))
   | {kind: $kind, target: $target, severity: .Severity, pkg: .PkgName, installed: .InstalledVersion,
      fixed: .FixedVersion, id: .VulnerabilityID, path: (.PkgPath // $target)}]
  | unique_by(.kind, .pkg, .id) | .[] | [.kind, .severity, .pkg, .installed, .fixed, .id, .path] | @tsv' \
  "${reports}/trivy-image.json" >"${reports}/dkr03-findings.tsv"
os="$(jq -r '.Metadata.OS | "\(.Family) \(.Name)"' "${reports}/trivy-image.json")"

head -20 "${reports}/dkr03-findings.tsv" |
  while IFS=$'\t' read -r kind level pkg installed fixed id target; do
    if [[ "$kind" == "os" ]]; then
      annotate "$severity" "DKR-03 Trivy" "${id} (${level}) en ${pkg} ${installed} de la imagen base: corregida en ${fixed}"
    else
      annotate "$severity" "DKR-03 Trivy" "${id} (${level}) en ${pkg} ${installed}, librería del jar de la imagen (${target}): corregida en ${fixed}"
    fi
  done

# Cuántas y qué paquetes, por origen
count_os="$(awk -F'\t' '$1 == "os"' "${reports}/dkr03-findings.tsv" | wc -l)"
count_lib="$(awk -F'\t' '$1 == "library"' "${reports}/dkr03-findings.tsv" | wc -l)"
pkgs() { awk -F'\t' -v k="$1" '$1 == k {print $3}' "${reports}/dkr03-findings.tsv" | sort -u | head -5 | paste -sd, - | sed 's/,/, /g'; }

if ((count_os + count_lib == 0)); then
  report DKR-03 "$severity" ok "Imagen ${os}: sin vulnerabilidades ${levels} con versión corregida en el sistema operativo ni en las librerías del jar"
else
  parts=()
  ((count_os == 0)) || parts+=("${count_os} del sistema operativo ($(pkgs os)): reconstruir con la imagen base actualizada (Renovate actualiza el digest)")
  ((count_lib == 0)) || parts+=("${count_lib} de las librerías del jar ($(pkgs library)): actualizar la dependencia, como en SEC-03")
  report DKR-03 "$severity" fail "Imagen ${os}: vulnerabilidades ${levels} con versión corregida: $(printf '%s; ' "${parts[@]}" | sed 's/; $//')"
fi
