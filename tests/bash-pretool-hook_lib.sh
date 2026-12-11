# shellcheck shell=sh disable=SC2034
# SC2034 disabled: `nl` is only used by the test scripts that source this file.
hook="$(cd "$(dirname "$0")" && pwd)/../bash-pretool-hook.sh"
failures=0
nl='
'
errf=$(mktemp)
trap 'rm -f "$errf"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  failures=$((failures + 1))
}

run() {
  rc=0
  out=$(jq -cn --arg c "$1" '{tool_input: {command: $c}}' | "$hook" 2>"$errf") || rc=$?
  err=$(cat "$errf")
}

check_block() {
  [ "$rc" -eq 0 ] || fail "expected exit 0, got $rc ($err) for [$2]"
  [ -z "$err" ] || fail "expected empty stderr, got [$err] for [$2]"
  got=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // "none"')
  [ "$got" = deny ] || fail "expected deny, got [$got] for [$2]"
  reason=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""')
  case $reason in
    "Blocked: $1"*) ;;
    *) fail "expected reason starting with [Blocked: $1], got [$reason] for [$2]" ;;
  esac
}

expect_block() {
  run "$2"
  check_block "$1" "$2"
}

expect_pass() {
  run "$1"
  [ "$rc" -eq 0 ] || fail "expected exit 0, got $rc ($err) for [$1]"
  [ -z "$err" ] || fail "expected empty stderr, got [$err] for [$1]"
  printf '%s' "$out" | jq -e '.hookSpecificOutput == null' >/dev/null ||
    fail "expected no hook decision, got [$out] for [$1]"
}

expect_ask() {
  run "$1"
  [ "$rc" -eq 0 ] || fail "expected exit 0, got $rc ($err) for [$1]"
  got=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // "none"')
  [ "$got" = ask ] || fail "expected ask, got [$got] for [$1]"
}

finish() {
  [ "$failures" -eq 0 ] || exit 1
  echo PASS
}
