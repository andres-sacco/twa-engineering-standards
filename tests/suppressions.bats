#!/usr/bin/env bats
# scripts/check-suppressions.sh: GOV-01 (excepciones nuevas) y GOV-02 (razón y vencimiento)

load helpers

setup() {
  setup_common
  cd "$BATS_TEST_TMPDIR"
  git init -q .
  git config user.email test@example.com
  git config user.name test
  printf 'version: 1\ntype: service\n' >.twa-standards.yml
  mkdir -p src/main/java
  echo 'class A {}' >src/main/java/A.java
  git add -A
  git commit -qm base
  BASE="$(git rev-parse HEAD)"
}

commit_all() {
  git add -A
  git commit -qm cambios
  HEAD_SHA="$(git rev-parse HEAD)"
}

@test "sin cambios, GOV-01 y GOV-02 pasan" {
  run "$S/check-suppressions.sh" warn warn "${BASE}..${BASE}" .twa-standards.yml
  [ "$status" -eq 0 ]
  [[ "$output" == *"[GOV-01]"*"OK"* ]]
  [[ "$output" == *"[GOV-02]"*"OK"* ]]
}

@test "GOV-01 avisa un archivo de supresión, un nosemgrep y una severidad bajada" {
  printf '# falso positivo del test\nabc:f:r:1\n' >.gitleaksignore
  printf 'class A {\n  int x; // nosemgrep: java.md5 no es para contraseñas\n}\n' >src/main/java/A.java
  printf 'version: 1\ntype: service\ncontrols:\n  BLD-04:\n    severity: "off"\n    reason: Conflicto de Netty hasta subir Spring Boot\n' >.twa-standards.yml
  commit_all
  run "$S/check-suppressions.sh" warn off "${BASE}..${HEAD_SHA}" .twa-standards.yml
  [ "$status" -eq 0 ]
  [[ "$output" == *".gitleaksignore"* ]]
  [[ "$output" == *"src/main/java/A.java:2"* ]]
  [[ "$output" == *"BLD-04 baja de warn a off"* ]]
  [[ "$output" == *"agregan o cambian 3 excepciones"* ]]
}

@test "GOV-01 en block falla si hay excepciones nuevas" {
  printf '# razón\nabc:f:r:1\n' >.gitleaksignore
  commit_all
  run "$S/check-suppressions.sh" block off "${BASE}..${HEAD_SHA}" .twa-standards.yml
  [ "$status" -eq 1 ]
}

@test "GOV-01 sin rango no compara" {
  run "$S/check-suppressions.sh" warn off "" .twa-standards.yml
  [ "$status" -eq 0 ]
  [[ "$output" == *"Sin commits anteriores para comparar"* ]]
}

@test "GOV-02 marca las supresiones sin razón o sin vencimiento" {
  printf 'abc:f:r:1\n' >.gitleaksignore
  printf 'vulnerabilities:\n  - id: CVE-2026-1\n    statement: no se usa\n' >.trivyignore.yaml
  printf '<FindBugsFilter>\n  <Match><Class name="A"/></Match>\n</FindBugsFilter>\n' >spotbugs-exclude.xml
  printf 'class A {\n  int x; // nosemgrep\n}\n' >src/main/java/A.java
  commit_all
  run "$S/check-suppressions.sh" off warn "" .twa-standards.yml
  [ "$status" -eq 0 ]
  [[ "$output" == *"file=.gitleaksignore,line=1"* ]]
  [[ "$output" == *"CVE-2026-1: falta statement o expired_at"* ]]
  [[ "$output" == *"file=spotbugs-exclude.xml,line=2"* ]]
  [[ "$output" == *"file=src/main/java/A.java,line=2"* ]]
  [[ "$output" == *"4 supresiones sin razón"* ]]
}

@test "GOV-02 acepta las supresiones con su razón y su vencimiento" {
  printf '# falso positivo\nabc:f:r:1\n' >.gitleaksignore
  printf 'vulnerabilities:\n  - id: CVE-2026-1\n    statement: no se usa\n    expired_at: 2099-01-31\n' >.trivyignore.yaml
  printf '<FindBugsFilter>\n  <!-- Generado por MapStruct -->\n  <Match><Class name="A"/></Match>\n</FindBugsFilter>\n' >spotbugs-exclude.xml
  commit_all
  run "$S/check-suppressions.sh" off block "" .twa-standards.yml
  [ "$status" -eq 0 ]
}

@test "GOV-02 marca una excepción de .twa-standards.yml con until vencido" {
  printf 'version: 1\ntype: service\ncontrols:\n  BLD-04:\n    severity: "off"\n    reason: Conflicto de Netty hasta subir Spring Boot\n    until: 2020-01-31\n' >.twa-standards.yml
  commit_all
  run "$S/check-suppressions.sh" off block "" .twa-standards.yml
  [ "$status" -eq 1 ]
  [[ "$output" == *"BLD-04: la excepción venció el 2020-01-31"* ]]
}
