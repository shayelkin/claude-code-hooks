# Prints true if the whole command is one plain read-only `gh pr` call.
include "bash-pretool-hook-lib";

def plain_repo:
  (.Parts | length) == 1 and .Parts[0].Type == "Lit"
  and (.Parts[0].Value | test("^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+){1,2}$"));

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
              | $rest[0] == "pr" and ($rest[1] | IN("checks", "diff", "list", "status", "view"))))
