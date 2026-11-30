#!/usr/bin/env bats
# scripts/lib.sh: report (lo que decide si un control falla), record, event_range y la lectura del pom efectivo

load helpers

setup() {
  setup_common
  # shellcheck source=scripts/lib.sh
  source "$S/lib.sh"
}

@test "report: un fallo en block devuelve 1" {
  run report BLD-02 block fail "x"
  [ "$status" -eq 1 ]
  [[ "$output" == *"::error title=BLD-02"* ]]
}

@test "report: un fallo en warn avisa y devuelve 0" {
  run report TST-01 warn fail "x"
  [ "$status" -eq 0 ]
  [[ "$output" == *"::warning title=TST-01"* ]]
}

@test "report: ok y skip devuelven 0 aunque el control esté en block" {
  run report BLD-02 block ok ""
  [ "$status" -eq 0 ]
  run report ARC-01 block skip ""
  [ "$status" -eq 0 ]
}

@test "record deja una línea JSON por control, con su job" {
  export TWA_RESULTS_FILE="${BATS_TEST_TMPDIR}/r/build.jsonl" TWA_JOB=build
  report TST-01 warn fail "55%" || true
  [ "$(jq -r '"\(.id) \(.severity) \(.result) \(.detail) \(.job)"' "$TWA_RESULTS_FILE")" = "TST-01 warn fail 55% build" ]
}

@test "event_range: en un PR, base..head" {
  PR_BASE=aaa PR_HEAD=bbb run event_range
  [ "$output" = "aaa..bbb" ]
}

@test "event_range: en un push, before..sha" {
  PUSH_BEFORE=ccc GITHUB_SHA=ddd run event_range
  [ "$output" = "ccc..ddd" ]
}

@test "event_range: el push de una rama nueva (before en ceros) no tiene rango" {
  PUSH_BEFORE=0000000000000000000000000000000000000000 GITHUB_SHA=ddd run event_range
  [ "$output" = "" ]
}

@test "pom_versions encuentra la versión sin importar el orden de los elementos" {
  cat >"${BATS_TEST_TMPDIR}/pom.xml" <<'XML'
<projects>
  <project><dependencies>
    <dependency><version>0.2.0</version><groupId>com.twa</groupId><scope>test</scope><artifactId>twa-layered-rules</artifactId></dependency>
  </dependencies></project>
  <project><dependencies>
    <dependency><groupId>com.twa</groupId><artifactId>twa-layered-rules</artifactId><!-- c --><version>0.1.0</version></dependency>
  </dependencies></project>
</projects>
XML
  run pom_versions "${BATS_TEST_TMPDIR}/pom.xml" twa-layered-rules
  [ "$status" -eq 0 ]
  [ "$(sort -V <<<"$output" | paste -sd' ' -)" = "0.1.0 0.2.0" ]
}

@test "xml_count cuenta los elementos en cualquier nivel" {
  echo '<project><a><rules><requireMavenVersion><version>3.9</version></requireMavenVersion></rules></a></project>' \
    >"${BATS_TEST_TMPDIR}/pom.xml"
  [ "$(xml_count "${BATS_TEST_TMPDIR}/pom.xml" requireMavenVersion)" = "1" ]
  [ "$(xml_count "${BATS_TEST_TMPDIR}/pom.xml" requireJavaVersion)" = "0" ]
}
