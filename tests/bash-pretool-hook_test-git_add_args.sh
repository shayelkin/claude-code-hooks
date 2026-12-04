#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_add='Blocked: name each path explicitly'

for args in \
  '.' '-A' '-u' '-p' '--all' '--update' '--patch' '*' '*.py' 'src/*' '"*.py"' \
  '-Av' '-vA' '-ap' '-pv' '-fu' '-- .' '-- -u' 'a -u' 'a .' '. a' 'a.py .' \
  '$(ls)' 'a $(ls)' '`ls`' 'a `ls`' 'a | b' 'a | tee'; do
  expect_block "$msg_add" "git add $args"
  expect_block "$msg_add" "git  add $args"
  expect_block "$msg_add" "git -C /x add $args"
  expect_block "$msg_add" "git -C x add $args"
  expect_block "$msg_add" "ls; git add $args"
  expect_block "$msg_add" "ls && git add $args"
  expect_block "$msg_add" "ls || git add $args"
  expect_block "$msg_add" "echo ok & git add $args"
  expect_block "$msg_add" "git add a; git add $args"
  expect_block "$msg_add" "git add a && git add $args"
  expect_block "$msg_add" "ls${nl}git add $args"
done

for args in \
  'a' 'a b' 'src/a.py src/b.py' './a' 'a/.' '.gitignore' '-f a' '-n a' \
  '--force a' '--dry-run a' '--intent-to-add a' '-N a' '"a b"' "'a b'" \
  'a >out' 'a 2>&1' 'a >&2' 'a || b' 'a b && git commit' 'a; git commit -m x' \
  'a && echo | cat'; do
  expect_pass "git add $args"
  expect_pass "git -C /x add $args"
  expect_pass "ls; git add $args"
done

expect_pass "git"
expect_pass "git add"
expect_pass "git add; git commit -u"
expect_pass "git add&&git commit -a"
expect_pass "git status"
expect_pass "git commit -a"
expect_pass "git commit -am x"
expect_pass "git addx ."
expect_pass "git diff ."
expect_pass "git restore ."
expect_pass "ls ."

finish
