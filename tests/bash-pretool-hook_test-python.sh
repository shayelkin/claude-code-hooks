#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_python='Blocked: use uv run/uv pip, not python/pip/.venv directly.'

for tool in python python2 python3 python3.12 python3.12.1 pip pip3 pip3.11; do
  expect_block "$msg_python" "$tool"
  expect_block "$msg_python" "$tool x"
  expect_block "$msg_python" "$tool  x"
  expect_block "$msg_python" "/usr/bin/$tool x"
  expect_block "$msg_python" "($tool x)"
  expect_block "$msg_python" "FOO=1 $tool x"
  expect_block "$msg_python" "sudo $tool x"
  expect_block "$msg_python" "env $tool x"
  expect_block "$msg_python" "xargs $tool"
  expect_block "$msg_python" "uv run --with a $tool x"
  expect_block "$msg_python" "uv  run $tool x"
  expect_block "$msg_python" "uv run   $tool x"
  expect_block "$msg_python" "uv run ruff; $tool x"
  expect_block "$msg_python" "uv pip install x; $tool x"
  expect_block "$msg_python" "ls${nl}$tool x"
  for sep in ';' '&&' '||' '|' '&' ' ;' '; '; do
    expect_block "$msg_python" "ls$sep$tool x"
    expect_block "$msg_python" "ls $sep $tool x"
  done
done

expect_block "$msg_python" "./.venv/bin/python x"
expect_block "$msg_python" ".venv/bin/pytest"
expect_block "$msg_python" "ls .venv/bin/ruff"
expect_block "$msg_python" "source .venv/bin/activate"

for tool in python python3 pip pip3; do
  expect_pass "uv run $tool x"
  expect_pass "echo hi; uv run $tool x"
done
expect_pass "uv pip install x"
expect_pass "uv run pytest"
expect_pass "uv run ruff check ."
expect_pass "ls .venv/lib"
expect_pass "pythonista x"
expect_pass "mypython x"
expect_pass "python-foo x"
expect_pass "pipx run x"
expect_pass "pip-compile"
expect_pass "cat python.txt"
expect_pass "cat docs/python.txt"

finish
