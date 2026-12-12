# Shared helpers for the bash-pretool-hook-*.jq programs. Their input is the
# AST printed by `shfmt -ln bash --to-json`.

def unescape: gsub("\\\\(?<c>.)"; .c);
def join_parts: if any(. == null) then null else add // "" end;
def part:
  if .Type == "Lit" then .Value | unescape
  elif .Type == "SglQuoted" then .Value
  elif .Type == "DblQuoted" then [.Parts[]? | part] | join_parts
  else null end;
# Literal string value of a word, or null if it contains any expansion.
def word: [.Parts[]? | part] | join_parts;
def has_subst: [.. | objects | select(.Type == "CmdSubst" or .Type == "ProcSubst")] | length > 0;

def base: (split("/") | last) // "";
def wrappers: ["sudo", "doas", "env", "xargs", "command", "exec", "nohup", "time", "nice", "ionice", "timeout", "stdbuf", "setsid", "builtin"];
def shells: ["sh", "bash", "zsh", "dash", "ksh"];
def is_in(list): . != null and (base | IN(list[]));

# Every simple command: {words, raw, loop, pipe}. `loop`: inside a for/while/until.
# `pipe`: direct operand of a pipeline.
def calls($loop; $pipe; $ops):
  if type == "array" then .[] | calls($loop; false; $ops)
  elif type != "object" then empty
  else
    (if .Type == "ForClause" or .Type == "WhileClause" then true else $loop end) as $l
    | if .Type == "CallExpr" then
        {words: [.Args[]? | word], raw: (.Args // []), loop: $l, pipe: $pipe},
        (.[]? | calls($l; false; $ops))
      elif .Type == "BinaryCmd" then
        (.Op | IN($ops[])) as $p | (.X, .Y) | calls($l; $p; $ops)
      elif has("Cmd") then
        (.Cmd | calls($l; $pipe; $ops)), (del(.Cmd) | .[]? | calls($l; false; $ops))
      else .[]? | calls($l; false; $ops) end
  end;
def cmds($ops): calls(false; false; $ops);
