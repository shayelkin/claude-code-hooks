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

def api_value_flags: {
  "-X": "method", "--method": "method",
  "-f": "raw", "--raw-field": "raw",
  "-F": "field", "--field": "field",
  "-H": "header", "--header": "header",
  "-q": "other", "--jq": "other", "-t": "other", "--template": "other",
  "-p": "other", "--preview": "other", "--cache": "other"
};
def api_bool_flags: ["--include", "--paginate", "--silent", "--slurp", "--verbose"];

# False if the shell could turn this word into something other than what `word` reads.
def static_word:
  .Parts as $parts
  | all($parts[]; (.Dollar // false) | not)
    and all(.. | objects | select(.Type == "Lit") | .Value; contains("\\\n") | not)
    and ([$parts[] | if .Type == "Lit" then .Value | gsub("\\\\."; "x") else "x" end]
         | add // "" | test("[*?\\[]|\\{.*(,|\\.\\.).*\\}") | not);

# Parses the words after `gh api`; `bad` marks a flag that is not listed above.
def api_parse:
  reduce .[] as $a ({opts: [], pos: [], want: null, bad: false};
    if .want != null then .opts += [{k: .want, v: $a}] | .want = null
    elif $a | startswith("--") then
      ($a | split("=")) as $s
      | api_value_flags[$s[0]] as $k
      | if $k == null then
          if ($s[0] | IN(api_bool_flags[])) and ($s[1:] | IN([], ["true"], ["false"])) then .
          else .bad = true end
        elif ($s | length) == 1 then .want = $k
        else .opts += [{k: $k, v: ($s[1:] | join("="))}] end
    elif $a | startswith("-") then
      ([$a | capture("^-i*((?<f>[XfFHqtp])(?<v>[\\s\\S]*))?$")][0]) as $m
      | if $m == null or $a == "-" then .bad = true
        elif $m.f == null then .
        else api_value_flags["-" + $m.f] as $k
          | if $m.v == "" then .want = $k
            else .opts += [{k: $k, v: ($m.v | ltrimstr("="))}] end
        end
    else .pos += [$a] end);

# A REST call is read-only if it is sent as GET or HEAD; a GraphQL call if its
# query has no mutation. `-F key=@file` and full URLs send data from or to
# places outside the command, so they are rejected too.
def api_read_only:
  api_parse
  | ([.opts[] | select(.k == "method") | .v | ascii_upcase] | last) as $method
  | [.opts[] | select(.k == "raw" or .k == "field")] as $fields
  | (.bad | not) and .want == null
    and (.pos | length) == 1 and (.pos[0] | contains("://") | not)
    and all(.opts[] | select(.k == "header") | .v; test("^(accept|x-github-api-version):"; "i"))
    and all($fields[] | select(.k == "field") | .v; test("^[^=]*=@") | not)
    and (if .pos[0] == "graphql" then
           ($method | IN(null, "GET", "POST"))
           and all($fields[] | select(.v | startswith("query="));
                   .k == "raw" and (.v | test("mutation"; "i") | not))
         else
           $method // (if $fields == [] then "GET" else "POST" end) | IN("GET", "HEAD")
         end);

def read_only_call:
  .raw as $raw
  | .words as $w
  | .assigns == 0 and ($w | all(. != null)) and $w[0] == "gh"
    and (if $w[1] == "api" then ($raw | all(static_word)) and ($w[2:] | api_read_only)
         else (if $w[1] == "-R" or $w[1] == "--repo"
               then (if ($raw[2] | plain_repo) then $w[3:] else [] end)
               else $w[1:] end) as $rest
              | allowed($rest)
         end);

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
