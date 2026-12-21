#!/bin/bash
set -euo pipefail

input=$(cat)

decide() {
  local reason=${2//\\/\\\\}
  reason=${reason//\"/\\\"}
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"%s","permissionDecisionReason":"%s"}}\n' "$1" "$reason"
  exit 0
}

for req in jq shfmt; do
  command -v "$req" >/dev/null || decide deny "Blocked: $req is required by this hook but is not installed."
done

shfmt_min=3.15.0
shfmt_ver=$(shfmt --version)
[ "$(printf '%s\n%s\n' "$shfmt_min" "${shfmt_ver#v}" | sort -V | head -n1)" = "$shfmt_min" ] ||
  decide deny "Blocked: shfmt $shfmt_min or newer is required by this hook (found $shfmt_ver)."

jq_dir=$(realpath "$(dirname "$0")")

msg_python='use uv run/uv pip, not python/pip/.venv directly.'
msg_loop='git staging/unstaging file list must not come from xargs/loops; name each path explicitly.'
msg_add='name each path explicitly (git add path/a path/b, git restore --staged path/a), only files you changed for this task. No command substitution, pipes, globs, bare dot, -A/-u/-p/-a, whole-index reset/stash/checkout, or other bulk staging.'

found=
top_ast=
nested_gh=
scan() {
  local ast sub findings
  ast=$(printf '%s\n' "$1" | shfmt -ln bash --to-json 2>/dev/null) ||
    decide deny 'Blocked: could not parse the command; simplify it.'
  findings=$(jq -Mr -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-findings.jq" <<<"$ast")
  found+=$findings$'\n'
  if [ -z "$top_ast" ]; then
    top_ast=$ast
  elif grep -qx gh <<<"$findings"; then
    nested_gh=1
  fi
  while IFS= read -r sub; do
    scan "$(jq -r . <<<"$sub")"
  done < <(jq -Mc -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-nested.jq" <<<"$ast")
}

found_has() {
  grep -qx "$1" <<<"$found"
}

command=$(jq -r '.tool_input.command' <<<"$input")
scan "$command"

if found_has python; then decide deny "Blocked: $msg_python"; fi
if found_has loop; then decide deny "Blocked: $msg_loop"; fi
if found_has add; then decide deny "Blocked: $msg_add"; fi

if found_has gh; then
  verdict=$(jq -Mr -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-gh_allow.jq" <<<"$top_ast")
  sandbox_off=$(jq -r '(.tool_input.dangerouslyDisableSandbox // false) != false' <<<"$input")
  if [ -n "$nested_gh" ] || [ "$verdict" = other ] || [ "$sandbox_off" = true ]; then
    decide ask 'gh command outside the read-only gh allowlist.'
  fi
  if [ "$verdict" = plain ] && [[ $command != *$'\n'* ]]; then
    decide allow 'Single read-only gh command.'
  fi
fi

printf '%s\n' "$input"
