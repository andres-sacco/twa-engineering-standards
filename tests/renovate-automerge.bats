#!/usr/bin/env bats
# scripts/renovate-automerge.sh: el check que frena el automerge de Renovate

load helpers

setup() {
  setup_common
  RESULTS="${BATS_TEST_TMPDIR}/twa-results.json"
}

@test "falla si SEC-03 encontró algo, aunque esté en warn" {
  echo '{"controls":[{"id":"SEC-03","severity":"warn","result":"fail","detail":"netty 4.1.0"}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SEC-03: netty 4.1.0"* ]]
}

@test "pasa si solo fallan controles que no frenan el automerge" {
  echo '{"controls":[{"id":"SEC-03","severity":"warn","result":"ok","detail":""},{"id":"TST-01","severity":"warn","result":"fail","detail":"55%"}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 0 ]
}

@test "falla si no llegó twa-results" {
  run "$S/renovate-automerge.sh" "${BATS_TEST_TMPDIR}/no-existe.json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"No llegó twa-results"* ]]
}
