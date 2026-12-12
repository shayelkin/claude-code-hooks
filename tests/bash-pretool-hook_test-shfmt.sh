#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_parse='could not parse the command'
msg_missing=' is required by this hook but is not installed.'

expect_block "$msg_parse" 'echo "unterminated'
expect_block "$msg_parse" 'if true; then'
expect_block "$msg_parse" 'echo )'
expect_block "$msg_parse" 'echo $('

expect_pass "echo 'hello world'"
expect_pass "cat <<EOF${nl}python x${nl}EOF"

bindir=$(mktemp -d)
trap 'rm -rf "$bindir"; rm -f "$errf"' EXIT
for missing in jq shfmt; do
  rm -f "${bindir:?}"/*
  for tool in jq shfmt cat dirname; do
    [ "$tool" = "$missing" ] || ln -s "$(command -v "$tool")" "$bindir/$tool"
  done
  rc=0
  out=$(printf '{"tool_input":{"command":"echo hi"}}' | PATH="$bindir" "$hook" 2>"$errf") || rc=$?
  err=$(cat "$errf")
  check_block "$missing$msg_missing" "$missing missing from PATH"
done

finish
