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

jq_dir=$(realpath "$(dirname "$0")")

# shfmt's JSON encodes operators as strings or numbers depending on its version;
# learn how `|` and `|&` look instead of hardcoding it.
pipe_ops=$(printf 'a | b\na |& b\n' | shfmt -ln bash --to-json | jq -c '[.Stmts[].Cmd.Op]')

msg_python='use uv run/uv pip, not python/pip/.venv directly.'
msg_loop='git add file list must not come from xargs/loops; name each path explicitly.'
msg_add='name each path explicitly (git add path/a path/b), only files you changed for this task. No command substitution, pipes, globs, -A/-u/-p, or bare dot.'

found=
top_ast=
scan() {
  local ast sub
  ast=$(printf '%s\n' "$1" | shfmt -ln bash --to-json 2>/dev/null) ||
    decide deny 'Blocked: could not parse the command; simplify it.'
  [ -n "$top_ast" ] || top_ast=$ast
  found+=$(jq -Mr --argjson pipe_ops "$pipe_ops" -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-findings.jq" <<<"$ast")$'\n'
  while IFS= read -r sub; do
    scan "$(jq -r . <<<"$sub")"
  done < <(jq -Mc --argjson pipe_ops "$pipe_ops" -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-nested.jq" <<<"$ast")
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
  allowed=$(jq -M -L "$jq_dir" -f "$jq_dir/bash-pretool-hook-gh_allow.jq" <<<"$top_ast")
  sandbox_off=$(jq -r '(.tool_input.dangerouslyDisableSandbox // false) != false' <<<"$input")
  if [ "$allowed" = true ] && [ "$sandbox_off" = false ] && [[ $command != *$'\n'* ]]; then
    decide allow 'Single read-only gh pr command.'
  fi
  decide ask 'gh command outside the read-only gh pr allowlist.'
fi

printf '%s\n' "$input"
