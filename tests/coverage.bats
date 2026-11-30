#!/usr/bin/env bats
# scripts/coverage.sh: TST-01 (mínimo) y TST-02 (contra la rama principal)

load helpers

setup() {
  setup_common
  cd "$BATS_TEST_TMPDIR"
  mkdir -p modulo/target/site/jacoco
  # 80 líneas cubiertas de 100
  printf 'GROUP,PACKAGE,CLASS,INSTRUCTION_MISSED,INSTRUCTION_COVERED,BRANCH_MISSED,BRANCH_COVERED,LINE_MISSED,LINE_COVERED\ng,p,C,0,0,0,0,20,80\n' \
    >modulo/target/site/jacoco/jacoco.csv
  OUT="${BATS_TEST_TMPDIR}/coverage.json"
  NO_BASE="${BATS_TEST_TMPDIR}/sin-base.json"
}

params() { # params MINIMO MAX_DROP
  printf '{"TST-01":{"minLineCoverage":%s},"TST-02":{"maxDrop":%s}}' "$1" "$2"
}

@test "TST-01 pasa por encima del mínimo y deja la cobertura en el JSON" {
  run "$S/coverage.sh" warn off "$(params 60 0.5)" "$NO_BASE" "$OUT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"[TST-01]"*"OK. 80.00%"* ]]
  [ "$(jq -r '.line' "$OUT")" = "80.00" ]
}

@test "TST-01 debajo del mínimo: en warn avisa y no falla" {
  run "$S/coverage.sh" warn off "$(params 90 0.5)" "$NO_BASE" "$OUT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"::warning title=TST-01"* ]]
}

@test "TST-01 debajo del mínimo: en block falla" {
  run "$S/coverage.sh" block off "$(params 90 0.5)" "$NO_BASE" "$OUT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"::error title=TST-01"* ]]
}

@test "TST-02 falla si baja más que la tolerancia" {
  echo '{"line": 81.00}' >"${BATS_TEST_TMPDIR}/base.json"
  run "$S/coverage.sh" off block "$(params 60 0.5)" "${BATS_TEST_TMPDIR}/base.json" "$OUT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Baja 1.00 puntos"* ]]
}

@test "TST-02 pasa si baja dentro de la tolerancia" {
  echo '{"line": 80.30}' >"${BATS_TEST_TMPDIR}/base.json"
  run "$S/coverage.sh" off block "$(params 60 0.5)" "${BATS_TEST_TMPDIR}/base.json" "$OUT"
  [ "$status" -eq 0 ]
}

@test "TST-02 sin línea de base pasa, pero dice que no comparó y avisa" {
  run "$S/coverage.sh" off block "$(params 60 0.5)" "$NO_BASE" "$OUT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"::notice title=TST-02 sin línea de base"* ]]
  [[ "$output" == *"No comparado"* ]]
}

@test "sin reportes de JaCoCo, TST-01 falla con su severidad" {
  rm -r modulo
  run "$S/coverage.sh" block off "$(params 60 0.5)" "$NO_BASE" "$OUT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"No hay reportes de JaCoCo"* ]]
}
