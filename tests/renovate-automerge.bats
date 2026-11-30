#!/usr/bin/env bats
# scripts/renovate-automerge.sh: el check que deja a Renovate mergear solo con todo en verde, sin avisos

load helpers

setup() {
  setup_common
  RESULTS="${BATS_TEST_TMPDIR}/twa-results.json"
}

@test "pasa con todos los controles en ok o apagados" {
  echo '{"controls":[{"id":"SEC-03","severity":"warn","result":"ok","detail":""},{"id":"DKR-01","severity":"off","result":"off","detail":""}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Todos los controles en verde, sin avisos"* ]]
}

@test "falla con un aviso en warn de cualquier control (TST-01)" {
  echo '{"controls":[{"id":"SEC-03","severity":"warn","result":"ok","detail":""},{"id":"TST-01","severity":"warn","result":"fail","detail":"55%"}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"TST-01 (warn): 55%"* ]]
}

@test "falla con una vulnerabilidad de SEC-03 en warn" {
  echo '{"controls":[{"id":"SEC-03","severity":"warn","result":"fail","detail":"netty 4.1.0"}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SEC-03 (warn): netty 4.1.0"* ]]
}

@test "falla con un control sin evaluar (skip o sin resultado)" {
  echo '{"controls":[{"id":"API-02","severity":"warn","result":"none","detail":""},{"id":"ARC-01","severity":"block","result":"skip","detail":""}]}' >"$RESULTS"
  run "$S/renovate-automerge.sh" "$RESULTS"
  [ "$status" -eq 1 ]
  [[ "$output" == *"API-02 (warn): sin evaluar"* ]]
  [[ "$output" == *"ARC-01 (block): sin evaluar"* ]]
}

@test "falla si no llegó twa-results" {
  run "$S/renovate-automerge.sh" "${BATS_TEST_TMPDIR}/no-existe.json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"No llegó twa-results"* ]]
}
