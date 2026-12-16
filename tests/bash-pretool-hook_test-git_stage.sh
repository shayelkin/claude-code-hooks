#!/bin/sh
set -eu

. "$(dirname "$0")/bash-pretool-hook_lib.sh"

msg_add='name each path explicitly'

for cmd in \
  'git commit -a' 'git commit -am x' 'git commit --all -m x' 'git commit --al -m x' \
  'git commit -p' 'git commit --patch' 'git commit --interactive' 'git commit -m x .' \
  'git commit -m x "*.py"' 'git commit -m x src/?' 'git commit -m x -- .' 'git commit -m x :/' \
  'git commit --pathspec-from-file=x' 'git commit --amend -a' 'git commit -m x $(ls)' \
  'git add -i' 'git add --interactive' 'git add -e' 'git add --edit' 'git add --renormalize' \
  'git add --pathspec-from-file=x' 'git add --pathspec-from-file x' 'git add --upd' 'git add --al' \
  'git add ./' 'git add ..' 'git add :/' 'git add ":(exclude)a"' 'git add src/?' 'git add -- :/' \
  'git stage .' 'git stage -A' 'git stage "*"' \
  'git rm -r .' 'git rm -r src' 'git rm -rf src' 'git rm --cached -r a' 'git rm "*.py"' 'git rm .' \
  'git rm --pathspec-from-file=x' 'git rm $(ls)' \
  'git mv "*.py" d/' 'git mv $(ls) d/' \
  'git reset' 'git reset -q' 'git reset HEAD' 'git reset --mixed' 'git reset --hard' 'git reset --hard HEAD' \
  'git reset --hard origin/main' 'git reset --keep HEAD~1' 'git reset --merge' 'git reset HEAD~1' 'git reset a' \
  'git reset --' 'git reset -- .' 'git reset HEAD .' 'git reset HEAD -- .' 'git reset HEAD "*.c"' 'git reset HEAD ./' \
  'git reset -p' 'git reset --patch HEAD' 'git reset --pathspec-from-file=x' 'git reset HEAD $(ls)' \
  'git restore --staged .' 'git restore -S .' 'git restore --staged "*.c"' 'git restore --staged :/' \
  'git restore --staged --worktree .' 'git restore -SW .' 'git restore -s HEAD --staged .' \
  'git restore --source=HEAD~1 -S .' 'git restore --stag .' 'git restore -p --staged a' \
  'git restore --staged --pathspec-from-file=x' 'git restore --staged' 'git restore --staged $(ls)' \
  'git checkout HEAD -- .' 'git checkout HEAD .' 'git checkout HEAD~1 -- "*.c"' 'git checkout main -- :/' \
  'git checkout -p HEAD' 'git checkout -p HEAD -- a' 'git checkout HEAD --pathspec-from-file=x' \
  'git stash' 'git stash -u' 'git stash -a' 'git stash -S' 'git stash -k' 'git stash push' 'git stash push -m x' \
  'git stash save' 'git stash save msg' 'git stash push -- .' 'git stash push "*.c"' 'git stash push -p' \
  'git stash push --pathspec-from-file=x' 'git stash pop --index' 'git stash apply --index' \
  'git apply --index x.patch' 'git apply --cached x.patch' 'git apply --3way x.patch' 'git apply -3 x.patch' \
  'git apply --intent-to-add x.patch' \
  'git update-index --stdin' 'git update-index --index-info' 'git update-index --again' 'git update-index -g' \
  'git update-index --add "*.c"' \
  'git read-tree HEAD' 'git read-tree -m HEAD' \
  'git cherry-pick -n abc' 'git cherry-pick --no-commit abc' 'git cherry-pick -xn abc' 'git revert -n abc' \
  'git revert --no-commit abc' 'git merge --squash x' 'git merge --no-commit x' 'git pull --squash' 'git pull --no-commit'; do
  expect_block "$msg_add" "$cmd"
  expect_block "$msg_add" "git -C /x ${cmd#git }"
  expect_block "$msg_add" "git --no-pager -c a=b ${cmd#git }"
  expect_block "$msg_add" "bash -c '$cmd'"
done

for cmd in \
  'git commit -m x' 'git commit -m "fix *"' 'git commit -m .' 'git commit -m -a' 'git commit -m "-a"' 'git commit -F msg' \
  'git commit -F -a' 'git commit --amend' 'git commit --amend --no-edit' 'git commit --author "a b"' 'git commit -s -v' \
  'git commit -u' 'git commit -uno' 'git commit --allow-empty -m x' 'git commit --amend -m x' 'git commit -m x a b' \
  'git commit -m x -- a b' 'git commit -o -m x a' 'git commit -i -m x a' 'git commit --fixup abc' 'git commit -m x a.py' \
  'git add a b' 'git add -f a' 'git add -N a' 'git add --intent-to-add a' 'git add -n a' 'git add -v a' \
  'git rm a' 'git rm a b' 'git rm --cached a' 'git rm -f a' 'git rm -n a' 'git rm a/b.py' \
  'git mv a b' 'git mv a b d/' 'git mv -k a b' 'git mv a .' \
  'git reset --soft HEAD~1' 'git reset --soft' 'git reset -q --soft HEAD' 'git reset HEAD a' 'git reset HEAD a b' 'git reset -- a' \
  'git reset HEAD -- a b' 'git reset abc123 -- a' 'git reset -q HEAD a' 'git reset --mixed HEAD a' \
  'git restore a' 'git restore a b' 'git restore .' 'git restore "*.c"' 'git restore :/' 'git restore --worktree .' \
  'git restore -W .' 'git restore --source=HEAD~1 .' 'git restore -s HEAD .' 'git restore -p a' 'git restore --staged a' \
  'git restore --staged a b' 'git restore -S a' 'git restore -S -s HEAD~1 a' 'git restore -s HEAD -S a' \
  'git restore --staged --worktree a' 'git restore -SW a b' 'git restore --staged -- a' \
  'git checkout main' 'git checkout -b x' 'git checkout -B x main' 'git checkout --detach main' 'git checkout -' \
  'git checkout -- .' 'git checkout .' 'git checkout -- a' 'git checkout a' 'git checkout -p' 'git checkout -- "*.c"' \
  'git checkout main -- a' 'git checkout main -- a b' 'git checkout HEAD a' 'git checkout --orphan x' 'git checkout -b x .' \
  'git stash pop' 'git stash apply' 'git stash list' 'git stash show' 'git stash drop' 'git stash clear' 'git stash branch x' \
  'git stash create' 'git stash push -- a' 'git stash push a b' 'git stash push -m x a' 'git stash push -m x -- a b' \
  'git stash -m x -- a' 'git stash -p -- a' 'git stash pop --quiet' 'git stash apply stash@{1}' 'git stash show -p' \
  'git apply x.patch' 'git apply --check x.patch' 'git apply --stat x.patch' 'git apply -R x.patch' 'git apply --reject x.patch' \
  'git update-index --assume-unchanged a' 'git update-index --refresh' 'git update-index --add a' 'git update-index --chmod=+x a' \
  'git cherry-pick abc' 'git cherry-pick -x abc' 'git cherry-pick -m 1 abc' 'git cherry-pick --continue' 'git cherry-pick --abort' \
  'git cherry-pick -m n abc' 'git revert abc' 'git revert --no-edit abc' 'git revert -m 1 abc' \
  'git merge x' 'git merge --no-ff x' 'git merge --abort' 'git merge -m "squash" x' 'git pull' 'git pull --rebase' \
  'git status' 'git status -s' 'git diff' 'git diff --cached' 'git diff --staged a' 'git log' 'git log --stat -- a' 'git show HEAD' \
  'git rev-parse HEAD' 'git ls-files' 'git ls-files -m' 'git branch -a' 'git fetch' 'git push' 'git config user.name' 'git remote -v' \
  'git tag' 'git blame a' 'git grep add' 'git clean -n' 'git reflog' 'git add' 'git commit' 'git reset-' 'git stage' 'git restore' 'git rm' \
  'git switch main' 'git switch -c x' 'git rebase main' 'git rebase --abort'; do
  expect_pass "$cmd"
  expect_pass "git -C /x ${cmd#git }"
  expect_pass "git --no-pager ${cmd#git }"
done

msg_loop='git staging/unstaging file list must not come from xargs/loops'

for cmd in \
  'git add $f' 'git rm $f' 'git mv $f d/' 'git reset HEAD $f' 'git reset -- $f' 'git restore --staged $f' 'git restore -S $f' \
  'git checkout HEAD -- $f' 'git commit -m x $f' 'git commit -am x' 'git update-index --add $f' 'git stash push -- $f' \
  'git reset --hard' 'git restore --staged .'; do
  expect_block "$msg_loop" "for f in a b; do $cmd; done"
  expect_block "$msg_loop" "while read f; do $cmd; done"
  expect_block "$msg_loop" "ls | xargs $cmd"
  expect_block "$msg_loop" "find . -name '*.c' -exec $cmd \\;"
done

for cmd in \
  'git rev-parse $f' 'git log $f' 'git status $f' 'git diff $f' 'git show $f' 'git ls-files $f' 'git blame $f' 'git grep $f' \
  'git restore $f' 'git restore -W $f' 'git checkout $f' 'git checkout -- $f' 'git checkout -b $f' 'git commit -m x' \
  'git commit -m $f' 'git reset --soft $f' 'git stash pop' 'git stash list' 'git apply $f' 'git cherry-pick $f' 'git fetch $f' \
  'git config user.name $f' 'git branch -d $f' 'git tag $f' 'git push origin $f'; do
  expect_pass "for f in a b; do $cmd; done"
  expect_pass "while read f; do $cmd; done"
  expect_pass "ls | xargs $cmd"
  expect_pass "find . -name '*.c' -exec $cmd \\;"
done

expect_pass "git commit -ma"
expect_block "$msg_loop" "fd -e c -x git add {}"
expect_block "$msg_loop" "ls | parallel git add {}"
expect_block "$msg_loop" "xargs -n1 git reset HEAD"
expect_block "$msg_add" "sudo git reset"
expect_block "$msg_add" "if true; then git stash; fi"
expect_block "$msg_add" "ls; git commit -a"
expect_block "$msg_add" "git restore --staged . | cat"
expect_block "$msg_add" "git rm a | cat"
expect_pass "git stash list | cat"

finish
