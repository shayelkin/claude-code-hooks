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
def wrappers: ["sudo", "doas", "env", "xargs", "command", "exec", "nohup", "time", "nice", "ionice", "timeout", "stdbuf", "setsid", "builtin", "find", "fd", "parallel"];
def shells: ["sh", "bash", "zsh", "dash", "ksh"];
def is_in(list): . != null and (base | IN(list[]));

# Every simple command: {words, raw, assigns, loop, pipe}. `loop`: inside a for/while/until.
# `pipe`: direct operand of a pipeline.
def calls($loop; $pipe):
  if type == "array" then .[] | calls($loop; false)
  elif type != "object" then empty
  else
    (if .Type == "ForClause" or .Type == "WhileClause" then true else $loop end) as $l
    | if .Type == "CallExpr" then
        {words: [.Args[]? | word], raw: (.Args // []), assigns: ((.Assigns // []) | length), loop: $l, pipe: $pipe},
        (.[]? | calls($l; false))
      elif .Type == "BinaryCmd" then
        (.Op | IN("|", "|&")) as $p | (.X, .Y) | calls($l; $p)
      elif has("Cmd") then
        (.Cmd | calls($l; $pipe)), (del(.Cmd) | .[]? | calls($l; false))
      else .[]? | calls($l; false) end
  end;
def cmds: calls(false; false);

def is_gh: . != null and ((base | ascii_downcase | ltrimstr("=")) == "gh");
def gh_call:
  if .[0] == null then true
  elif (.[0] | is_gh) then true
  elif (.[0] | is_in(wrappers)) then any(is_gh)
  else false end;
