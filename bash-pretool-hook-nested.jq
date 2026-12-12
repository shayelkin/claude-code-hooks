# Prints, one JSON string per line, the scripts passed to `sh -c`/`eval`.
include "bash-pretool-hook-lib";

cmds($pipe_ops)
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
  else empty end
