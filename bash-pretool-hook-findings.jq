# Prints (raw, unique) which rules the command trips: python, loop, add, gh.
include "bash-pretool-hook-lib";

def is_py: . != null and (base | test("^(python[23]?(\\.[0-9]+)*|pip[23]?(\\.[0-9]+)*)$"));
def is_uv: . != null and base == "uv";
def is_gh: . != null and ((base | ascii_downcase | ltrimstr("=")) == "gh");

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
  cmds($pipe_ops)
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

[findings] | unique | .[]
