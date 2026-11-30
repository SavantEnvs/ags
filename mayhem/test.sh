#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# 1) Upstream's own compiler suite (Compiler/test, googletest): parser, preprocessor, symbol table.
# 2) trac: compile mayhem/testdata/sample.trs to .tra, decompile it back, diff against the golden .trs.
# 3) agscc: compile mayhem/testdata/sample.asc and compare the script object against a golden sha256.
B="$SRC/mayhem/build"
D="$SRC/mayhem/testdata"
for b in compiler_test trac agscc; do
  [ -x "$B/$b" ] || { echo "missing $B/$b — build.sh must build it" >&2; emit_ctrf "gtest+golden" 0 1; exit 1; }
done
W="$(mktemp -d "${TMPDIR:-/tmp}/agstest.XXXXXX")"
trap 'rm -rf "$W"' EXIT
passed=0; failed=0

log="$W/gtest.log"
"$B/compiler_test" > "$log" 2>&1
gt_rc=$?
gt_pass=$(sed -n 's/^\[  PASSED  \] \([0-9]*\) test.*/\1/p' "$log" | tail -1)
gt_fail=$(sed -n 's/^\[  FAILED  \] \([0-9]*\) test.*, listed below.*/\1/p' "$log" | tail -1)
gt_pass=${gt_pass:-0}; gt_fail=${gt_fail:-0}
# upstream's suite has 88 tests; fewer passing (or none reported) is a failure
if [ "$gt_rc" -ne 0 ] || [ "$gt_pass" -lt 88 ]; then
  tail -30 "$log"
  [ "$gt_fail" -gt 0 ] || gt_fail=1
fi
passed=$((passed + gt_pass)); failed=$((failed + gt_fail))
echo "compiler_test: passed=$gt_pass failed=$gt_fail"

check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@"; then echo "PASS $name"; passed=$((passed+1)); else echo "FAIL $name"; failed=$((failed+1)); fi
}
trac_roundtrip() {
  (cd "$W" && "$B/trac" "$D/sample.trs" sample.tra >/dev/null && "$B/trac" -u sample.tra back.trs >/dev/null) &&
  diff -u "$D/sample.roundtrip.trs" "$W/back.trs"
}
trac_golden() {
  echo "d2cdfc20f76378809504340beac728598316ced81bb178f23f7d27f810ae67f1  $W/sample.tra" | sha256sum -c --quiet -
}
agscc_golden() {
  (cd "$W" && "$B/agscc" -o sample.o "$D/sample.asc" >/dev/null) &&
  echo "df3c0fe35553bc9f24daca05482c9fc3cb4f48db8ff0bf6b49c9f24c90f290e9  $W/sample.o" | sha256sum -c --quiet -
}
agscc_rejects() {
  printf 'void f() { int x = ; }\n' > "$W/bad.asc"
  ! (cd "$W" && "$B/agscc" -o bad.o "$W/bad.asc" >/dev/null 2>&1) && [ ! -s "$W/bad.o" ]
}
check trac_roundtrip trac_roundtrip
check trac_golden trac_golden
check agscc_golden agscc_golden
check agscc_rejects agscc_rejects

emit_ctrf "gtest+golden" "$passed" "$failed"
