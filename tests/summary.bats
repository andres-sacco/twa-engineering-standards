#!/usr/bin/env bats
# scripts/summary.sh: la tabla de twa-standards, twa-results.json y los controles en block sin evaluar

load helpers

setup() {
  setup_common
  RESULTS="${BATS_TEST_TMPDIR}/results"
  OUT="${BATS_TEST_TMPDIR}/twa-results.json"
  mkdir -p "$RESULTS"
}

control() { # control ID: el objeto del control en twa-results.json
  jq -c --arg id "$1" '.controls[] | select(.id == $id)' "$OUT"
}

@test "un control en block sin resultado, con su job presente, queda sin evaluar" {
  result_line API-01 warn fail build >"$RESULTS/build.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"API-01":"warn","API-02":"block"}' "$OUT"
  [ "$status" -eq 0 ]
  [ "$(step_output unevaluated)" = "API-02" ]
  [ "$(control API-02 | jq -r '.result')" = "none" ]
  [ "$(control API-02 | jq -r '.unevaluated')" = "true" ]
}

@test "un control en block con skip queda sin evaluar" {
  result_line ARC-01 block skip build >"$RESULTS/build.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"ARC-01":"block"}' "$OUT"
  [ "$(step_output unevaluated)" = "ARC-01" ]
}

@test "si su job no dejó resultados (cuota de artifacts), no cuenta como sin evaluar" {
  result_line BLD-02 block ok build >"$RESULTS/build.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"BLD-02":"block","SEC-03":"block"}' "$OUT"
  [ "$status" -eq 0 ]
  [ "$(step_output unevaluated)" = "" ]
  [ "$(control SEC-03 | jq -r '.result')" = "none" ]
}

@test "un control en warn sin resultado no cuenta como sin evaluar" {
  result_line BLD-02 block ok build >"$RESULTS/build.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"BLD-02":"block","API-02":"warn"}' "$OUT"
  [ "$(step_output unevaluated)" = "" ]
}

@test "si un control reporta más de una vez (SEC-02), cuenta el peor resultado" {
  result_line SEC-02 warn ok build >"$RESULTS/build.jsonl"
  result_line SEC-02 warn fail security >"$RESULTS/security.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"SEC-02":"warn"}' "$OUT"
  [ "$(control SEC-02 | jq -r '.result')" = "fail" ]
}

@test "sin ningún resultado, el resumen sale igual y nada queda sin evaluar" {
  run "$S/summary.sh" "${BATS_TEST_TMPDIR}/no-existe" '{"BLD-02":"block"}' "$OUT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"No llegó el resultado de ningún job"* ]]
  [ "$(step_output unevaluated)" = "" ]
}

@test "un control apagado queda en off" {
  result_line BLD-02 block ok build >"$RESULTS/build.jsonl"
  run "$S/summary.sh" "$RESULTS" '{"BLD-02":"block","DKR-01":"off"}' "$OUT"
  [ "$(control DKR-01 | jq -r '.result')" = "off" ]
}
