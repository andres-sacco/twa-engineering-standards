#!/usr/bin/env bash
# BLD-03: el build compila para la versión de Java del .twa-standards.yml y exige versiones de Java y Maven con
# maven-enforcer-plugin (requireJavaVersion y requireMavenVersion en el pom efectivo).
# Uso: check-build-versions.sh SEVERIDAD JAVA (en el directorio del pom). Usa HELP_VERSION del entorno.
set -euo pipefail
# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

severity="$1" java="$2"
[[ "$severity" == "off" ]] && exit 0

problems=()
help="org.apache.maven.plugins:maven-help-plugin:${HELP_VERSION:?Falta HELP_VERSION (está en env: de java-ci.yml)}"
effective_pom="$(mktemp)"
trap 'rm -f "$effective_pom"' EXIT
mvn -B -ntp -q "${help}:effective-pom" -Doutput="$effective_pom" >/dev/null 2>&1 || true

# La versión de Java: la propiedad maven.compiler.release o, si el repo no la usa, <release> en la configuración de
# maven-compiler-plugin (en cualquier módulo)
release="$(mvn -B -ntp -q "${help}:evaluate" -Dexpression=maven.compiler.release -DforceStdout 2>/dev/null || true)"
if [[ -z "$release" || "$release" == "null object or invalid expression" ]] && [[ -s "$effective_pom" ]]; then
  release="$(yq -p=xml -oy '[.. | select(tag == "!!map" and .artifactId == "maven-compiler-plugin")
    | .configuration.release | select(. != null)] | .[0] // ""' "$effective_pom")"
fi
if [[ "$release" != "$java" ]]; then
  problems+=("compila para Java '${release:-sin maven.compiler.release}' y .twa-standards.yml dice ${java}")
fi
for rule in requireJavaVersion requireMavenVersion; do
  if [[ ! -s "$effective_pom" ]] || (("$(xml_count "$effective_pom" "$rule")" == 0)); then
    problems+=("maven-enforcer-plugin no tiene ${rule}")
  fi
done

if ((${#problems[@]} == 0)); then
  report BLD-03 "$severity" ok "Java ${java}"
else
  detail="$(printf '%s; ' "${problems[@]}")"
  detail="${detail%; }"
  report BLD-03 "$severity" fail "$detail"
fi
