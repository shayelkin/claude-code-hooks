#!/bin/sh --
# \
exec jq -Mf --raw-output "$0" "$@"
# jq code follows:
# Input: `shfmt -ln bash --to-json` AST. Run with `--arg mode findings|nested|gh_allow`.
#   findings: prints which rules the command trips: python, loop, add, gh.
#   nested:   prints, one JSON string per line, scripts passed to `sh -c`/`eval`.
#   gh_allow: prints true if the whole command is one plain read-only `gh pr` call.

def unescape: gsub("\\\\(?<c>.)"; .c);
def join_parts: if any(. == null) then null else add // "" end;
def part:
  if .Type == "Lit" then .Value | unescape
  elif .Type == "SglQuoted" then .Value
  elif .Type == "DblQuoted" then [.Parts[]? | part] | join_parts
  else null end;
def word: [.Parts[]? | part] | join_parts;
def has_subst: [.. | objects | select(.Type == "CmdSubst" or .Type == "ProcSubst")] | length > 0;

def base: (split("/") | last) // "";
def is_py: . != null and (base | test("^(python[23]?(\\.[0-9]+)*|pip[23]?(\\.[0-9]+)*)$"));
def is_uv: . != null and base == "uv";
def is_gh: . != null and ((base | ascii_downcase | ltrimstr("=")) == "gh");
def wrappers: ["sudo", "doas", "env", "xargs", "command", "exec", "nohup", "time", "nice", "ionice", "timeout", "stdbuf", "setsid", "builtin"];
def shells: ["sh", "bash", "zsh", "dash", "ksh"];
def is_in(list): . != null and (base | IN(list[]));

# Every simple command: {words, raw, loop, pipe}. `loop`: inside a for/while/until.
# `pipe`: direct operand of a pipeline.
def calls($loop; $pipe):
  if type == "array" then .[] | calls($loop; false)
  elif type != "object" then empty
  else
    (if .Type == "ForClause" or .Type == "WhileClause" then true else $loop end) as $l
    | if .Type == "CallExpr" then
        {words: [.Args[]? | word], raw: (.Args // []), loop: $l, pipe: $pipe},
        (.[]? | calls($l; false))
      elif .Type == "BinaryCmd" then
        (.Op | IN("|", "|&")) as $p | (.X, .Y) | calls($l; $p)
      elif has("Cmd") then
        (.Cmd | calls($l; $pipe)), (del(.Cmd) | .[]? | calls($l; false))
      else .[]? | calls($l; false) end
  end;
def cmds: calls(false; false);

# Index in the words of the first `git` that this command runs, or null.
def git_at:
  if .[0] | is_in(["git"]) then 0
  elif .[0] | is_in(wrappers) then map(is_in(["git"])) | index(true)
  else null end;

# Index of the first argument after `git [-C dir] [-c kv] add`, or null.
def add_start($i):
  . as $w
  | ($i + 1 | until($w[.] != "-C" and $w[.] != "-c"; . + 2)) as $k
  | if $w[$k] == "add" then $k + 1 else null end;

def add_bad($res; $raw):
  ($raw | any(has_subst))
  or ($res | any(. != null and (contains("*") or . == "." or test("^--(all|update|patch)$") or test("^-[a-zA-Z]*[Aup][a-zA-Z]*$"))));

def py_violation:
  .[0] as $cmd
  | if $cmd == null then false
    elif ($cmd | is_py) then true
    elif ($cmd | is_uv) then false
    elif ($cmd | is_in(wrappers)) then
      .[1:] as $rest
      | ($rest | map(is_uv) | index(true)) as $uv
      | $rest[:$uv] | any(is_py)
    else false end;

def venv_word:
  [.. | objects | select(.Type == "Lit" or .Type == "SglQuoted") | .Value // ""] | any(contains(".venv/bin/"));

def gh_call:
  if .[0] == null then true
  elif (.[0] | is_gh) then true
  elif (.[0] | is_in(wrappers)) then any(is_gh)
  else false end;

def findings:
  cmds
  | . as $c
  | .words as $w
  | select(($w | length) > 0)
  | (if ($w | py_violation) or ($c.raw | any(venv_word)) then "python" else empty end),
    (($w | git_at) as $i
     | select($i != null)
     | (if $c.loop or ($w[:$i] | any(is_in(["xargs"]))) then "loop" else empty end),
       (($w | add_start($i)) as $k
        | select($k != null)
        | if $c.pipe or add_bad($w[$k:]; $c.raw[$k:]) then "add" else empty end)),
    (if ($w | gh_call) then "gh" else empty end);

def plain_repo:
  (.Parts | length) == 1 and .Parts[0].Type == "Lit"
  and (.Parts[0].Value | test("^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+){1,2}$"));

def gh_allow:
  .Stmts as $s
  | ($s | length) == 1
    and ($s[0] | ((.Redirs // []) | length) == 0
                 and ((.Background // false) | not)
                 and ((.Negated // false) | not)
                 and .Cmd.Type == "CallExpr"
                 and ((.Cmd.Assigns // []) | length) == 0)
    and ($s[0].Cmd.Args as $raw
         | [$raw[] | word] as $w
         | ($w | all(. != null)) and $w[0] == "gh"
           and ((if $w[1] == "-R" or $w[1] == "--repo"
                 then (if ($raw[2] | plain_repo) then $w[3:] else [] end)
                 else $w[1:] end) as $rest
                | $rest[0] == "pr" and ($rest[1] | IN("checks", "diff", "view"))));

def nested:
  cmds
  | .words as $words
  | select($words[0] != null)
  | if ($words[0] | base) == "eval" then
      ($words[1:] | if any(. == null) then empty else join(" ") end)
    elif ($words[0] | is_in(shells + wrappers)) then
      range(0; $words | length) as $i
      | select($words[$i] | is_in(shells))
      | $words[$i + 1:] as $rest
      | ($rest | map(. != null and test("^-[a-zA-Z]*c[a-zA-Z]*$")) | index(true)) as $flag
      | select($flag != null)
      | $rest[$flag + 1] // empty
    else empty end;

if $mode == "findings" then [findings] | unique | .[]
elif $mode == "nested" then nested
else gh_allow end
