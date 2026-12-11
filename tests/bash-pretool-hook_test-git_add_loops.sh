#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_loop='git add file list must not come from xargs/loops; name each path explicitly.'

expect_block "$msg_loop" "xargs git add"
expect_block "$msg_loop" "xargs git add; echo"
expect_block "$msg_loop" "xargs git add|cat"
expect_block "$msg_loop" "xargs git add&&echo"
expect_block "$msg_loop" "xargs git add x; gh pr merge 1"
expect_block "$msg_loop" "xargs -n1 git add"
expect_block "$msg_loop" "ls | xargs git add"
expect_block "$msg_loop" "git ls-files | xargs git add"
expect_block "$msg_loop" "find . | xargs git -C x add"
expect_block "$msg_loop" "for f in a b; do git add \$f; done"
expect_block "$msg_loop" "for f in a; do git add \"\$f\"; done"
expect_block "$msg_loop" "while read f; do git add \$f; done"
expect_block "$msg_loop" "while true; do git add a; done"
expect_block "$msg_loop" "ls | while read f; do git add \$f; done"
expect_block "$msg_loop" "cd x; for f in a; do git -C y add \$f; done"
expect_block "$msg_loop" "ls${nl}for f in a; do git add \$f; done"
expect_block "$msg_loop" "for f in a; do git add \$f; done; git add ."

expect_block "$msg_loop" "sudo xargs git add"
expect_block "$msg_loop" "xargs -I{} git add {}"
expect_block "$msg_loop" "xargs git -c a=b add"
expect_block "$msg_loop" "until false; do git add a; done"
expect_block "$msg_loop" "for f in a; do sudo git add x; done"
expect_block "$msg_loop" "for f in a; do if true; then git add x; fi; done"
expect_block "$msg_loop" "bash -c 'for f in a; do git add \$f; done'"
expect_block "$msg_loop" "while read f; do echo \$(git add x); done"

expect_pass "git add a; for x in 1; do :; done"
expect_pass "for x in 1; do echo git add \$x; done"
expect_pass "git add a; xargs echo"
expect_pass "git add a; while true; do :; done"
expect_pass "echo for; git add a"
expect_pass "echo format; git add a"
expect_pass "echo while; git add a"
expect_pass "git add informal"
expect_pass "for x in 1; do echo \$x; done"
expect_pass "ls | xargs echo"

finish
