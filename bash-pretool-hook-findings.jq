# Prints (raw, unique) which rules the command trips: python, loop, add, gh.
# `add` covers every git command that stages or unstages files in bulk.
include "bash-pretool-hook-lib";

def is_py: . != null and (base | test("^(python[23]?(\\.[0-9]+)*|pip[23]?(\\.[0-9]+)*)$"));
def is_uv: . != null and base == "uv";
def is_gh: . != null and ((base | ascii_downcase | ltrimstr("=")) == "gh");

# Index in the words of the first `git` that this command runs, or null.
def git_at:
  if .[0] | is_in(["git"]) then 0
  elif .[0] | is_in(wrappers) then map(is_in(["git"])) | index(true)
  else null end;

def git_value_opts: ["-C", "-c", "--git-dir", "--work-tree", "--namespace", "--super-prefix", "--config-env", "--attr-source"];

# Index of the subcommand after git's global options.
def sub_at($i):
  . as $w
  | ($i + 1
     | until($w[.] == null or ($w[.] | startswith("-") | not);
             if $w[.] | IN(git_value_opts[]) then . + 2 else . + 1 end));

# Pairs each word with its raw AST node.
def zip_args($w; $r): [range(0; $w | length) as $i | select($w[$i] | IN(";", "+") | not) | {w: $w[$i], r: $r[$i]}];

def path_glob: . != null and (contains("*") or contains("?"));
def path_all: . != null and test("^(\\.|\\./|(\\.\\./?)+|:.*)$");
def pathbad: any((.r | has_subst) or (.w | path_glob or path_all));

# True if this `--long[=value]` word is an abbreviation (or all) of one of $fulls.
def long_is($fulls):
  . != null and startswith("--")
  and (split("=")[0] | . as $f | ($f | length) > 2 and ($fulls | any(startswith($f))));

def add_bad($items):
  ($items | any(.r | has_subst))
  or ($items | map(.w) | any(
      . != null
      and (path_glob or path_all
           or long_is(["--all", "--update", "--patch", "--interactive", "--edit", "--renormalize", "--pathspec-from-file"])
           or test("^-[a-zA-Z]*[Aupie][a-zA-Z]*$"))));

# Splits option words ($items: {w, r} pairs) into flags (short ones as single
# letters, long ones without `=value`), positionals and words after `--`.
# $lv: long options taking a value; $sv: short options taking a value;
# $av: short options whose value must be attached.
def parse($lv; $sv; $av):
  reduce .[] as $x ({flags: [], pos: [], rest: [], dd: false, skip: false};
    ($x.w) as $a
    | if .dd then .rest += [$x]
      elif .skip then .skip = false
      elif $a == "--" then .dd = true
      elif $a == null then .pos += [$x]
      elif ($a | startswith("--")) then
        .flags += [$a | split("=")[0]]
        | if ($a | contains("=") | not) and ($a | IN($lv[])) then .skip = true else . end
      elif ($a | length) > 1 and ($a | startswith("-")) then
        ($a[1:] | split("")) as $cs
        | ($cs | map(IN($sv[]) or IN($av[])) | index(true)) as $t
        | if $t == null then .flags += $cs
          else .flags += $cs[:$t + 1]
            | if ($cs[$t] | IN($sv[])) and $t == ($cs | length) - 1 then .skip = true else . end
          end
      else .pos += [$x] end);

def opt($s; $l):
  .flags | any(. as $f | $f == $s or ($f | startswith("--") and ($f | length) > 2 and ($l | startswith($f))));
def paths: .pos + .rest;

def commit_kind($items):
  ($items | parse(["--message", "--file", "--reuse-message", "--reedit-message", "--template", "--author", "--date", "--cleanup", "--fixup", "--squash", "--trailer"]; ["m", "F", "C", "c", "t"]; ["u", "S"])) as $p
  | if ($p | opt("a"; "--all") or opt("p"; "--patch") or opt(""; "--interactive") or opt(""; "--pathspec-from-file")) or ($p | paths | pathbad) then "bad"
    elif ($p | paths | length) > 0 then "stage"
    else "none" end;

def reset_kind($items):
  ($items | parse(["--pathspec-from-file"]; []; [])) as $p
  | if $p | opt(""; "--soft") then "none"
    elif $p | opt("p"; "--patch") or opt(""; "--pathspec-from-file") then "bad"
    elif $p.dd then (if ($p.rest | length) == 0 or ($p.rest | pathbad) then "bad" else "stage" end)
    elif ($p.pos | length) >= 2 then (if $p.pos[1:] | pathbad then "bad" else "stage" end)
    else "bad" end;

def restore_kind($items):
  ($items | parse(["--source", "--pathspec-from-file", "--conflict"]; ["s"]; [])) as $p
  | if $p | opt("S"; "--staged") | not then "none"
    elif $p | opt("p"; "--patch") or opt(""; "--pathspec-from-file") then "bad"
    elif ($p | paths | length) == 0 or ($p | paths | pathbad) then "bad"
    else "stage" end;

def rm_kind($items):
  ($items | parse(["--pathspec-from-file"]; []; [])) as $p
  | if $p | opt("r"; "") or opt(""; "--pathspec-from-file") then "bad"
    elif $p | paths | pathbad then "bad"
    else "stage" end;

def checkout_kind($items):
  ($items | parse(["--orphan", "--conflict", "--pathspec-from-file", "--unified"]; ["b", "B"]; ["U"])) as $p
  | ($p.pos | length) as $n
  | (if $p.dd then $n >= 1 else $n >= 2 end) as $tree
  | (if $p.dd then $p.rest else $p.pos[1:] end) as $files
  | if $p | opt("b"; "") or opt("B"; "") or opt(""; "--orphan") or opt(""; "--detach") then "none"
    elif $n >= 1 and ($p | opt("p"; "--patch") or opt(""; "--pathspec-from-file")) then "bad"
    elif $tree and ($files | pathbad) then "bad"
    elif $tree and ($files | length) > 0 then "stage"
    else "none" end;

def stash_kind($items):
  ($items[0].w) as $s0
  | if $s0 | IN("list", "show", "drop", "branch", "clear", "create", "store", "export", "import") then "none"
    elif $s0 | IN("pop", "apply") then
      (if $items | any(.w | long_is(["--index"])) then "bad" else "none" end)
    elif $s0 == "save" then "bad"
    else
      ((if $s0 == "push" then $items[1:] else $items end)
       | parse(["--message", "--pathspec-from-file"]; ["m"]; [])) as $p
      | if $p | opt(""; "--pathspec-from-file") then "bad"
        elif ($p | paths | length) == 0 or ($p | paths | pathbad) then "bad"
        else "stage" end
    end;

def pick_kind($items; $long; $short):
  ($items | parse(["--mainline", "--strategy", "--strategy-option"]; ["m"]; ["X", "S"])) as $p
  | if $p | opt($short; $long) then "bad" else "none" end;

# "bad": stages/unstages many files at once; "stage": stages/unstages explicit
# files; "none": leaves the index alone.
def kind($sub; $items):
  if $sub == "add" or $sub == "stage" then (if add_bad($items) then "bad" else "stage" end)
  elif $sub == "commit" then commit_kind($items)
  elif $sub == "reset" then reset_kind($items)
  elif $sub == "restore" then restore_kind($items)
  elif $sub == "rm" then rm_kind($items)
  elif $sub == "mv" then (if ($items | any(.r | has_subst)) or ($items | any(.w | path_glob)) then "bad" else "stage" end)
  elif $sub == "checkout" then checkout_kind($items)
  elif $sub == "stash" then stash_kind($items)
  elif $sub == "apply" then
    (if $items | any(.w | . == "-3" or long_is(["--index", "--cached", "--3way", "--intent-to-add"])) then "bad" else "none" end)
  elif $sub == "update-index" then
    (if ($items | any(.r | has_subst)) or ($items | any(.w | path_glob or . == "-g" or long_is(["--stdin", "--index-info", "--again"]))) then "bad" else "stage" end)
  elif $sub == "read-tree" then "bad"
  elif $sub == "cherry-pick" or $sub == "revert" then pick_kind($items; "--no-commit"; "n")
  elif $sub == "merge" or $sub == "pull" then
    (if $items | any(.w | long_is(["--squash", "--no-commit"])) then "bad" else "none" end)
  else "none" end;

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
     | ($w | sub_at($i)) as $k
     | kind($w[$k]; zip_args($w[$k + 1:]; $c.raw[$k + 1:])) as $kd
     | select($kd != "none")
     | (if $c.loop or ($w[:$i] | any(is_in(["xargs", "find", "fd", "parallel"]))) then "loop" else empty end),
       (if $c.pipe or $kd == "bad" then "add" else empty end)),
    (if ($w | gh_call) then "gh" else empty end);

[findings] | unique | .[]
