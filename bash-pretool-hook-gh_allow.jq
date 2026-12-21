# Prints "plain" if the whole command is one bare read-only `gh` call, "readonly"
# if every `gh` call in it is read-only, and "other" otherwise.
include "bash-pretool-hook-lib";

def plain_repo:
  (.Parts | length) == 1 and .Parts[0].Type == "Lit"
  and (.Parts[0].Value | test("^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+){1,2}$"));

# Read-only commands from `gh help reference`; each entry matches as a word prefix.
def read_only: [
  ["agent-task", "list"], ["agent-task", "view"],
  ["alias", "list"],
  ["attestation", "verify"],
  ["cache", "list"],
  ["codespace", "list"], ["codespace", "logs"], ["codespace", "ports"], ["codespace", "view"],
  ["config", "get"], ["config", "list"],
  ["discussion", "list"], ["discussion", "view"],
  ["event", "subscription", "list"], ["event", "subscription", "view"],
  ["extension", "list"], ["extension", "search"],
  ["gist", "list"], ["gist", "view"],
  ["gpg-key", "list"],
  ["issue", "artifact", "list"], ["issue", "artifact", "view"],
  ["issue", "list"], ["issue", "status"], ["issue", "view"],
  ["label", "list"],
  ["org", "list"],
  ["pr", "checks"], ["pr", "diff"], ["pr", "list"], ["pr", "status"], ["pr", "view"],
  ["project", "field-list"], ["project", "item-list"], ["project", "list"], ["project", "view"],
  ["release", "list"], ["release", "verify"], ["release", "verify-asset"], ["release", "view"],
  ["repo", "autolink", "list"], ["repo", "autolink", "view"],
  ["repo", "deploy-key", "list"],
  ["repo", "gitignore", "list"], ["repo", "gitignore", "view"],
  ["repo", "license", "list"], ["repo", "license", "view"],
  ["repo", "list"], ["repo", "read-dir"], ["repo", "read-file"], ["repo", "view"],
  ["ruleset", "check"], ["ruleset", "list"], ["ruleset", "view"],
  ["run", "list"], ["run", "view"], ["run", "watch"],
  ["search", "code"], ["search", "commits"], ["search", "issues"], ["search", "prs"], ["search", "repos"],
  ["secret", "list"],
  ["skill", "list"], ["skill", "preview"], ["skill", "search"],
  ["ssh-key", "list"],
  ["status"],
  ["variable", "get"], ["variable", "list"],
  ["workflow", "list"], ["workflow", "view"]
];

def group_aliases: {
  "agent-tasks": "agent-task", "agent": "agent-task", "agents": "agent-task",
  "cs": "codespace", "ext": "extension", "extensions": "extension",
  "rs": "ruleset", "skills": "skill"
};

def canonical:
  if length == 0 then . else .[0] |= (group_aliases[.] // .) end
  | map(if . == "ls" then "list" else . end)
  | if .[0] == "skill" and .[1] == "show" then .[1] = "preview" else . end;

# Subcommands that make an otherwise read-only entry mutate the remote.
def unsafe($c):
  if $c[0:2] == ["codespace", "ports"] then any($c[2:][]; . == "forward" or . == "visibility")
  else false end;

def allowed($rest):
  ($rest | canonical) as $c
  | any(read_only[]; . as $e | $c[0:($e | length)] == $e) and (unsafe($c) | not);

def read_only_call:
  .raw as $raw
  | .words as $w
  | .assigns == 0 and ($w | all(. != null)) and $w[0] == "gh"
    and ((if $w[1] == "-R" or $w[1] == "--repo"
          then (if ($raw[2] | plain_repo) then $w[3:] else [] end)
          else $w[1:] end) as $rest
         | allowed($rest));

def bare:
  (.Stmts | length) == 1
  and (.Stmts[0]
       | ((.Redirs // []) | length) == 0
         and ((.Background // false) | not)
         and ((.Negated // false) | not)
         and .Cmd.Type == "CallExpr"
         and ([.Cmd.Args[]? | word][0]) == "gh");

[cmds | select((.words | length) > 0 and (.words | gh_call))] as $gh
| if $gh | all(read_only_call) | not then "other"
  elif bare and ($gh | length) == 1 then "plain"
  else "readonly" end
