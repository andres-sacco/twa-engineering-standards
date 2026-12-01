#!/usr/bin/env bats
# scripts/check-licenses.sh: SEC-05, licencias del SBOM contra la lista permitida

load helpers

setup() {
  setup_common
  export REPORTS_DIR="${BATS_TEST_TMPDIR}/reports"
  mkdir -p "$REPORTS_DIR"
  PARAMS='{"SEC-05":{"allowedLicenses":["Apache-2.0","MIT"],"extraAllowedLicenses":[],"allowedComponents":[],"ownGroups":["com.twa"]}}'
}

bom() { # bom COMPONENTE_JSON…: un SBOM CycloneDX con esos componentes
  jq -n --argjson c "[$(IFS=,; echo "$*")]" '{components: $c}' >"${REPORTS_DIR}/bom.json"
}

@test "un subgrupo de un grupo propio (com.twa.flights) no necesita licencia" {
  bom '{"type":"library","group":"com.twa.flights","name":"twa-flights-provider-contract","version":"0.6.0","licenses":null}'
  run "$S/check-licenses.sh" block "$PARAMS"
  [ "$status" -eq 0 ]
  [[ "$output" == *"[SEC-05]"*"OK"* ]]
}

@test "el grupo propio exacto (com.twa) no necesita licencia" {
  bom '{"type":"library","group":"com.twa","name":"twa-layered-rules","version":"0.1.0"}'
  run "$S/check-licenses.sh" block "$PARAMS"
  [ "$status" -eq 0 ]
}

@test "un grupo que solo empieza igual (com.twadev) no es propio" {
  bom '{"type":"library","group":"com.twadev","name":"x","version":"1.0"}'
  run "$S/check-licenses.sh" block "$PARAMS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"com.twadev:x:1.0: sin licencia declarada"* ]]
}

@test "una dependencia de terceros sin licencia permitida falla" {
  bom '{"type":"library","group":"org.example","name":"gpl-lib","version":"1.0","licenses":[{"license":{"id":"GPL-3.0-only"}}]}'
  run "$S/check-licenses.sh" block "$PARAMS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"org.example:gpl-lib:1.0: GPL-3.0-only"* ]]
}

@test "con doble licencia pasa si una de las dos está permitida" {
  bom '{"type":"library","group":"ch.qos.logback","name":"logback-core","version":"1.5","licenses":[{"license":{"id":"EPL-2.0"}},{"license":{"id":"MIT"}}]}'
  run "$S/check-licenses.sh" block "$PARAMS"
  [ "$status" -eq 0 ]
}

@test "un componente en allowedComponents no se revisa" {
  bom '{"type":"library","group":"org.example","name":"gpl-lib","version":"1.0","licenses":[{"license":{"id":"GPL-3.0-only"}}]}'
  run "$S/check-licenses.sh" block "$(jq -c '."SEC-05".allowedComponents = ["org.example:gpl-lib"]' <<<"$PARAMS")"
  [ "$status" -eq 0 ]
}
