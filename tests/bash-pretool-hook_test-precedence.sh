#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_python='Blocked: use uv run/uv pip, not python/pip/.venv directly.'
msg_loop='Blocked: git add file list must not come from xargs/loops; name each path explicitly.'
msg_add='Blocked: name each path explicitly'

expect_block "$msg_python" "python x; gh pr view 1"
expect_block "$msg_python" "gh pr view 1; python x"
expect_block "$msg_python" "gh pr merge 1; python x"
expect_block "$msg_add" "git add .; gh pr merge 1"
expect_block "$msg_python" "xargs git add x && python x"
expect_block "$msg_python" "git add .; python x"
expect_block "$msg_loop" "xargs git add x; git add ."

expect_ask "git add a; gh pr merge 1"
expect_ask "uv run pytest; gh issue list"
expect_pass "uv run pytest; ls"

finish
