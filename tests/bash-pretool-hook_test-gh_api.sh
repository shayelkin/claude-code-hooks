#!/bin/sh
set -eu
# Commands below are literal hook input, not to be expanded here.
# shellcheck disable=SC2016
. "$(dirname "$0")/bash-pretool-hook_lib.sh"

expect_allow() {
  run "$1"
  [ "$rc" -eq 0 ] || fail "expected exit 0, got $rc ($err) for [$1]"
  got=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // "none"')
  [ "$got" = allow ] || fail "expected allow, got [$got] for [$1]"
}

field='-f -F --raw-field --field'

for flag in '-X ' '-X' '-X=' '-iX' '--method ' '--method='; do
  for m in GET HEAD get head; do
    expect_allow "gh api ${flag}$m repos/o/r"
    expect_allow "gh api repos/o/r ${flag}$m"
    for f in $field; do
      expect_allow "gh api ${flag}$m search/issues $f q=x"
    done
  done
  for m in POST PATCH PUT DELETE post delete OPTIONS '$M' '"$M"' '""'; do
    expect_ask "gh api ${flag}$m repos/o/r"
    expect_ask "gh api repos/o/r ${flag}$m"
  done
  expect_ask "gh api -X GET ${flag}DELETE repos/o/r"
done

for f in $field; do
  expect_ask "gh api repos/o/r $f a=b"
  expect_ask "gh api repos/o/r $f=a=b"
done
for f in -fa=b -Fa=b -ifa=b; do
  expect_ask "gh api repos/o/r $f"
done

while IFS= read -r args; do
  expect_allow "gh api $args"
  expect_pass "gh api $args | head"
done <<'LIST'
repos/o/r
/repos/o/r/pulls
repos/{owner}/{repo}/releases
'repos/o/r/issues?state=open&per_page=100'
user --jq .login
user -q .login
user --jq='.[] | .id'
user -t '{{.login}}'
user -i
user --include --paginate --slurp --silent --verbose
user --paginate=true
user --cache 1h
user -p corsair
user -H 'Accept: application/vnd.github+json'
user --header='X-GitHub-Api-Version: 2022-11-28'
graphql -f query='{ viewer { login } }'
graphql -f query='query($o: String!) { user(login: $o) { id } }' -F o='{owner}'
graphql --raw-field=query='query { viewer { login } }' -f operationName=x
graphql -X POST -f query='{ viewer { login } }'
graphql --paginate -f query="query(\$endCursor: String) { viewer { id } }"
LIST

while IFS= read -r args; do
  expect_ask "gh api $args"
done <<'LIST'

repos/o/r extra
repos/o/r --input body.json
repos/o/r -X GET --input body.json
repos/o/r --input=-
repos/o/r -X
repos/o/r --unknown
repos/o/r -z
repos/o/r -
repos/o/r -- -XDELETE
repos/o/r --hostname example.com
repos/o/r --allow-escape-sequences
repos/o/r --paginate=maybe
https://example.com/x
http://example.com/x
repos/o/r -H 'X-HTTP-Method-Override: DELETE'
repos/o/r --header='Authorization: token x'
search/code -X GET -F q=@secret
search/code -X GET --field=q=@secret
search/code -X GET -Fq=@-
search/code -X GET -F "q=\@secret"
repos/o/r $EXTRA
repos/o/r $(echo -XDELETE)
repos/o/r {-XDELETE,-i}
repos/o/r {-XDELETE,'-i'}
repos/o/r -{X,i}DELETE
repos/o/r *
repos/o/r -?DELETE
repos/o/r [-]XDELETE
repos/o/r $'-XDELETE'
/graphql -f query='{ viewer { login } }'
graphql -f query='mutation { x }'
graphql -f query=' MUTATION { x }'
graphql -f query='query a { x } mutation b { y }' -f operationName=b
graphql -f query='{ x }' -f query='mutation { y }'
graphql -fquery='mutation{x}'
graphql -f query=$'\x6dutation { x }'
graphql -F query=@q.graphql
graphql -F query='{ x }'
graphql --input body.json
graphql -X DELETE
graphql -f query="$Q"
LIST

expect_ask "gh api repos/o/r -X \\${nl}DELETE"
expect_ask "gh api graphql -f query=\"muta\\${nl}tion { x }\""
expect_ask "gh api search/code -X GET -F \"q=\\${nl}@secret\""
expect_ask "gh api user; gh api -X DELETE repos/o/r"
expect_ask "FOO=1 gh api user"
expect_ask "sh -c 'gh api user'"
expect_ask "gh -R o/r api user"
expect_pass "gh api graphql -f query='{${nl}  viewer { login }${nl}}'"

finish
