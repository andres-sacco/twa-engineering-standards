#!/usr/bin/env bats
# scripts/gate.sh: el resultado del job twa-standards, el check que se exige

load helpers

setup() { setup_common; }

@test "pasa si todos los jobs pasaron o se saltearon" {
  run "$S/gate.sh" '{"config":{"result":"success"},"style":{"result":"skipped"},"build":{"result":"success"}}' ""
  [ "$status" -eq 0 ]
  [[ "$output" == *"Todos los controles en block pasaron"* ]]
}

@test "falla si falló un job, y dice cuál" {
  run "$S/gate.sh" '{"config":{"result":"success"},"build":{"result":"failure"}}' ""
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fallaron: build"* ]]
}

@test "falla si se canceló un job (por ejemplo, por timeout)" {
  run "$S/gate.sh" '{"config":{"result":"success"},"image":{"result":"cancelled"}}' ""
  [ "$status" -eq 1 ]
  [[ "$output" == *"image"* ]]
}

@test "falla si un control en block quedó sin evaluar, aunque todos los jobs pasaron" {
  run "$S/gate.sh" '{"config":{"result":"success"},"build":{"result":"success"}}' "API-02 API-03"
  [ "$status" -eq 1 ]
  [[ "$output" == *"En block y sin evaluar: API-02 API-03"* ]]
}
