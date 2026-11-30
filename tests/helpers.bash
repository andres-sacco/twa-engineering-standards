# Comunes a los tests de scripts/ (bats). Cada test corre en su directorio temporal ($BATS_TEST_TMPDIR).

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
S="${REPO_ROOT}/scripts"

setup_common() {
  export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github-output"
  : >"$GITHUB_OUTPUT"
  unset GITHUB_STEP_SUMMARY TWA_RESULTS_FILE PR_BASE PR_HEAD PUSH_BEFORE GITHUB_SHA
}

# El valor de una salida del step (lo que el script escribió en $GITHUB_OUTPUT)
step_output() {
  grep "^$1=" "$GITHUB_OUTPUT" | tail -1 | cut -d= -f2-
}

# Un resultado de un control, como lo deja `record` en lib.sh
result_line() { # result_line ID SEVERIDAD RESULTADO [JOB]
  printf '{"id":"%s","name":"x","severity":"%s","result":"%s","detail":"","job":"%s"}\n' "$1" "$2" "$3" "${4:-}"
}
