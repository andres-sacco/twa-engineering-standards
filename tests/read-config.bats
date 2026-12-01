#!/usr/bin/env bats
# scripts/read-config.sh: el .twa-standards.yml de un repo contra el schema y el catálogo (severidades, minSeverity)

load helpers

setup() {
  setup_common
  cd "$BATS_TEST_TMPDIR"
}

config() { # config CONTROLES_YAML: un .twa-standards.yml de servicio con esos controles
  printf 'version: 1\ntype: service\ncontrols:\n%s\n' "$1" >.twa-standards.yml
}

@test "SEC-01 no se puede apagar, ni con reason" {
  config '  SEC-01:
    severity: "off"
    reason: El escaneo da falsos positivos en los tests'
  run "$S/read-config.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SEC-01: no se puede bajar de block"* ]]
}

@test "BLD-02 no se puede bajar a warn, ni con reason" {
  config '  BLD-02:
    severity: warn
    reason: Los tests de integración son inestables'
  run "$S/read-config.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"BLD-02: no se puede bajar de block"* ]]
}

@test "ARC-01 no se puede bajar, ni con reason" {
  config '  ARC-01:
    severity: warn
    reason: Migración de capas en curso'
  run "$S/read-config.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ARC-01: no se puede bajar de block"* ]]
}

@test "un control sin minSeverity se puede bajar con reason" {
  config '  DKR-02:
    severity: "off"
    reason: El servicio de prueba no tiene Dockerfile propio'
  run "$S/read-config.sh"
  [ "$status" -eq 0 ]
  [[ "$(step_output severities)" == *'"DKR-02":"off"'* ]]
}

@test "bajar una severidad sin reason sigue fallando" {
  config '  BLD-01:
    severity: warn'
  run "$S/read-config.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"necesita 'reason'"* ]]
}

@test "repetir la severidad mínima (block) es válido" {
  config '  SEC-01:
    severity: block'
  run "$S/read-config.sh"
  [ "$status" -eq 0 ]
  [[ "$(step_output severities)" == *'"SEC-01":"block"'* ]]
}
