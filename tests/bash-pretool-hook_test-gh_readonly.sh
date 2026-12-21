#!/bin/sh
set -eu

hook="$(cd "$(dirname "$0")" && pwd)/../bash-pretool-hook.sh"
failures=0

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  failures=$((failures + 1))
}

decision() {
  jq -cn --arg c "$1" '{tool_input: {command: $c}}' | "$hook" 2>/dev/null |
    jq -r '.hookSpecificOutput.permissionDecision // "none"'
}

expect() {
  got=$(decision "$2")
  [ "$got" = "$1" ] || fail "expected [$1] got [$got] for [$2]"
}

while IFS= read -r cmd; do
  expect allow "gh $cmd"
  expect allow "gh $cmd --json x"
  expect allow "gh -R owner/repo $cmd"
  expect none "gh $cmd; rm x"
  expect none "gh $cmd 2>&1 | tail -60"
  expect none "gh $cmd > out"
  expect ask "gh $cmd \$(rm x)"
  expect ask "FOO=1 gh $cmd"
done <<'LIST'
agent-task list
agent-task view
agents list
alias list
alias ls
attestation verify file
cache list
cache ls
codespace list
codespace ls
cs ls
codespace logs
codespace ports
codespace view
config get editor
config list
config ls
discussion list
discussion ls
discussion view 1
event subscription list
event subscription ls
event subscription view 1
extension list
ext ls
extension search foo
gist list
gist ls
gist view 1
gpg-key list
gpg-key ls
issue artifact list 1
issue artifact ls 1
issue artifact view 1 2
issue list
issue ls
issue status
issue view 1
label list
label ls
org list
org ls
pr checks
pr diff
pr list
pr ls
pr status
pr view
project field-list 1
project item-list 1
project list
project ls
project view 1
release list
release ls
release verify v1
release verify-asset v1 f
release view
repo autolink list
repo autolink ls
repo autolink view 1
repo deploy-key list
repo deploy-key ls
repo gitignore list
repo gitignore ls
repo gitignore view Go
repo license list
repo license ls
repo license view mit
repo list
repo ls
repo read-dir
repo read-file README.md
repo read-file README.md -o out
repo read-file README.md --output out
repo read-file README.md --output=out
repo view
ruleset check
ruleset list
rs ls
ruleset view 1
run list
run ls
run view 1
run watch 1
search code foo
search commits foo
search issues foo
search prs foo
search repos foo
secret list
secret ls
skill list
skills ls
skill preview o/r
skill show o/r
skill search foo
ssh-key list
ssh-key ls
status
variable get X
variable list
variable ls
workflow list
workflow ls
workflow view ci.yml
LIST

while IFS= read -r cmd; do
  expect ask "gh $cmd"
  expect ask "gh -R owner/repo $cmd"
done <<'LIST'
agent-task create
alias set a b
alias delete a
alias import f
api repos/o/r
attestation download f
attestation trusted-root
auth login
auth logout
auth refresh
auth setup-git
auth status
auth switch
auth token
browse
cache delete 1
codespace code
codespace cp a b
codespace create
codespace delete
codespace edit
codespace jupyter
codespace ports forward 80:80
codespace ports visibility 80:public
codespace ports -c x forward 80:80
codespace ports --json x visibility 80:public
codespace rebuild
codespace ssh
codespace stop
config clear-cache
config set editor vim
discussion comment 1
discussion create
discussion edit 1
event listen
event subscription create
event subscription delete 1
extension browse
extension create
extension exec foo
extension install o/r
extension remove foo
extension upgrade --all
gist clone 1
gist create f
gist delete 1
gist edit 1
gist rename 1 a b
gpg-key add
gpg-key delete 1
issue artifact create 1
issue artifact delete 1 2
issue artifact download 1
issue artifact edit 1 2
issue close 1
issue comment 1
issue create
issue delete 1
issue develop 1
issue edit 1
issue lock 1
issue pin 1
issue reopen 1
issue transfer 1 o/r
issue unlock 1
issue unpin 1
label clone o/r
label create x
label delete x
label edit x
pr checkout 1
pr co 1
pr create
pr merge 1
pr new
project close 1
project copy 1
project create
project delete 1
project edit 1
project field-create 1
project field-delete
project item-add 1
project item-archive 1
project item-create 1
project item-delete 1
project item-edit 1
project link 1
project mark-template 1
project unlink 1
release create v1
release delete v1
release delete-asset v1 a
release download v1
release edit v1
release upload v1 f
repo archive
repo autolink create a b
repo autolink delete 1
repo clone o/r
repo create x
repo delete
repo deploy-key add f
repo deploy-key delete 1
repo edit
repo fork
repo rename x
repo set-default
repo sync
repo unarchive
run cancel 1
run delete 1
run download 1
run rerun 1
secret delete X
secret set X
skill install o/r
skill add o/r
skill publish
skill update
ssh-key add
ssh-key delete 1
variable delete X
variable set X 1
workflow disable x
workflow enable x
workflow run x
LIST

[ "$failures" -eq 0 ] || exit 1
echo PASS
