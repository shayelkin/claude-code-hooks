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

for old in 3.12.0 3.14.9 2.0.0; do
  rm -f "${bindir:?}"/*
  for tool in jq cat dirname sort head printf; do
    ln -s "$(command -v "$tool")" "$bindir/$tool"
  done
  printf '#!/bin/sh\necho %s\n' "$old" >"$bindir/shfmt"
  chmod +x "$bindir/shfmt"
  rc=0
  out=$(printf '{"tool_input":{"command":"echo hi"}}' | PATH="$bindir" "$hook" 2>"$errf") || rc=$?
  err=$(cat "$errf")
  check_block "shfmt 3.15.0 or newer is required by this hook (found $old)." "shfmt $old is too old"
done

finish
